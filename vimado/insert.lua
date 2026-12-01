-- vimado/insert.lua — the insert keys' runtime (#192, ADR 0012): open the launcher,
-- then place the next client that appears where vimado/placement says. One
-- launch is armed at a time: a one-shot `manage` hook that claims the first
-- app client. It lives as long as the launcher: rofi failing or the next mode
-- entry disarms it, rofi done leaves placement.WINDOW seconds, and a launcher
-- with no process to watch (launcher_cmd, the native menu) gets that window
-- at once. After rofi, only a client whose process started between the key
-- and rofi's exit is placed (placement.claims): rofi's Escape exits 0 too,
-- and a window opened after it is not the launch. Runtime: requires awful.
local awful = require("awful")
local gears = require("gears")
local document = require("vimado.document")
local placement = require("vimado.placement")

local M = {}

local pending  -- { target = { line, after?, insert? }, screen, timer }
local on_manage, on_modal

local function uptime()
  local f = io.open("/proc/uptime")
  local t = f and f:read("n")
  if f then f:close() end
  return t
end

-- clock ticks per second, for /proc/<pid>/stat
local hz
local function clk_tck()
  if not hz then
    local f = io.popen("getconf CLK_TCK")
    hz = f and tonumber(f:read("l")) or 100
    if f then f:close() end
  end
  return hz
end

-- when the client's process started, in seconds since boot; nil if unknown
local function started(c)
  if not c.pid then return nil end
  local f = io.open("/proc/" .. c.pid .. "/stat")
  if not f then return nil end
  local stat = f:read("a")
  f:close()
  return placement.parse_start(stat, clk_tck())
end

local function disarm()
  if not pending then return end
  client.disconnect_signal("manage", on_manage)
  awesome.disconnect_signal("vimado::modal", on_modal)
  -- stop() raises on a timer that never started (rofi cancelled)
  if pending.timer.started then pending.timer:stop() end
  pending = nil
end

-- cmd: vimado/modes/cmd (its snapshot)
local function place(cmd, c, p)
  local s, target = p.screen, p.target
  if c.screen ~= s then c.screen = s end
  -- o / O open their line once the client is there: a cancelled launch
  -- leaves no empty line behind (ADR 0015)
  -- lines may have come or gone while the launcher was open: the target is
  -- the tag kept at launch, else a line made where it was
  local t = not target.insert and p.tag and p.tag.activated and p.tag or nil
  if not t then
    local anchor = p.anchor and p.anchor.activated and p.anchor.index or nil
    t = require("vimado.liner").insert(s, placement.insert_at(target.line, p.off, anchor, #s.tags))
  end
  if not t then return end
  target.line = t.index
  c:tags({ t })
  -- an empty line (o / O) comes into view; a multi-tag view stays as it is
  if not t.selected then t:view_only() end
  local doc, _, by_id = cmd.snapshot(s)
  local order = {}
  for _, w in ipairs(document.words(doc, target.line)) do order[#order + 1] = w.id end
  for _, id in ipairs(placement.swaps(order, c.window, target.after)) do
    if by_id[id] then c:swap(by_id[id]) end
  end
  c:emit_signal("request::activate", "vimado.insert", { raise = true })
end

-- kind: a A I o O. Arms the placement, then opens the launcher; the caller's
-- mode has left (exit = true) so rofi can grab the keyboard.
function M.launch(cmd, kind)
  local s = client.focus and client.focus.screen or awful.screen.focused()
  local doc, cur = cmd.snapshot(s)
  local target = placement.target(doc, cur, kind)
  disarm()
  -- tracked (rofi: its exit is watched) until the launcher says otherwise;
  -- a custom launcher_cmd is known now
  local p = { target = target, screen = s, t0 = uptime(),
              tag = s.tags[target.line], anchor = s.tags[cur.line], off = target.line - cur.line,
              tracked = not require("vimado.config").launcher_cmd }
  -- started when the launcher is done, not now
  p.timer = gears.timer { timeout = placement.WINDOW, single_shot = true, callback = disarm }
  pending = p
  on_modal = function(event) if event == "enter" then disarm() end end
  awesome.connect_signal("vimado::modal", on_modal)
  on_manage = function(c)
    if pending ~= p then return end
    if not placement.eligible({ class = c.class, type = c.type }) then return end
    if not placement.claims(p, started(c)) then return end
    disarm()
    if s.valid then place(cmd, c, p) end
  end
  client.connect_signal("manage", on_manage)
  require("vimado.launcher").open(function(event, ok)
    if pending ~= p then return end
    p.tracked = event == "exit"
    p.t1 = uptime()
    if placement.on_launcher(event, ok) == "disarm" then disarm() else p.timer:again() end
  end)
end

return M
