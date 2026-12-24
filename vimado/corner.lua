-- vimado/corner.lua — the gutter's corner (#790, FullGutter 1A): while the side
-- gutter shows, the bar's outer cell on the gutter's side is the gutter's
-- head, gutter-wide and bar-high: aux_bg (the vivid themes' gutter gradient),
-- the launcher's 22px mark centred (click: the launcher), a line's rule under
-- it and the gutter's keyline down its inner side, so the gutter reads as
-- running the screen's full height and the bar as starting at its edge.
-- Drawn in the bar's wibox, so no wibar geometry differs between awesome 4.3
-- (where a side wibar always starts under every top one) and somewm (whose
-- frame flows side bars between the top and bottom rows). The bar's edge
-- (nahui's gradient, manga's focus and mode rules) stays outside it.
-- Hidden gutter or the portrait row: no cell, the bar's launcher is its
-- first. Runtime.
local awful = require("awful")
local wibox = require("wibox")
local gears = require("gears")
local palette = require("vimado.palette")
local config = require("vimado.config")
local skin = require("vimado.skin")
local ui = require("vimado.ui")
local gutter = require("vimado.gutter")
local gutteritems = require("vimado.gutteritems")
local wibar_gradient = require("vimado.wibar_gradient")

local C = {}

-- s, undo (the bar's undo list) -> the corner widget, the side it goes on
-- ("left" | "right": config.gutter_side)
function C.cell(s, undo)
  local role, right = palette.role, config.gutter_side == "right"
  local edge = skin.traits[palette.skin].gutter_edge
  local rule = palette.skin == "nahui" and role.border_subtle or ui.rule(role.aux_rule)
  local mark = require("vimado.gutterfoot").mark()
  local bg = role.aux_bg
  -- the gutter's own gradient (vimado/sidebar.lua), the same box: it runs on through the corner
  local stops = wibar_gradient.stops(role, "aux_bg")
  if stops then
    local len = palette.metrics.sidebar_width
    bg = { type = "linear", from = { right and len or 0, 0 }, to = { right and 0 or len, 0 }, stops = stops }
  end
  local cell = wibox.widget{
    {
      {
        { mark, halign = "center", valign = "center", widget = wibox.container.place },
        bottom = 1, color = rule, widget = wibox.container.margin },
      right = right and 0 or edge, left = right and edge or 0, color = role.aux_border,
      widget = wibox.container.margin },
    bg = bg, widget = wibox.container.background }
  local box = wibox.widget{ cell, strategy = "exact", width = gutter.width(s), visible = false,
    widget = wibox.container.constraint }
  box:buttons(gears.table.join(awful.button({}, 1, function() require("vimado.launcher").open() end)))

  -- a gutter show / hide, rebuild or width change only, never a line switch
  local function apply(sc)
    if sc ~= s or not s.valid then return end
    local c = gutteritems.corner(s.vimado_gutter_shown, s.vimado_gutter_items,
      s.manga_aux_mode and s.manga_aux_mode.orient)
    local w = gutter.width(s)
    if box.width ~= w then box.width = w end
    if c and mark.visible ~= c.mark then mark.visible = c.mark end
    if box.visible ~= (c ~= nil) then box.visible = c ~= nil end
  end
  for _, sig in ipairs{ "vimado::gutter_shown", "vimado::gutter_items", "vimado::gutter_width" } do
    awesome.connect_signal(sig, apply)
    undo[#undo + 1] = function() awesome.disconnect_signal(sig, apply) end
  end
  apply(s)
  return box, right and "right" or "left"
end

return C
