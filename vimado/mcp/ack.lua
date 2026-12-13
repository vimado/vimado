-- vimado/mcp/ack.lua — what the session shows of an MCP agent's calls (design:
-- components/Agent, #93): the wibar cell's state, an agent border on a window
-- an act call touched, a toast for every danger call and for refusals.
-- Holds the one vimado.agent machine; the cell reads M.state() and listens to
-- vimado::agent_state. Runtime: setup() connects awesome signals.
local agent = require("vimado.agent")

local M = {}

local machine = agent.new()
local gen, refusal, refusal_id = 0
local served, unserved, allow = {}, {}, {}  -- from setup(): what the server serves

local function now() return require("lgi").GLib.get_monotonic_time() / 1e6 end

function M.state() return machine:state(now()) end
function M.tooltip() return machine:tooltip(now(), agent.served_allow(allow, served)) end

-- announce the state, and wake up when it can next change by itself
-- One wake-up counts: an earlier one finds its generation stale and does
-- nothing (stopping a single-shot gears.timer from its own callback errors).
local function changed()
  gen = gen + 1
  local mine = gen
  local d = machine:next_change(now())
  if d then
    require("gears").timer.start_new(d + 0.01, function()
      if mine == gen then changed() end
      return false
    end)
  end
  awesome.emit_signal("vimado::agent_state", M.state())
end

-- is-agent for FLASH seconds; vimado.states keeps focus over it. A later flash
-- on the same client restarts the clock.
local flashes = setmetatable({}, { __mode = "k" })
local function flash(c)
  local token = {}
  flashes[c] = token
  c.vimado_agent = true
  c:emit_signal("property::vimado_agent")
  require("gears").timer.start_new(agent.FLASH, function()
    if c.valid and flashes[c] == token then
      flashes[c] = nil
      c.vimado_agent = false
      c:emit_signal("property::vimado_agent")
    end
    return false
  end)
end

local function audit(line) require("vimado.mcp.log").audit(line) end

-- other programs set class and title: clip, then escape the whole line
local function toast(variant, mood, line, args)
  local palette = require("vimado.palette")
  local skin = palette.skin
  local style = agent.toast_style(variant, skin, palette.role)
  style.head = require("vimado.skin").text(skin, "agent_toast")
  local text = require("gears").string.xml_escape(line)
  if style.mood and skin ~= "manga" then
    text = ("<span foreground='%s'>%s</span>  %s"):format(style.mood, agent.MOOD[mood], text)
  end
  args.appname, args.vimado_toast, args.text = "agent", style, text
  args.bg, args.fg = style.body_bg, style.body_fg
  if skin ~= "manga" then args.font = palette.fonts.shell end
  return require("vimado.compat").notify(args)
end

local function danger_toast(name, out, args)
  local transport = require("vimado.mcp.transport")
  local skin = require("vimado.palette").skin
  local r = out.result or {}
  local key, program
  if name == "kill_window" then
    key, program = "agent_closed", r.class ~= "" and r.class or nil
  else
    key, program = "agent_started", agent.program(args.argv and args.argv[1])
  end
  program = transport.clip(program or "window", 40)
  toast("danger", key, agent.toast_line(skin, key, program, r.pid), {})
  audit("toast " .. name)
end

local function on_result(name, out, args)
  if not out.ok then return end
  local tier = require("vimado.mcp.policy").tier_of(name)
  local id = type(out.result) == "table" and out.result.id
  if tier == "act" and type(id) == "number" then
    local c = require("vimado.aux").client_by_window(id)
    if c then flash(c) end
  elseif tier == "danger" then
    danger_toast(name, out, args)
  end
end

local function on_denied(name)
  local t = now()
  machine:deny(name, t)
  refusal = agent.refusal(refusal, name, t, unserved[name] and "served" or "allow")
  -- outlasts the merge window, so a toast is up for the next denial to merge
  -- into, and a slow loop can't stack them (critical's timeout is 0: for ever)
  local n = toast("alert", "agent_refused", agent.refusal_text(refusal, require("vimado.palette").skin),
    { timeout = agent.REFUSAL_TOAST, replaces_id = refusal.merged and refusal_id or nil })
  refusal_id = n and n.id
  audit("toast denied " .. name)
  changed()
end

-- allowed_set: the tools served, dropped: the allowed tools it left out (dev
-- tools outside VIMADO_NESTED=1), cfg_allow: the mcp.allow entries
-- status: "listening" once the socket is up (a machine with no agents already
-- reads as listening), "error" if it didn't start
function M.setup(allowed_set, dropped, cfg_allow)
  served, allow, unserved = allowed_set or {}, cfg_allow or {}, {}
  for _, n in ipairs(dropped or {}) do unserved[n] = true end
  awesome.connect_signal("vimado::mcp_status", function(status)
    if status == "error" then machine:fail() end
    changed()
  end)
  awesome.connect_signal("vimado::mcp_agents", function(n) machine:agents(n); changed() end)
  -- a client polling a read tool changes nothing the cell shows: no timer, no
  -- emit, no repaint (the tooltip reads `last` when it opens)
  awesome.connect_signal("vimado::mcp_call", function(name)
    local t = now()
    local before = machine:state(t)
    machine:call(name, t)
    if not agent.same(before, machine:state(t)) then changed() end
  end)
  awesome.connect_signal("vimado::mcp_denied", on_denied)
  awesome.connect_signal("vimado::mcp_result", on_result)
end

return M
