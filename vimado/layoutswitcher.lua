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
local ui = require("vimado.ui")

local L = {}
local popup, grabber
-- every popup shown and not yet collected: hide() and visible() cover them
-- all, so one a later show() replaced can't stay on screen unseen
local shown = setmetatable({}, { __mode = "k" })

-- the 28px switcher pictogram (vimado/ui.lua draws it)
local function pictogram() return ui.pictogram(palette.px(pictograms.size), 1.5) end

function L.hide()
  if grabber then local g = grabber; grabber = nil; g:stop() end
  for p in pairs(shown) do p.visible = false; shown[p] = nil end
  popup = nil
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
  shown[popup] = true
end

-- the keygrabber's stop_key is the modifier *name* (Mod4): it matches the
-- Super_L/Super_R keysyms too, which a raw key compare would not
local function start()
  local mod = config.modkey
  local function step(d) return function() awful.layout.inc(d) end end
  local g = awful.keygrabber{
    stop_key = mod, stop_event = "release",
    stop_callback = L.hide,
    -- Mod may be up before the grab starts (a fast tap while awesome is busy,
    -- with a client focused: the release went to the client), and the stop
    -- on its release never comes. Any key press made without Mod then ends
    -- the grab, so the popup can't stay up; the key itself is swallowed.
    mask_modkeys = true,
    keypressed_callback = function(g, mods)
      for _, m in ipairs(mods) do
        if m == mod then return end
      end
      g:stop()
    end,
    keybindings = {
      { { mod },            "space",  step(1) },
      { { mod, "Shift" },   "space",  step(-1) },
      { { mod },            "Escape", function(g) g:stop() end },
    },
  }
  -- the keyboard may be held already (rofi, i3lock): a failed start must not
  -- leave an unstarted grabber in `grabber`, which would make every later
  -- Mod+Space return early. The layout still cycles; no popup, as nothing
  -- would ever close it.
  if pcall(g.start, g) then
    grabber = g
    return true
  end
  pcall(g.stop, g)
  return false
end

-- Mod(+Shift)+Space: cycle at once and keep the popup up until Mod is released
function L.cycle(dir)
  if grabber then return end
  -- a popup vimado_ui opened (no grabber): replace it, don't strand it on screen
  L.hide()
  local s = awful.screen.focused()
  -- grab first: the layout cycle takes 40-100 ms, and a Mod release that
  -- lands before the grab exists is lost (#256). This narrows the window, it
  -- doesn't close it: a release that reaches X before awesome dispatches the
  -- press still goes to the client; mask_modkeys catches that one.
  local grabbed = start()
  awful.layout.inc(dir)
  if grabbed then show(s) end
end

-- the popup alone, for MCP's vimado_ui: the keygrabber would wait for a Mod
-- release that never comes, so it stays up until hide() (or a mod+space cycle)
function L.open()
  L.hide()
  show(awful.screen.focused())
end

function L.visible()
  for p in pairs(shown) do if p.visible then return true end end
  return false
end

-- screen objects can be replaced by RandR: drop the popup with its screen
screen.connect_signal("removed", function(s)
  if popup and popup.screen == s then L.hide() end
end)

return L
