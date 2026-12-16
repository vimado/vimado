-- vimado/agent.lua — the MCP agent cell's state machine and its look per skin
-- (design: components/Agent). Fed by vimado/mcp/ack.lua from the server's
-- signals; read by the wibar cell. Times are seconds on any monotonic clock.
-- Pure: no AwesomeWM requires.
local skin_mod = require("vimado.skin")
local policy = require("vimado.mcp.policy")

local A = {}

A.ACTING_HOLD = 1.2  -- acting stays up this long after the last call
A.DENIED_HOLD = 4    -- a refused call shows this long
A.FLASH       = 0.8  -- the agent border on a window an act call touched
A.MERGE       = 10   -- denials this close together share one toast
-- A refusal toast outlives the merge window (both start at a denial), so a
-- merge never replaces a toast that already expired.
A.REFUSAL_TOAST = A.MERGE + 2

-- tool -> the verb the cell shows while acting. Exactly the act, screen and
-- danger tools: read and dev calls don't change the state.
A.VERB = {
  move_window = "move", resize_window = "resize", focus_window = "focus",
  move_to_tag = "tag", view_tag = "view", set_layout = "layout", add_tag = "tag+", delete_tag = "tag-", vimado_ui = "ui",
  vimado_notify = "notify", vimado_config_apply = "config", screenshot = "shot",
  kill_window = "kill", spawn = "spawn",
}

local Machine = {}
Machine.__index = Machine

function A.new()
  return setmetatable({ failed = false, count = 0 }, Machine)
end

function Machine:fail() self.failed = true end
function Machine:agents(n) self.count = n end

function Machine:call(name, now)
  self.last = { name = name, at = now }
  local verb = A.VERB[name]
  if verb then self.acting = { verb = verb, at = now } end
end

function Machine:deny(name, now)
  self.last = { name = name, at = now }
  self.denied_at = now
end

-- { state = error|denied|acting|connected|listening, verb, count }. A server
-- that failed stays in error until restart; a denial outranks acting.
function Machine:state(now)
  local st = { count = self.count }
  if self.failed then st.state = "error"
  elseif self.denied_at and now - self.denied_at < A.DENIED_HOLD then st.state = "denied"
  elseif self.acting and now - self.acting.at < A.ACTING_HOLD then
    st.state, st.verb = "acting", self.acting.verb
  elseif self.count > 0 then st.state = "connected"
  else st.state = "listening" end
  return st
end

-- do two state() results show the same cell?
function A.same(a, b)
  return a.state == b.state and a.verb == b.verb and a.count == b.count
end

-- the program an argv[1] names: its basename, trailing slashes dropped
function A.program(arg0)
  return type(arg0) == "string" and arg0:match("([^/]+)/*$") or nil
end

-- seconds until state(now) can change by itself, or nil
function Machine:next_change(now)
  if self.failed then return nil end
  local best
  local function at(t)
    local d = t - now
    if d > 0 and (not best or d < best) then best = d end
  end
  if self.denied_at then at(self.denied_at + A.DENIED_HOLD) end
  if self.acting then at(self.acting.at + A.ACTING_HOLD) end
  return best
end

local function ago(s)
  s = math.max(0, math.floor(s))
  if s < 60 then return s .. "s" end
  if s < 3600 then return math.floor(s / 60) .. "m" end
  return math.floor(s / 3600) .. "h"
end

