-- vimado/layoutswitcher.lua — the popup shown while Mod+Space is held
-- (components/LayoutSwitcher): every layout as a 28px outline pictogram plus
-- its awesome name, the current one in the selection roles with an accent
-- edge. Mod+Space cycles on, Mod+Shift+Space back; releasing Mod closes it.
local awful = require("awful")
local wibox = require("wibox")
local gears = require("gears")
local palette = require("vimado.palette")
local config = require("vimado.config")
local ink = require("vimado.ink")
local pictograms = require("vimado.pictograms")

local L = {}
local popup, grabber

-- A pictogram is drawn, not loaded: one widget, recoloured per state.
local function pictogram()
  local size = palette.px(pictograms.size)
  local w = wibox.widget.base.make_widget(nil, nil, { enable_properties = true })
  w.color, w.shapes = palette.ink_2, {}
  function w:fit() return size, size end
  function w:draw(_, cr)
    cr:scale(size / pictograms.size, size / pictograms.size)  -- shapes are in a 28-unit box
    cr:set_source(gears.color(self.color))
    cr:set_line_width(1.5)
    for _, op in ipairs(self.shapes) do
      if op[1] == "rect" then
        cr:rectangle(op[2], op[3], op[4], op[5])
      else
        cr:move_to(op[2], op[3])
        for i = 4, #op, 2 do cr:line_to(op[i], op[i + 1]) end
      end
      cr:stroke()
    end
  end
  return w
end

function L.hide()
  if grabber then local g = grabber; grabber = nil; g:stop() end
  if popup then popup.visible = false; popup = nil end
end

-- selected = the layout the screen is on; nahui's sel roles (accent-soft /
-- accent) arrive with #32, manga's are the ink inversion
local function paint(w, item)
  local selected = awful.layout.get(item.screen) == item.layout
  local fg = selected and palette.paper or palette.ink_2
  local pict = w:get_children_by_id("pict_role")[1]
  pict.shapes, pict.color = pictograms.shapes[item.layout.name] or {}, fg
  pict:emit_signal("widget::redraw_needed")
  -- the awesome name as the spec has it: fairv reads `fair`; the id is private
  -- because awful.widget.common overwrites text_role with the raw name
  w:get_children_by_id("label_role")[1].markup = ("<span color='%s'>%s</span>")
    :format(fg, pictograms.label(item.layout.name))
end

local function option_template()
  return {
    {
      {
        { { id = "pict_role", widget = pictogram }, halign = "center",
          widget = wibox.container.place },
        { id = "label_role", align = "center", font = palette.fonts.mono_sm,
          widget = wibox.widget.textbox },
        spacing = palette.px(6), layout = wibox.layout.fixed.vertical,
      },
      left = palette.px(4), right = palette.px(4), top = palette.px(8), bottom = palette.px(8),
      widget = wibox.container.margin,
    },
    id = "background_role", forced_width = palette.px(64), widget = wibox.container.background,
    create_callback = paint, update_callback = paint,
  }
end

local function show(s)
  local bw = palette.metrics.border_width
  local none = "#00000000"       -- keeps the cell size when not selected
  local grid = wibox.layout.grid.vertical(3)
  grid.spacing, grid.homogeneous = palette.px(6), true
  local list = awful.widget.layoutlist{
    screen = s,
    base_layout = grid,
    style = {
      bg_selected = palette.ink, fg_selected = palette.paper, fg_normal = palette.ink_2,
      shape = gears.shape.rectangle, shape_border_width = bw, shape_border_color = none,
      shape_selected = gears.shape.rectangle, shape_border_width_selected = bw,
      shape_border_color_selected = ink.current().color,
    },
    widget_template = option_template(),
  }
  popup = awful.popup{
    screen = s, ontop = true, visible = true, type = "dialog",
    placement = awful.placement.centered,
    bg = palette.paper_2, fg = palette.ink_2,
    border_width = bw, border_color = palette.role.border_strong,
    shape = gears.shape.rectangle,
    widget = { list, margins = palette.px(8), widget = wibox.container.margin },
  }
end

-- the keygrabber's stop_key is the modifier *name* (Mod4): it matches the
-- Super_L/Super_R keysyms too, which a raw key compare would not
local function start()
  local mod = config.modkey
  local function step(d) return function() awful.layout.inc(d) end end
  grabber = awful.keygrabber{
    stop_key = mod, stop_event = "release",
    stop_callback = L.hide,
    keybindings = {
      { { mod },            "space",  step(1) },
      { { mod, "Shift" },   "space",  step(-1) },
      { { mod },            "Escape", function(g) g:stop() end },
    },
  }
  grabber:start()
end

-- Mod(+Shift)+Space: cycle at once and keep the popup up until Mod is released
function L.cycle(dir)
  if grabber then return end
  local s = awful.screen.focused()
  awful.layout.inc(dir)
  show(s)
  start()
end

-- screen objects can be replaced by RandR: drop the popup with its screen
screen.connect_signal("removed", function(s)
  if popup and popup.screen == s then L.hide() end
end)

return L
