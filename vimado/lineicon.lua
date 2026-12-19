-- vimado/lineicon.lua — draws a nahui 24-grid line pictogram (vimado/lineicons.lua)
-- as a small widget: stroke only, round caps and joins, one colour. The
-- tasklist's property glyphs (#322) and the titlebars (#321) share it.
-- Runtime: a vimado.draw pictogram, no SVG loader and no surface per colour.
local gears = require("gears")
local palette = require("vimado.palette")
local lineicons = require("vimado.lineicons")
local draw = require("vimado.draw")

local M = {}

-- paint(cr, id): strokes the pictogram in its 24-unit space, in the source
-- already set (a canvas that holds several, the palette's rows, #578).
-- Raises on an unknown id (lineicons.ops).
function M.paint(cr, id)
  local ops = lineicons.ops(id)
  cr:set_line_width(lineicons.STROKE)
  cr:set_line_cap("ROUND")
  cr:set_line_join("ROUND")
  for _, op in ipairs(ops) do
    if op.kind == "rect" then
      cr:save()
      cr:translate(op.x, op.y)
      if op.r > 0 then gears.shape.rounded_rect(cr, op.w, op.h, op.r)
      else cr:rectangle(0, 0, op.w, op.h) end
      cr:restore()
    elseif op.kind == "ellipse" then
      cr:new_sub_path()
      cr:save()
      cr:translate(op.cx, op.cy)
      cr:scale(op.rx, op.ry)
      cr:arc(0, 0, 1, 0, 2 * math.pi)
      cr:restore()
    else
      cr:move_to(op.points[1][1], op.points[1][2])
      for i = 2, #op.points do cr:line_to(op.points[i][1], op.points[i][2]) end
      if op.closed then cr:close_path() end
    end
  end
  cr:stroke()
end

-- new(id, color, size) -> widget; size defaults to the design's 11px, which
-- follows the density like the text beside it. Setting .color repaints only
-- on a change. Raises on an unknown id (lineicons.ops).
function M.new(id, color, size)
  lineicons.ops(id)
  local w = draw.pictogram{ size = size or palette.px(11), unit = 24, color = color, name = "vimado.lineicon",
    paint = function(_, cr) M.paint(cr, id) end }
  w.vimado_icon = id
  return w
end

return M
