-- vimado/mediamode.lua — the media mode (#165, after vivid's mpd control mode):
-- a keytable on vimado/modes.lua that drives the player through vimado/media.lua
-- (mpd first, playerctl for what MPRIS can do). Runtime module, but the
-- keytable builder is pure and takes the effects as arguments (the spec
-- feeds it a recorder); awful is required inside functions only.
--
--   h / l seek -/+5%      j / k volume -/+5      r / R random / repeat
--   space toggle          n / p next / previous  / search the library (rofi)
local media = require("vimado.media")

local M = {}

M.SEEK = 5    -- percent of the track per h / l
M.VOLUME = 5  -- percent per j / k

-- fx: seek(n), volume(n), random(), repeat_(), toggle(), next(), prev(), search()
function M.keytable(fx)
  local kt = {
    label = "media",
    h = { function() fx.seek(-M.SEEK) end, label = "seek back" },
    l = { function() fx.seek(M.SEEK) end, label = "seek forward" },
    j = { function() fx.volume(-M.VOLUME) end, label = "volume down" },
    k = { function() fx.volume(M.VOLUME) end, label = "volume up" },
    r = { function() fx.random() end, label = "random" },
    R = { function() fx.repeat_() end, label = "repeat" },
    space = { function() fx.toggle() end, label = "play / pause" },
    n = { function() fx.next() end, label = "next" },
    p = { function() fx.prev() end, label = "previous" },
    -- rofi grabs the keyboard itself: the mode must be gone before it starts
    ["/"] = { function() fx.search() end, label = "search library", exit = true },
  }
  -- awesome 4.3 may name these by keysym or by character: bind both
  -- (vimado/modal already names space "space" either way)
  kt.slash = kt["/"]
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
  require("naughty").notify({ title = "media", text = text, timeout = 4 })
end

-- listall -> rofi -> clear, add, play: three argv calls in order. The list goes
-- through a temp file for rofi -input, so no shell pipe is needed.
local function search()
  -- leave outright: the entry's exit = true would return to normal mode
  -- (the parent), whose grab would keep rofi from grabbing the keyboard
  require("vimado.modes").exit()
  local spawn = require("awful").spawn
  local palette, config, ink = require("vimado.palette"), require("vimado.config"), require("vimado.ink")
  spawn.easy_async(media.mpd_argv("listall"), function(out, _, _, code)
    if code ~= 0 or not out:match("%S") then toast("mpd has no library to search (is it running?)"); return end
    local path = os.tmpname()
    local f = assert(io.open(path, "w"))
    f:write(out); f:close()
    local argv = require("vimado.rofi").dmenu_argv(config.root, palette.role, ink.current(), path,
      "play", palette.skin, palette.metrics.dpi)
    spawn.easy_async(argv, function(pick)
      os.remove(path)
      pick = pick:gsub("\n$", "")
      if pick == "" then return end  -- Escape
      local function step(i, steps)
        if i > #steps then return end
        spawn.easy_async(steps[i], function(_, _, _, c) if c == 0 then step(i + 1, steps) end end)
      end
      step(1, { media.mpd_argv("clear"), media.mpd_argv("add", pick), media.mpd_argv("play") })
    end)
  end)
end

function M.register(modes)
  modes.register("media", M.keytable({
    seek = function(n) run("seek", n) end,
    volume = function(n) run("volume", n) end,
    random = function() run("random") end,
    repeat_ = function() run("repeat") end,
    toggle = function() run("toggle") end,
    next = function() run("next") end,
    prev = function() run("prev") end,
    search = search,
  }), { parent = "normal" })
end

return M
