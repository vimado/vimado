-- vimado/mediamode.lua — the media mode (#165, after vivid's mpd control mode):
-- a keytable on vimado/modes.lua that drives the player through vimado/media.lua
-- (mpd first, playerctl for what MPRIS can do). Runtime module, but the
-- keytable builder is pure and takes the effects as arguments (the spec
-- feeds it a recorder); awful is required inside functions only.
--
--   h / l seek -/+5%      j / k volume -/+5      r / R random / repeat
--   space toggle          n / p next / previous  / search the library (palette)
-- and the system keys (ADR 0016), which keep their own combo as a global:
-- XF86 volume / brightness (the host's, through vimado/osd), the XF86 player
-- keys (aliases of space n p) and Print (#140). From mod+M (a once-run) the
-- mode stays until 1.5 s pass without a key, so j / k can repeat.
local luacompat = require("vimado.luacompat")
local T = require("vimado.skin").t
local media = require("vimado.media")

local M = {}

M.SEEK = 5    -- percent of the track per h / l
M.VOLUME = 5  -- percent per j / k
M.AFTER_TIMEOUT = 1.5  -- s: a once-run's idle time before insert

-- fx: seek(n), volume(n), random(), repeat_(), toggle(), next(), prev(), search(),
-- sysvolume(how), brightness(how), screenshot(kind)
function M.keytable(fx)
  -- a system key: bound to itself, in and out of the mode
  local function sys(fn, label, global)
    return { fn, label = label, global = global, group = "media" }
  end
  local kt = {
    label = "media", after = "insert", after_timeout = M.AFTER_TIMEOUT,
    h = { function() fx.seek(-M.SEEK) end, label = "seek back" },
    l = { function() fx.seek(M.SEEK) end, label = "seek forward" },
    j = { function() fx.volume(-M.VOLUME) end, label = "player volume down" },
    k = { function() fx.volume(M.VOLUME) end, label = "player volume up" },
    r = { function() fx.random() end, label = "random" },
    R = { function() fx.repeat_() end, label = "repeat" },
    space = { function() fx.toggle() end, label = "play / pause" },
    n = { function() fx.next() end, label = "next" },
    p = { function() fx.prev() end, label = "previous" },
    -- the palette's keygrabber takes the keys: the mode must be gone first
    ["/"] = { function() fx.search() end, label = "search library", exit = true },
  }
  -- awesome 4.3 may name these by keysym or by character: bind both
  -- (vimado/modal already names space "space" either way)
  kt.slash = kt["/"]
  kt.XF86AudioRaiseVolume = sys(function() fx.sysvolume("up") end, "volume up", "XF86AudioRaiseVolume")
  kt.XF86AudioLowerVolume = sys(function() fx.sysvolume("down") end, "volume down", "XF86AudioLowerVolume")
  kt.XF86AudioMute = sys(function() fx.sysvolume("mute") end, "mute", "XF86AudioMute")
  kt.XF86MonBrightnessUp = sys(function() fx.brightness("up") end, "brightness up", "XF86MonBrightnessUp")
  kt.XF86MonBrightnessDown = sys(function() fx.brightness("down") end, "brightness down", "XF86MonBrightnessDown")
  -- the player keys are the hardware's names for space n p
  kt.XF86AudioPlay = sys(kt.space[1], "play / pause", "XF86AudioPlay")
  kt.XF86AudioNext = sys(kt.n[1], "next track", "XF86AudioNext")
  kt.XF86AudioPrev = sys(kt.p[1], "previous track", "XF86AudioPrev")
  -- Print keys (#140); screenshot_cmd replaces the region one
  kt.Print = sys(function() fx.screenshot("region") end, "screenshot region", "Print")
  kt["Shift+Print"] = sys(function() fx.screenshot("window") end, "screenshot window", "Shift+Print")
  kt["Control+Print"] = sys(function() fx.screenshot("full") end, "screenshot screen", "mod+Print")
  -- docs/KEYBINDINGS.md's rows (bin/gen-keys.lua, #272): the mode's table,
  -- and the global keys' for the system keys; the first key holds the doc
  local ROWS = {
    { "`h` / `l`", "seek −/+ 5 % of the track", "h", "l" },
    { "`j` / `k`", "player volume −/+ 5", "j", "k" },
    { "`r` / `R`", "toggle random / repeat", "r", "R" },
    { "`n` / `p`", "next / previous track", "n", "p" },
    { "volume up / down / mute keys", "volume ±5 % / mute (pamixer, amixer fallback); the vol cell and an OSD follow",
      "XF86AudioRaiseVolume", "XF86AudioLowerVolume", "XF86AudioMute" },
    { "play / next / prev keys", "player (mpd, playerctl fallback): media mode's `space` `n` `p`",
      "XF86AudioPlay", "XF86AudioNext", "XF86AudioPrev" },
    { "brightness up / down keys", "backlight ±5 % (brightnessctl), shown in an OSD",
      "XF86MonBrightnessUp", "XF86MonBrightnessDown" },
    { "`print` / `shift+print` / `mod+print`", "screenshot a region / the focused window / the screen: PNG saved "
      .. "to `Screenshots/` in the pictures dir (`$XDG_PICTURES_DIR`, `user-dirs.dirs`, else `~/Pictures`), copied "
      .. "to the clipboard, path toasted (maim + xclip; somewm: its own capture + wl-copy); `screenshot_cmd` replaces the region one",
      "Print", "Shift+Print", "Control+Print" },
  }
  for _, r in ipairs(ROWS) do
    kt[r[3]].doc = r[2]
    for i = 3, #r do kt[r[i]].row = r[1] end
  end
  kt.space.doc = "play / pause"
  kt["/"].doc = "search the mpd library in the palette (fuzzy, as the launcher); the pick replaces the queue and "
    .. "plays. Leaves every mode"
  return kt
end

-- run an action on mpd, and on playerctl when mpd fails (down, or not installed)
local function run(action, arg)
  local spawn = require("awful").spawn
  spawn.easy_async(media.mpd_argv(action, arg), function(_, _, _, code)
    if code == 0 then return end
    local alt = media.playerctl_argv(action, arg)
    if alt then spawn.easy_async(alt, function() end) end
  end)
end

local function toast(text)
  require("naughty").notify({ title = T("t_media"), text = text, timeout = 4 })
end

-- argv's whole stdout in one read, then cb(out, exit code); code -1 when it
-- couldn't start. awful.spawn.easy_async reads line by line through Gio and
-- takes seconds over a 30k-line library; communicate_async is one buffer.
-- reads in flight share one cancellable, cancelled on "exit": somewm's
-- in-place reload must not leave the callback behind (#426)
local reading
local function read_all(argv, cb)
  local Gio = require("lgi").Gio
  local F = Gio.SubprocessFlags
  local ok, proc = pcall(Gio.Subprocess.new, argv, F.STDOUT_PIPE + F.STDERR_SILENCE)
  if not ok or not proc then return cb("", -1) end
  if not reading then
    reading = Gio.Cancellable()
    awesome.connect_signal("exit", function() reading:cancel() end)
  end
  proc:communicate_async(nil, reading, function(p, res)
    if reading:is_cancelled() then return end  -- the state is going away
    -- lgi returns stdout, stderr (the boolean return is dropped); pcall
    -- because a GError may still surface as a raise
    local read, out = pcall(p.communicate_finish, p, res)
    -- lgi hands the status back as a float (0.0)
    local code = p:get_if_exited() and luacompat.tointeger(p:get_exit_status()) or -1
    cb(read and out and out:get_data() or "", code)
  end)
end

-- listall -> the palette's pick list (#248) -> clear, add, play, as argvs
local searches = 0
local function search()
  -- leave outright: the entry's exit = true would return to normal mode
  -- (the parent), whose keygrabber would take the palette's keys
  require("vimado.modes").exit()
  local spawn = require("awful").spawn
  local cmdpalette = require("vimado.cmdpalette")
  -- a slow listall must not pop the library over whatever opened since
  -- (another `/`, mod+r, mod+:)
  searches = searches + 1
  local mine, opened = searches, cmdpalette.opened
  read_all(media.mpd_argv("listall"), function(out, code)
    if searches ~= mine or cmdpalette.opened ~= opened then return end
    local rows = code == 0 and media.library_rows(out) or {}
    if #rows == 0 then toast(T("media_no_library")); return end
    cmdpalette.open{ rows = rows, source = "media", title = T("media_library"), placeholder = T("media_search"),
      note = T("media_note"), on_pick = function(row)
        local steps = media.play_argvs(row.path)
        local function step(i)
          if i > #steps then return end
          spawn.easy_async(steps[i], function(_, _, _, c) if c == 0 then step(i + 1) end end)
        end
        step(1)
      end }
  end)
end

-- cmd: vimado/modes/cmd (volume, brightness, screenshot: the host's)
function M.effects(cmd)
  return {
    seek = function(n) run("seek", n) end,
    volume = function(n) run("volume", n) end,
    random = function() run("random") end,
    repeat_ = function() run("repeat") end,
    toggle = function() run("toggle") end,
    next = function() run("next") end,
    prev = function() run("prev") end,
    search = search,
    sysvolume = function(how) cmd.volume(how) end,
    brightness = function(how) cmd.brightness(how) end,
    screenshot = function(kind) cmd.screenshot(kind) end,
  }
end

-- kt: M.keytable(M.effects(cmd)), built once in vimado/init.lua (its system keys
-- are globals too)
function M.register(modes, kt)
  modes.register("media", kt, { parent = "normal" })
end

return M
