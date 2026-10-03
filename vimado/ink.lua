-- vimado/ink.lua — the active accent ink + a subscriber bus.
-- On set(), every subscriber is called with the new state, and (when running
-- inside AwesomeWM) a "manga::ink_changed" signal is emitted for good measure.
local palette = require("vimado.palette")

local ink = {}
local subscribers = {}

local function make(name)
  if not palette.ansi[name] then name = "red" end
  return { name = name, color = palette.ansi[name], soft = palette.ansi_soft[name] }
end

local state = make("red")

function ink.current() return state end

-- register a callback fn(state); returns it so callers can keep a handle
function ink.subscribe(fn)
  subscribers[#subscribers + 1] = fn
  return fn
end

function ink.unsubscribe(fn)
  for i = #subscribers, 1, -1 do
    if subscribers[i] == fn then table.remove(subscribers, i) end
  end
end

function ink.set(name)
  state = make(name)
  for _, fn in ipairs(subscribers) do fn(state) end
  if _G.awesome and awesome.emit_signal then
    awesome.emit_signal("manga::ink_changed", state)
  end
  return state
end

return ink
