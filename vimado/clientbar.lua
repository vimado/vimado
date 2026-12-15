-- vimado/clientbar.lua — what the client titlebars draw (#321, #522, design
-- Client): the head's title and property glyphs; the opt-in foot's class,
-- layout and glyphs, which then leave the head (vimado/draw's `centred` places
-- the title). Pure: no awful/wibox/gears/beautiful; vimado/titlebars.lua draws it.
local clientprops = require("vimado.clientprops")
local glyphs = require("vimado.glyphs")

local M = {}

-- shown(ids) -> set of the property ids a bar shows (config.titlebar.props)
function M.shown(ids)
  local set = {}
  for _, id in ipairs(ids) do set[id] = true end
  return set
end

-- split(cfg) -> the shown() sets of the head and the foot for config.titlebar;
-- the foot's is nil without one. The glyphs are in one bar, never in both.
function M.split(cfg)
  local set = M.shown(cfg.props)
  if cfg.foot then return {}, set end
  return set, nil
end

-- positions(foot, zen_side) -> the titlebar sides a client has: the head, and
-- a bottom bar for the foot or for a zen strip there (`zen.titlebar`)
function M.positions(foot, zen_side)
  return (foot or zen_side == "bottom") and { "top", "bottom" } or { "top" }
end

-- clientprops.list() entries of c that `shown` keeps, in their fixed order
local function props_of(c, is_master, skin_name, shown)
  local props = {}
  for _, e in ipairs(clientprops.list(clientprops.state(c, is_master), skin_name)) do
    if shown[e.id] then props[#props + 1] = e end
  end
  return props
end

-- head(c, is_master, skin_name, shown) -> { title, props }. Nothing per
-- screen: the layout would repaint every head on a layout switch (#522)
function M.head(c, is_master, skin_name, shown)
  return { title = c.name or "", props = props_of(c, is_master, skin_name, shown) }
end

-- foot(c, is_master, layout_name, skin_name, shown) -> { class, layout, props }
-- c: the client (or a table with its fields); layout_name: the screen's
-- awful layout .name; shown: a shown() set. layout = { name, glyph, label };
-- props as the head's.
function M.foot(c, is_master, layout_name, skin_name, shown)
  return {
    class = c.class or "",
    layout = { name = layout_name, glyph = glyphs.layout[layout_name] or "田",
               label = glyphs.layout_name[layout_name] or layout_name },
    props = props_of(c, is_master, skin_name, shown),
  }
end

local function prop_ids(props)
  local ids = {}
  for i, e in ipairs(props) do ids[i] = e.id end
  return table.concat(ids, ",")
end

-- key(foot, focused, accent) -> string naming everything the foot draws: the
-- bar repaints only when it changes (arrange fires often, #254)
function M.key(f, focused, accent)
  return table.concat({ f.class, f.layout.name, prop_ids(f.props),
    tostring(focused), tostring(accent) }, "\0")
end

-- head_key(head, focused, accent) -> the same for the head
function M.head_key(h, focused, accent)
  return table.concat({ h.title, prop_ids(h.props), tostring(focused), tostring(accent) }, "\0")
end

return M