-- "2 agents · allow read, act · last: move_window 3s ago": tool names only,
-- never argument values
function Machine:tooltip(now, allow)
  local parts = { ("%d agent%s"):format(self.count, self.count == 1 and "" or "s"),
                  "allow " .. table.concat(allow or {}, ", ") }
  if self.last then
    parts[#parts + 1] = ("last: %s %s ago"):format(self.last.name, ago(now - self.last.at))
  end
  return table.concat(parts, " · ")
end

local function cap(s) return (s:gsub("^%l", string.upper)) end

-- st (from state) -> how the cell paints it in skin, from role tokens:
-- { label (plain text or nil), fg, bold, dot = { fill | ring } (nahui),
--   chip = { bg, rule } (manga; rule nil = none), pulse }
function A.style(st, skin, role)
  local manga = skin == "manga"
  local function word(key) return skin_mod.text(skin, key) end
  local text
  if st.state == "error" then text = word("agent_error")
  elseif st.state == "denied" then text = word("agent_denied")
  elseif st.state == "acting" then text = manga and st.verb or cap(st.verb)
  elseif st.state == "connected" then
    text = word("agent") .. (st.count > 1 and (" ×" .. st.count) or "")
  end
  local bad = st.state == "error" or st.state == "denied"

  if manga then
    if st.state == "listening" then return { label = "⇄", fg = role.tag_fg_empty } end
    if bad then
      return { label = "⇄ " .. text, fg = role.wibar_fg, bold = true, chip = { bg = role.danger } }
    end
    return { label = "⇄ " .. text, fg = role.wibar_bg, chip = { bg = role.wibar_fg, rule = role.agent } }
  end
  if st.state == "listening" then return { dot = { ring = role.fg_3 } } end
  if bad then return { label = text, fg = role.danger, dot = { fill = role.danger } } end
  return { label = text, fg = role.wibar_fg, dot = { fill = role.agent }, pulse = st.state == "acting" }
end

-- a refused call -> the toast to show. Within MERGE seconds of the previous
-- one (prev) it replaces that toast with a count, so a looping agent can't
-- flood the screen. reason: "allow" (not in mcp.allow) or "served" (allowed,
-- but not served here: a dev tool outside VIMADO_NESTED=1); merged denials
-- with different reasons read "mixed".
-- Returns { name, count, at, merged, reason }.
function A.refusal(prev, name, now, reason)
  reason = reason or "allow"
  if prev and now - prev.at <= A.MERGE then
    return { name = name, count = prev.count + 1, at = now, merged = true,
             reason = prev.reason == reason and reason or "mixed" }
  end
  return { name = name, count = 1, at = now, merged = false, reason = reason }
end

-- the mcp.allow entries (tiers or tool names) that serve at least one tool in
-- served (the set vimado.mcp.policy.allowed_set built): what the tooltip lists
function A.served_allow(allow, served)
  local out = {}
  for _, entry in ipairs(allow) do
    for _, n in ipairs(policy.TIERS[entry] or { entry }) do
      if served[n] then out[#out + 1] = entry break end
    end
  end
  return out
end

-- the refusal toast's line (plain text; the tool name is ours, from the registry)
function A.refusal_text(r, skin)
  local why = skin_mod.text(skin, "refuse_" .. (r.reason or "allow"))
  if r.count == 1 then return skin_mod.text(skin, "agent_refused"):format(r.name, why) end
  return skin_mod.text(skin, "agent_refused_n"):format(r.count, r.name, why)
end

-- how a Toast variant paints (components/Toast; bundle.css .wm-toast): the
-- agent's never wear accent or ai. A refusal is vimado's own alert, so its manga
-- head is on accent; in accent_fg, as the design's fg-1 fails AA on most themes
-- (2.2-3.6:1). mood: nahui's glyph slot colour.
function A.toast_style(variant, skin, role)
  local style = { body_bg = role.surface_4, body_fg = role.fg_2 }
  if variant == "danger" then
    style.edge, style.head_bg, style.head_fg, style.mood = role.danger, role.danger_soft, role.fg_1, role.danger
  elseif skin == "manga" then
    style.edge, style.head_bg, style.head_fg = role.border_raised, role.accent, role.accent_fg
  else
    style.edge, style.head_bg, style.head_fg, style.mood = role.border_raised, role.surface_4, role.danger, role.danger
  end
  return style
end

-- nahui's mood glyph per toast line, a vimado.lineicons id (#479; manga ends the
-- line on a kaomoji instead)
A.MOOD = { agent_closed = "closed", agent_started = "marked", agent_refused = "refused" }

-- a danger call's toast line: key agent_closed | agent_started, the program
-- (plain text, clipped by the caller), its pid. nahui names the pid; manga
-- keeps the line short and ends on a kaomoji.
function A.toast_line(skin, key, program, pid)
  local what = program
  if skin ~= "manga" and pid then what = ("%s (pid %d)"):format(program, pid) end
  return skin_mod.text(skin, key):format(what)
end

return A
