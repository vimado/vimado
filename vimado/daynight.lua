-- vimado/daynight.lua — day/night theme pairs (#286): `theme = { day = id,
-- night = id, at = { day = "HH:MM", night = "HH:MM" }?, defer = "idle" | { idle = secs }? }`.
-- The knob's shape, the schedule (local time -> mode, the next switch), the
-- override a manual toggle keeps until that switch, and the color-scheme the
-- portal reports. vimado/daynightsync.lua applies them (runtime).
-- Pure: no AwesomeWM requires.
local idiv = require("vimado.luacompat").idiv
local M = {}

M.KEYS = { day = true, night = true, at = true, defer = true }
M.DEFER_KEYS = { idle = true }
M.MODES = { day = true, night = true }
M.DEFERS = { idle = true }
M.IDLE_MAX = 3600  -- s; a longer wait is a typo, not a wish
M.IDLE_ARGV = { "xprintidle" }  -- ms since the last input (X screensaver extension)
-- bin/vimado-theme's words -> a mode; light/dark name what the portal calls them
local ALIASES = { day = "day", night = "night", light = "day", dark = "night" }

-- "HH:MM" -> seconds after midnight, or nil
function M.clock(s)
  if type(s) ~= "string" then return nil end
  local h, m = s:match("^(%d%d?):(%d%d)$")
  h, m = tonumber(h), tonumber(m)
  if not h or h > 23 or m > 59 then return nil end
  return h * 3600 + m * 60
end

-- the pair's error (nil if fine); themes: palette.themes; id_err(key, id)
-- -> the caller's message for an unknown or renamed id, or nil
function M.check(pair, themes, id_err)
  for k in pairs(pair) do
    if not M.KEYS[k] then
      return ("'theme.%s': unknown key (day, night, at, defer)"):format(tostring(k))
    end
  end
  for _, mode in ipairs({ "day", "night" }) do
    local id = pair[mode]
    if type(id) ~= "string" then return ("'theme.%s' must be a theme id"):format(mode) end
    local err = id_err("theme." .. mode, id)
    if err then return err end
    if not themes[id] then return ("'theme.%s' %q is not a theme"):format(mode, id) end
  end
  if pair.at ~= nil then
    if type(pair.at) ~= "table" then return "'theme.at' must be a table { day = \"HH:MM\", night = \"HH:MM\" }" end
    for k in pairs(pair.at) do
      if not M.MODES[k] then return ("'theme.at.%s': unknown key (day, night)"):format(tostring(k)) end
    end
    for _, mode in ipairs({ "day", "night" }) do
      if not M.clock(pair.at[mode]) then return ("'theme.at.%s' must be \"HH:MM\" (00:00..23:59)"):format(mode) end
    end
    if M.clock(pair.at.day) == M.clock(pair.at.night) then return "'theme.at': day and night must differ" end
  end
  local d = pair.defer
  if type(d) == "table" then
    for k in pairs(d) do
      if not M.DEFER_KEYS[k] then return ("'theme.defer.%s': unknown key (idle)"):format(tostring(k)) end
    end
    local n = d.idle
    if type(n) ~= "number" or n ~= math.floor(n) or n < 1 or n > M.IDLE_MAX then
      return ("'theme.defer.idle' must be a whole number of seconds (1..%d)"):format(M.IDLE_MAX)
    end
  elseif d ~= nil and d ~= false and not M.DEFERS[d] then
    return "'theme.defer' must be \"idle\", { idle = <seconds> } or false"
  end
  if pair.defer and not pair.at then return "'theme.defer' needs 'theme.at' (it defers scheduled switches)" end
  return nil
end

-- the scheduled mode at epoch `now` (local time); at: the pair's `at`
function M.mode_at(at, now)
  local t = os.date("*t", now)
  local sod = t.hour * 3600 + t.min * 60 + t.sec
  local d, n = M.clock(at.day), M.clock(at.night)
  if d < n then return (sod >= d and sod < n) and "day" or "night" end
  return (sod >= n and sod < d) and "night" or "day"
end

-- epoch of the first scheduled switch after `now`. Built from local date
-- fields so a DST change lands the switch on the wall-clock time.
function M.next_switch(at, now)
  local t = os.date("*t", now)
  local best
  for day = 0, 2 do
    for _, mode in ipairs({ "day", "night" }) do
      local s = M.clock(at[mode])
      local e = os.time({ year = t.year, month = t.month, day = t.day + day,
        hour = idiv(s, 3600), min = idiv(s % 3600, 60), sec = 0 })
      if e > now and (not best or e < best) then best = e end
    end
  end
  return best
end

-- a word from bin/vimado-theme or the toggle -> mode, or nil
function M.mode_of(word) return ALIASES[word] end

function M.other(mode) return mode == "night" and "day" or "night" end

-- the override file: "<mode> <expires>", expires = the epoch the next scheduled
-- switch takes over again, 0 = kept until changed (no schedule)
function M.encode(mode, expires)
  return ("%s %d\n"):format(mode, expires or 0)
end

-- the file's text -> { mode, expires } or nil (missing, garbled)
function M.parse(text)
  local mode, expires = (text or ""):match("^(%a+) (%d+)")
  if not M.MODES[mode] then return nil end
  return { mode = mode, expires = tonumber(expires) }
end

-- the override for a manual switch to `mode` at `now`: held until the next
-- scheduled switch, or for good without a schedule
function M.override(pair, mode, now)
  return { mode = mode, expires = pair.at and M.next_switch(pair.at, now) or 0 }
end

-- the mode in effect: a live override, else the schedule, else day
function M.current(pair, now, stored)
  if stored and (stored.expires == 0 or now < stored.expires) then return stored.mode end
  if pair.at then return M.mode_at(pair.at, now) end
  return "day"
end

-- a scheduled switch may happen now? With defer = "idle", only while logind
-- says the session is idle (vimado.idle.session_props; nil = no idle source:
-- switch on time rather than never)
function M.may_switch(pair, props)
  if pair.defer ~= "idle" or props == nil then return true end
  return props.idle == true
end

-- defer = { idle = n }: the seconds to wait after the last input, or nil
function M.idle_secs(pair)
  return type(pair.defer) == "table" and pair.defer.idle or nil
end

-- xprintidle's output (ms) -> whole seconds, or nil
function M.parse_idle(out)
  local ms = tonumber((out or ""):match("^%s*(%d+)%s*$"))
  return ms and idiv(ms, 1000) or nil
end

function M.idle_ready(want, secs) return secs >= want end

-- seconds until the next idle check, `secs` idle so far of the `want` needed.
-- Idle only grows by the clock until input resets it, so nothing can be ready
-- sooner: a busy session is polled once per `want`, not every second.
function M.idle_delay(want, secs)
  return math.max(1, want - secs)
end

-- the gsettings value behind the portal's org.freedesktop.appearance
-- color-scheme (1 dark, 2 light)
function M.color_scheme(dark) return dark and "prefer-dark" or "prefer-light" end

function M.gsettings_argv(dark)
  return { "gsettings", "set", "org.gnome.desktop.interface", "color-scheme", M.color_scheme(dark) }
end

-- per display, like vimado/docstate.lua: a nested vimado on the same runtime dir
-- keeps its own mode. kind: "daynight" (the override) or "daynight-request"
-- (bin/vimado-theme's word, read once at start). nil without a runtime dir.
function M.path(runtime_dir, display, kind)
  if not runtime_dir or runtime_dir == "" then return nil end
  local id = tostring(display or ""):gsub("^.*:", ""):gsub("[^%w._-]", "_")
  return ("%s/vimado/%s-%s"):format(runtime_dir, kind or "daynight", id)
end

return M
