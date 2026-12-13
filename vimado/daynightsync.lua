-- vimado/daynightsync.lua — applies a day/night theme pair (#286, vimado/daynight.lua).
-- A switch is awesome.restart(): vimado's chrome reads the palette once, and the
-- restart re-runs every follower with the new id (gtksync: settings.ini and
-- the xsettingsd slot; qtsync; kitty's vimado.conf; the lock colour), #225 keeps
-- the document. What a restart can't reach is set here at start: gsettings
-- color-scheme, which the settings portal serves to libadwaita and browsers.
-- resolve() runs before palette.apply and needs no awful; the rest is runtime.
local daynight = require("vimado.daynight")

local M = {}
M.INTERVAL = 60  -- s; a poll, not one long timer: GLib's clock stops in suspend

local function slurp(path)
  local f = path and io.open(path)
  if not f then return nil end
  local s = f:read("a")
  f:close()
  return s
end

local function put(path, text)
  if not path then return false end
  local f = io.open(path, "w")
  if not f then  -- vimado/ is bin/vimado-session.sh's; a bare awesome may lack it
    require("gears").filesystem.make_directories(path:match("^(.*)/[^/]+$"))
    f = io.open(path, "w")
  end
  if not f then return false end
  f:write(text)
  f:close()
  return true
end

local function path(kind)
  return daynight.path(os.getenv("XDG_RUNTIME_DIR"), os.getenv("DISPLAY"), kind)
end

local function stored() return daynight.parse(slurp(path("daynight"))) end

-- the mode vimado started in (nil: the theme is no pair)
M.mode = nil

-- config.theme_pair -> config.theme = the id in effect. bin/vimado-theme's
-- request (a word, written before it HUPs awesome) becomes the override here.
function M.resolve(config)
  local pair = config.theme_pair
  local now = os.time()
  local req_path = path("daynight-request")
  local word = (slurp(req_path) or ""):match("^%s*(%a+)")
  if word then os.remove(req_path) end
  -- start() says why the restart changed nothing
  if not pair then M.ignored = word; return end
  if word then
    local mode = word == "toggle" and daynight.other(daynight.current(pair, now, stored()))
      or daynight.mode_of(word)
    if mode then
      local o = daynight.override(pair, mode, now)
      put(path("daynight"), daynight.encode(o.mode, o.expires))
    end
  end
  M.mode = daynight.current(pair, now, stored())
  config.theme = pair[M.mode]
end

local function notify(text)
  require("vimado.compat").notify({ title = "vimado", text = text })
end

-- a manual switch to word (day | night | light | dark | toggle): at once,
-- whatever the pair's defer says; held until the next scheduled switch
function M.set(word)
  local config = require("vimado.config")
  local pair = config.theme_pair
  if not pair then return notify("theme is not a day/night pair (docs/THEMES.md)") end
  local mode = word == "toggle" and daynight.other(M.mode) or daynight.mode_of(word)
  if not mode then return notify(("day/night: unknown mode %q"):format(tostring(word))) end
  local o = daynight.override(pair, mode, os.time())
  if not put(path("daynight"), daynight.encode(o.mode, o.expires)) then
    require("gears").debug.print_warning("vimado: daynight: can't keep the override (XDG_RUNTIME_DIR/vimado)")
  end
  if mode == M.mode then return notify(("already %s: %s"):format(mode, pair[mode])) end
  awesome.restart()
end

function M.toggle() M.set("toggle") end

function M.start(config)
  local pair = config.theme_pair
  if M.ignored then notify("vimado-theme " .. M.ignored .. ": theme is not a day/night pair (docs/THEMES.md)") end
  if not pair then return end
  local awful, gears = require("awful"), require("gears")
  -- a nested vimado shares the real session's dconf: leave it alone
  if os.getenv("VIMADO_SESSION") ~= "0" then
    awful.spawn(daynight.gsettings_argv(require("vimado.gtk").dark(config.theme)), false)
  end
  if not pair.at then return end

  local id = os.getenv("XDG_SESSION_ID") or ""
  local warned
  local function switch() awesome.restart() end
  -- defer = "idle" (and the fallback of { idle = n }): logind's IdleHint
  -- (vimado.idle.session_props), set while the idle lock holds; no session or a failed query switches on time
  local function when_idle()
    if id == "" then return switch() end
    awful.spawn.easy_async({ "loginctl", "show-session", id, "-p", "IdleHint" }, function(out, err, _, code)
      local props
      if code == 0 then
        props = require("vimado.idle").session_props(out)
      elseif not warned then
        warned = true
        gears.debug.print_warning(("vimado: daynight: loginctl failed (%s): %s; switching on time"):format(tostring(code), err))
      end
      if daynight.may_switch(pair, props) then switch() end
    end)
  end
  -- defer = { idle = n }: n seconds after the last input, from xprintidle (X
  -- screensaver extension). Runs only while a switch is pending, and sleeps
  -- until the wait could be over (daynight.idle_delay). Without the tool, or
  -- when it fails, the lock-based wait takes over, with one warning.
  local want = daynight.idle_secs(pair)
  local polling, no_tool
  local function pending() return daynight.current(pair, os.time(), stored()) ~= M.mode end
  local function give_up(why)
    polling, no_tool = false, true
    gears.debug.print_warning(("vimado: daynight: defer idle = %d: %s; waiting for the idle lock instead"):format(want, why))
    when_idle()
  end
  local poll
  poll = function()
    local pid = awful.spawn.easy_async(daynight.IDLE_ARGV, function(out, err, _, code)
      if not pending() then polling = false; return end  -- a manual switch took it
      local secs = code == 0 and daynight.parse_idle(out)
      if not secs then return give_up(("%s failed (%s) %s"):format(daynight.IDLE_ARGV[1], tostring(code), (err or ""):gsub("%s+$", ""))) end
      if daynight.idle_ready(want, secs) then polling = false; return switch() end
      gears.timer.start_new(daynight.idle_delay(want, secs), function() poll() return false end)
    end)
    if type(pid) == "string" then give_up(daynight.IDLE_ARGV[1] .. " is not installed (" .. pid .. ")") end
  end
  gears.timer({ timeout = M.INTERVAL, autostart = true, callback = function()
    if not pending() then return end
    if want and not no_tool then
      if not polling then polling = true; poll() end
    elseif pair.defer then when_idle() else switch() end
  end })
end

return M
