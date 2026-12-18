-- vimado/hintpalette.lua — keyhint = { show = "palette" } (#511): a mode that
-- holds with no key for `timeout` ms opens the palette on its keys, as ? does
-- (vimado/cmdpalette.lua opts.mode: Enter feeds the row's keys to the mode,
-- Escape hands back to it). When to wait is vimado/modehint.lua palette_wait.
-- Runtime: one timer, re-armed by vimado::modal and vimado::keys.
local gears = require("gears")
local config = require("vimado.config")
local modehint = require("vimado.modehint")

local H = {}

local timer

local function stop()
  if timer then timer:stop(); timer = nil end
end

local function arm(ev)
  stop()
  local modes = require("vimado.modes")
  local info = modes.info()
  local wait = modehint.palette_wait(config.keyhint, ev, info)
  if not wait then return end
  timer = gears.timer.start_new(wait, function()
    timer = nil
    -- the mode may have gone or moved on without a signal reaching us first
    local now = modes.info()
    if now and now.mode == info.mode and now.pending == info.pending then
      require("vimado.cmdpalette").open({ mode = now })
    end
    return false
  end)
end

function H.setup()
  if not (type(config.keyhint) == "table" and config.keyhint.show == "palette") then return end
  awesome.connect_signal("vimado::modal", function(ev) arm(ev) end)
  -- every typed key path, also one that leaves the sub-state as it was (a count's digit)
  awesome.connect_signal("vimado::keys", function() arm("keys") end)
end

return H
