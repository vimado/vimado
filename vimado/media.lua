-- vimado/media.lua — shell commands for the media keys and the widgets that share
-- them: volume (pamixer, amixer fallback), player (mpc, playerctl fallback),
-- brightness (brightnessctl). Pure: no AwesomeWM requires.
local utf8 = require("vimado.luacompat").utf8
local M = {}

M.STEP = 5  -- percent per volume / brightness key press

-- action -> { pamixer args, amixer args }; step fills %d
local VOLUME = {
  up   = { "-i %d", "%d%%+" },
  down = { "-d %d", "%d%%-" },
  mute = { "-t",    "toggle" },
}

-- action -> { mpc subcommand, playerctl subcommand }
local PLAYER = {
  toggle = { "toggle", "play-pause" },
  next   = { "next",   "next" },
  prev   = { "prev",   "previous" },
}

local BRIGHTNESS = { up = "%d%%+", down = "%d%%-" }

local function check(map, kind, action)
  local v = map[action]
  if not v then error(("vimado.media: unknown %s action %q"):format(kind, tostring(action)), 3) end
  return v
end

M.VOLUME_GET =
  "pamixer --get-volume 2>/dev/null || (amixer get Master | grep -o '[0-9]*%' | head -1 | tr -d %)"

-- volume and mute for the OSD (vimado.gauge.volume parses it). pamixer
-- --get-mute exits 1 when unmuted, so amixer may run after it: the parser
-- prefers pamixer's lines.
M.VOLUME_STATE =
  "{ pamixer --get-volume && pamixer --get-mute; } 2>/dev/null || amixer get Master 2>/dev/null"

-- one machine-readable line for the default backlight (vimado.gauge.brightness)
M.BRIGHTNESS_GET = "brightnessctl -m"

function M.volume(action, step)
  local a = check(VOLUME, "volume", action)
  step = step or M.STEP
  return ("pamixer %s 2>/dev/null || amixer -q set Master %s")
    :format(a[1]:format(step), a[2]:format(step))
end

-- mpc first, as the now-playing widget reads it first: with mpd down mpc
-- fails and playerctl drives the MPRIS player instead
function M.player(action)
  local a = check(PLAYER, "player", action)
  return ("mpc -q %s 2>/dev/null || playerctl %s 2>/dev/null"):format(a[1], a[2])
end

-- Argv builders for the media mode (#165): no shell, so a library path with
-- quotes or spaces stays one argument. seek is a signed percent of the
-- track, volume a signed percent step. A nil return means that backend has
-- no such action (playerctl has no library search, no repeat toggle).
local function signed(n) return (n < 0 and "-" or "+") .. math.abs(n) end

local MPD_ARGV = {
  toggle = function() return { "mpc", "-q", "toggle" } end,
  next   = function() return { "mpc", "-q", "next" } end,
  prev   = function() return { "mpc", "-q", "prev" } end,
  seek   = function(n) return { "mpc", "-q", "seek", signed(n) .. "%" } end,
  volume = function(n) return { "mpc", "-q", "volume", signed(n) } end,
  random = function() return { "mpc", "-q", "random" } end,
  repeat_ = function() return { "mpc", "-q", "repeat" } end,
  clear  = function() return { "mpc", "-q", "clear" } end,
  add    = function(uri) return { "mpc", "-q", "add", uri } end,
  play   = function() return { "mpc", "-q", "play" } end,
  listall = function() return { "mpc", "listall" } end,
}

-- playerctl seeks in seconds, so a percent can't map: a fixed 10 s step
local PLAYERCTL_ARGV = {
  toggle = function() return { "playerctl", "play-pause" } end,
  next   = function() return { "playerctl", "next" } end,
  prev   = function() return { "playerctl", "previous" } end,
  seek   = function(n) return { "playerctl", "position", (n < 0 and "10-" or "10+") } end,
  volume = function(n) return { "playerctl", "volume", ("%.2f%s"):format(math.abs(n) / 100, n < 0 and "-" or "+") } end,
  random = function() return { "playerctl", "shuffle", "Toggle" } end,
}

-- action: toggle next prev seek volume random repeat clear add play listall
function M.mpd_argv(action, arg)
  local f = MPD_ARGV[action == "repeat" and "repeat_" or action]
  if not f then error(("vimado.media: unknown mpd action %q"):format(tostring(action)), 2) end
  return f(arg)
end

-- s with each byte that starts no valid UTF-8 sequence as U+FFFD, so it can
-- go into Pango markup (a filename may be in any encoding)
function M.utf8_clean(s)
  local out, i = {}, 1
  while i <= #s do
    local n, bad = utf8.len(s, i)
    if n then out[#out + 1] = s:sub(i); break end
    out[#out + 1] = s:sub(i, bad - 1) .. "\u{FFFD}"
    i = bad + 1
  end
  return table.concat(out)
end

-- `mpc listall` output -> pick rows (#248): one per non-empty line, the
-- path shown cleaned (utf8_clean) and kept raw in `path` (what `mpc add`
-- takes back)
function M.library_rows(out)
  local rows = {}
  for line in (out or ""):gmatch("[^\n]+") do
    if line:find("%S") then rows[#rows + 1] = { glyph = "✦", icon = "music", label = M.utf8_clean(line), path = line, keys = {} } end
  end
  return rows
end

-- the picked path replaces the queue and plays: argvs to run in order
function M.play_argvs(path)
  return { M.mpd_argv("clear"), M.mpd_argv("add", path), M.mpd_argv("play") }
end

function M.playerctl_argv(action, arg)
  local f = PLAYERCTL_ARGV[action]
  return f and f(arg) or nil
end

function M.brightness(action, step)
  local a = check(BRIGHTNESS, "brightness", action)
  return "brightnessctl -q set " .. a:format(step or M.STEP)
end

return M
