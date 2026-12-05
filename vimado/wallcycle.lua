-- vimado/wallcycle.lua — wallpaper rotation per screen (#289): lists the
-- screen's directory asynchronously (find, never on the main loop), picks
-- the next image (vimado/wallrotate.lua) and repaints, on a timer per screen.
-- Runtime.
local awful = require("awful")
local gears = require("gears")
local wallrotate = require("vimado.wallrotate")

local M = {}

-- Lua 5.3 starts every process on the same sequence: the same "random" walk
-- after each restart otherwise
math.randomseed(os.time())

local state = {}   -- screen -> { key, dir, order, current, gen, timer, repaint }
local warned = {}
local hooked = setmetatable({}, { __mode = "k" })  -- screens with a "removed" handler

local function warn(dir, msg)
  if warned[dir] then return end
  warned[dir] = true
  gears.debug.print_warning(("vimado: wallpaper directory %s: %s"):format(dir, msg))
end

-- re-list st.dir and move to the next image: a new file shows up on the next
-- tick without a restart. `gen` drops a listing that a newer one (or an
-- orientation change) overtook.
local function advance(s, st)
  st.gen = st.gen + 1
  local gen, dir = st.gen, st.dir
  awful.spawn.easy_async({ "find", "-L", dir, "-maxdepth", "1", "-type", "f" },
    function(out, err, _, code)
      if state[s] ~= st or st.gen ~= gen then return end
      if code ~= 0 then return warn(dir, (err:gsub("%s+$", ""))) end
      local list = wallrotate.images(out)
      if #list == 0 then return warn(dir, "no images") end
      local next_img = wallrotate.pick(list, st.order, st.current, math.random)
      if next_img == st.current then return end
      st.current = next_img
      st.repaint(s)
    end)
end

function M.stop(s)
  local st = state[s]
  if not st then return end
  if st.timer then st.timer:stop() end
  state[s] = nil
end

-- fill wall.image (and wall.slot, the cover cache's per-screen slot) for s
-- when wall rotates: a `rotate` spec, or a plain path that is a directory.
-- Stops s's rotation otherwise. repaint(s) runs when the image changes.
function M.apply(s, wall, repaint)
  if not wall.rotate and wall.image and gears.filesystem.is_dir(wall.image) then
    wall.rotate, wall.image = wallrotate.dir_spec(wall.image), nil
  end
  local spec = wall.rotate
  if not spec then return M.stop(s) end

  local g = s.geometry
  local dir = wallrotate.dir_for(spec, g.width, g.height)
  local key = table.concat({ dir, spec.interval, spec.order }, "|")
  local st = state[s]
  if not st then
    st = { gen = 0 }
    state[s] = st
    if not hooked[s] then
      hooked[s] = true
      s:connect_signal("removed", function() M.stop(s) end)
    end
  end
  st.repaint, st.order = repaint, spec.order
  if st.key ~= key then
    local moved = st.dir ~= dir
    st.key, st.dir = key, dir
    if st.timer then st.timer:stop() end
    st.timer = gears.timer {
      timeout = spec.interval, autostart = true,
      callback = function() advance(s, st) end,
    }
    -- keep showing the old image until the new directory is listed
    if moved then advance(s, st) end
  end
  wall.image = st.current
  wall.slot = ("rot:%s:%s"):format(wall.mode, tostring(s.index))
end

-- the next image on s now (Zw); restarts the interval. false if s doesn't rotate.
function M.next(s)
  local st = s and state[s]
  if not st then return false end
  if st.timer then st.timer:again() end
  advance(s, st)
  return true
end

return M
