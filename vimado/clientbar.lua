-- vimado/clientbar.lua — what the client titlebars draw (#321, design Client):
-- the top bar's centred title span and the foot's class, layout and property
-- glyphs. Pure: no awful/wibox/gears/beautiful; vimado/titlebars.lua draws it.
local clientprops = require("vimado.clientprops")
local glyphs = require("vimado.glyphs")

local M = {}

-- center(total, left, right, want, gap) -> x, width of the title in a bar
-- `total` wide whose edge groups are `left` and `right` wide. The title is
-- centred over the whole bar, so both sides keep the wider group's clearance
-- (+ gap); a title wider than the room left is cut to it (ellipsized).
function M.center(total, left, right, want, gap)
  local side = math.max(left, right) + gap
  local w = math.max(0, math.min(want, total - 2 * side))
  return math.floor((total - w) / 2), w
end

-- shown(ids) -> set of the property ids a foot shows (config.titlebar.props)
function M.shown(ids)
  local set = {}
  for _, id in ipairs(ids) do set[id] = true end
  return set
end

-- foot(c, is_master, layout_name, skin_name, shown) -> { class, layout, props }
-- c: the client (or a table with its fields); layout_name: the screen's
-- awful layout .name; shown: a shown() set. layout = { name, glyph, label };
-- props = clientprops.list() entries the knob keeps, in its fixed order.
function M.foot(c, is_master, layout_name, skin_name, shown)
  local props = {}
  for _, e in ipairs(clientprops.list(clientprops.state(c, is_master), skin_name)) do
    if shown[e.id] then props[#props + 1] = e end
  end
  return {
    class = c.class or "",
    layout = { name = layout_name, glyph = glyphs.layout[layout_name] or "田",
               label = glyphs.layout_name[layout_name] or layout_name },
    props = props,
  }
end

-- key(foot, focused, accent) -> string naming everything the foot draws: the
-- bar repaints only when it changes (arrange fires often, #254)
function M.key(f, focused, accent)
  local ids = {}
  for i, e in ipairs(f.props) do ids[i] = e.id end
  return table.concat({ f.class, f.layout.name, table.concat(ids, ","),
    tostring(focused), tostring(accent) }, "\0")
end

return M
