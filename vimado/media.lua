-- vimado/media.lua — shell commands for the media keys and the widgets that share
-- them: volume (pamixer, amixer fallback), player (mpc, playerctl fallback),
-- brightness (brightnessctl). Pure: no AwesomeWM requires.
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

function M.brightness(action, step)
  local a = check(BRIGHTNESS, "brightness", action)
  return "brightnessctl -q set " .. a:format(step or M.STEP)
end

return M
