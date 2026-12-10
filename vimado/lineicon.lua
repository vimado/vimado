-- vimado/lineicon.lua — draws a nahui 24-grid line pictogram (vimado/lineicons.lua)
-- as a small widget: stroke only, round caps and joins, one colour. The
-- tasklist's property glyphs (#322) and the titlebar foot (#321) share it.
-- Runtime: a cairo draw, no SVG loader and no surface per colour.
local wibox = require("wibox")
local gears = require("gears")
local palette = require("vimado.palette")
local lineicons = require("vimado.lineicons")

local M = {}

local function draw(self, _, cr, width, height)
  local p = self._private
  local s = math.min(width, height) / 24
  cr:translate((width - 24 * s) / 2, (height - 24 * s) / 2)
  cr:scale(s, s)
  cr:set_source(gears.color(p.color))
  cr:set_line_width(lineicons.STROKE)
  cr:set_line_cap("ROUND")
  cr:set_line_join("ROUND")
  for _, op in ipairs(p.ops) do
    if op.kind == "rect" then
      cr:save()
      cr:translate(op.x, op.y)
      if op.r > 0 then gears.shape.rounded_rect(cr, op.w, op.h, op.r)
      else cr:rectangle(0, 0, op.w, op.h) end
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
-- follows the density like the text beside it. :set_color repaints only on a
-- change. Raises on an unknown id (lineicons.ops).
function M.new(id, color, size)
  local w = wibox.widget.base.make_widget(nil, "vimado.lineicon")
  local p = w._private
  p.ops, p.color, p.size = lineicons.ops(id), color, size or palette.px(11)
  w.vimado_icon = id
  function w:fit() return self._private.size, self._private.size end
  w.draw = draw
  function w:set_color(c)
    if c == self._private.color then return end
    self._private.color = c
    self:emit_signal("widget::redraw_needed")
  end
  return w
end

return M
