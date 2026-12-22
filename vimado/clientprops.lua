-- vimado/clientprops.lua — client state -> ordered property glyphs (#320, design
-- PropGlyphs). One table for the titlebar (#321, #522), a titlebar-less task
-- (#322) and the gutter. Pure: no awful/wibox/gears/beautiful; draws nothing.
local skin = require("vimado.skin")

local M = {}

-- fixed display order, master first. ink: the palette role a glyph takes
-- (accent, agent); nil = the surface's own secondary text (ctl_fg in the
-- titlebar, fg_3 in its foot, task_fg_minimized on a task). Frozen and marked stay secondary on purpose
-- (their border inks miss the 3:1 an icon needs on some themes).
M.ORDER = { "master", "floating", "docked", "sticky", "ontop", "maximized", "fullscreen",
            "frozen", "marked", "scratch", "agent" }
M.INKS = { master = "accent", agent = "agent" }

-- list(state, skin_name) -> { { id, glyph, label, ink, icon }, ... }
-- state: a table of booleans keyed by property id; missing or false = off,
-- unknown keys raise (a typo must not silently drop a glyph). The runtime
-- builds it from the client (c.floating, c.sticky, c.ontop, ...).
-- manga entries carry `glyph` (text); nahui entries carry `icon` (the line
-- pictogram id, equal to `id`) and no glyph. `label` is the skin's tooltip
-- / accessible name, so a state is never colour alone.
function M.list(state, skin_name)
  local glyphs = skin.prop_glyphs[skin_name]
  if not glyphs then error(("vimado.clientprops: unknown skin %q"):format(tostring(skin_name)), 2) end
  local known = {}
  for _, id in ipairs(M.ORDER) do known[id] = true end
  for k in pairs(state) do
    if not known[k] then error(("vimado.clientprops: unknown property %q"):format(tostring(k)), 2) end
  end
  local out = {}
  for _, id in ipairs(M.ORDER) do
    if state[id] then
      out[#out + 1] = {
        id = id,
        glyph = glyphs[id],
        icon = skin_name == "nahui" and id or nil,
        label = skin.text(skin_name, "prop_" .. id),
        ink = M.INKS[id],
      }
    end
  end
  return out
end

-- state(c, is_master) -> the list() state of a client (or a table with its
-- fields). is_master: vimado.master.pick(awful.client.tiled(s)) == c; a floating client is
-- never the master (the titlebars' rule). A maximized, fullscreen or docked
-- client shows no floating glyph: awful 4.3 reports c.floating true for the
-- first two and docking floats (ADR 0028); their own glyph says it (#321, #651).
-- c.vimado_docked: vimado/docker.lua keeps it. Reads only, so it stays pure.
function M.state(c, is_master)
  return {
    master = (is_master and not c.floating) or nil,
    floating = (c.floating and not c.maximized and not c.fullscreen and not c.vimado_docked) or nil,
    docked = c.vimado_docked or nil,
    sticky = c.sticky or nil,
    ontop = c.ontop or nil,
    maximized = c.maximized or nil,
    fullscreen = c.fullscreen or nil,
    frozen = c.vimado_frozen or nil,
    marked = c.marked or nil,
    scratch = c.vimado_scratch and true or nil,
    agent = c.vimado_agent or nil,
  }
end

return M
