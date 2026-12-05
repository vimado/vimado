-- vimado/ink.lua — the active accent ink + a subscriber bus.
-- On set(), every subscriber is called with the new state, and (when running
-- inside AwesomeWM) a "manga::ink_changed" signal is emitted for good measure;
-- both are skipped when the new state equals the current one (#268).
local palette = require("vimado.palette")
local skin = require("vimado.skin")

local ink = {}
local subscribers = {}

-- a skin without tag inks (nahui) has one accent: the theme's `accent` role,
-- whatever name is asked for. Reads palette at call time (palette.apply runs first).
local function make(name)
  if not skin.traits[palette.skin].tag_inks then
    return { name = "accent", color = palette.role.accent, soft = palette.role.accent_soft }
  end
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

-- unchanged = same name, colour and soft: a theme flip can keep the name and
-- change the colour, and nahui maps every name to `accent`. Theme and skin
-- change only on restart (palette.apply in setup), so no caller needs a force.
function ink.set(name)
  local new = make(name)
  if new.name == state.name and new.color == state.color and new.soft == state.soft then
    return state
  end
  state = new
  for _, fn in ipairs(subscribers) do fn(state) end
  if _G.awesome and awesome.emit_signal then
    awesome.emit_signal("manga::ink_changed", state)
  end
  return state
end

return ink
