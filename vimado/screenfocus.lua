-- vimado/screenfocus.lua — which screen's bar is the focused one (#519, components/Bar
-- "Focused screen"). Pure: screens and the focus come in as opaque values.
-- Focused = the focused client's screen, else the mouse's (awful.screen.focused{ client = true }),
-- the rule the modal layer uses.
local contrast = require("vimado.contrast")

local F = {}

-- the screen holding the keys: the focused client's, else the mouse's
function F.focused(client_screen, mouse_screen) return client_screen or mouse_screen end

-- screens: list; focused: one of them (or nil) -> { [screen] = "focus" | "other" }.
-- Under two screens (or no focused one in the list) it is empty: a single head
-- looks as before, so nothing is told apart.
function F.states(screens, focused)
  local out = {}
  if #screens < 2 then return out end
  local found = false
  for _, s in ipairs(screens) do found = found or s == focused end
  if not found then return out end
  for _, s in ipairs(screens) do out[s] = (s == focused) and "focus" or "other" end
  return out
end

-- whether the pointer needs polling: only with the knob on, two or more screens and no
-- focused client. A single head never polls.
function F.polls(enabled, n_screens, has_focus)
  return enabled and n_screens >= 2 and not has_focus
end

-- a bar state and the theme's roles -> what the bar draws, or nil for no change.
--   edge   colour of the edge mark (focused bar only): nahui the top gradient, manga a 2px bottom rule
--   dim    nahui: replaces fg-1 / accent text (title, widget values) on an other bar
--   tag    manga: replaces the tag numeral's accent on an other bar
-- Light bars dim to fg-2: fg-3 falls under 3:1 there (#516).
function F.look(state, skin, role, accent)
  if state == "focus" then return { edge = accent } end
  if state ~= "other" then return nil end
  if skin == "manga" then return { tag = role.wibar_fg } end
  local lum = contrast.luminance(role.wibar_bg)
  return { dim = (lum and lum > 0.4) and role.fg_2 or role.fg_3 }
end

return F
