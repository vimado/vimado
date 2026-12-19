-- vimado/longpress.lua — a held button 1 as a right click on the chrome (#575).
-- The timing as data: feed(state, event) -> state, outcome. Events:
--   { "press", x, y }    button 1 went down          -> "arm" (start the timer)
--   { "move", x, y }     the pointer moved           -> "drag" once past `slop`
--   { "timeout" }        the timer ran out           -> "long"
--   { "release", x, y }  button 1 went up            -> "click" if still held
-- Each press ends in exactly one of click | long | drag; events after that end
-- are ignored until the next press. Pure; vimado/hold.lua runs it.
local L = {}

L.DELAY = 500 -- ms a still press takes to become a long press

-- the long_press knob: "auto" | true | false
function L.check(v)
  if v == "auto" or v == true or v == false then return nil end
  return "'long_press' must be \"auto\", true or false"
end

-- is long press on for knob `v` at density `density`? "auto" turns it on
-- wherever a finger or a one-button remote drives the pointer: touch and tv
function L.enabled(v, density)
  if v == "auto" then return density == "touch" or density == "tv" end
  return v == true
end

-- the slop radius in px from the density's hit_min: a quarter of the
-- smallest target, so a finger that rolls on a 44 px tag stays a press
function L.slop(hit_min) return math.max(1, math.floor(hit_min / 4)) end

L.IDLE = { phase = "idle" }

-- state: { phase = idle | held | done, x, y, slop }
function L.feed(state, ev, slop)
  local kind = ev[1]
  if kind == "press" then
    return { phase = "held", x = ev[2], y = ev[3], slop = slop or state.slop or 0 }, "arm"
  end
  if state.phase ~= "held" then
    if kind == "release" then return L.IDLE, nil end
    return state, nil
  end
  if kind == "move" then
    local dx, dy = ev[2] - state.x, ev[3] - state.y
    if dx * dx + dy * dy > state.slop * state.slop then
      return { phase = "done", slop = state.slop }, "drag"
    end
    return state, nil
  elseif kind == "timeout" then
    return { phase = "done", slop = state.slop }, "long"
  elseif kind == "release" then
    return L.IDLE, "click"
  end
  return state, nil
end

return L
