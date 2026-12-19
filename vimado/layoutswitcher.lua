-- vimado/layoutswitcher.lua — the popup shown while Mod+Space is held
-- (components/LayoutSwitcher): every layout as a 28px outline pictogram plus
-- its awesome name, the current one in the selection roles with an accent
-- edge. Mod+Space cycles on, Mod+Shift+Space back; releasing Mod closes it.
local awful = require("awful")
local compat = require("vimado.compat")
local wibox = require("wibox")
local gears = require("gears")
local palette = require("vimado.palette")
local config = require("vimado.config")
local ink = require("vimado.ink")
local pictograms = require("vimado.pictograms")
local ui = require("vimado.ui")

local L = {}
local popup, grabber
-- the shown popup's cells: { widget, layout, screen }, repainted on a cycle
local cells = {}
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

-- selected = the layout the screen is on: nahui paints it accent-soft with
-- accent text, manga inverts ink and paper. A cell keeps its border width
-- either way (transparent when not selected) so it doesn't jump.
local function paint(w, item)
  local selected = awful.layout.get(item.screen) == item.layout
  local nahui = palette.skin == "nahui"
  local cur = ink.current()
  local sel_fg = nahui and cur.color or palette.paper
  local sel_bg = nahui and cur.soft or palette.ink
  local fg = selected and sel_fg or palette.ink_2
  local cell = w:get_children_by_id("cell_role")[1]
  cell.bg = selected and sel_bg or nil
  cell[compat.BORDER_C] = selected and cur.color or "#00000000"
  local pict = w:get_children_by_id("pict_role")[1]
  pict.shapes, pict.color = pictograms.shapes[item.layout.name] or {}, fg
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
        { id = "label_role", [compat.ALIGN] = "center", font = palette.fonts.mono_sm,
          widget = wibox.widget.textbox },
        spacing = palette.px(6), layout = wibox.layout.fixed.vertical,
      },
      left = palette.px(4), right = palette.px(4), top = palette.px(8), bottom = palette.px(8),
      widget = wibox.container.margin,
    },
    id = "cell_role", forced_width = palette.px(64), widget = wibox.container.background,
    shape = gears.shape.rectangle, [compat.BORDER_W] = palette.metrics.border_width,
  }
end

local function repaint()
  for _, c in ipairs(cells) do paint(c.widget, c) end
end

-- the grid is built here rather than with awful.widget.layoutlist: awesome
-- 4.3's layoutlist connects its tag-signal handler again for every instance
-- (is_connected is never set) and C signals keep each copy for good, so one
-- list per press piled up handlers that reload every theme layout icon and
-- rebuild every live list on any tag or layout change (#305)
local function show(s)
  local bw = palette.metrics.border_width
  local grid = compat.grid(3)
  grid.spacing, grid.homogeneous = palette.px(6), true
  -- the layoutlist's own source: the selected tag's layouts
  local t = s.selected_tag or s.tags[1]
  cells = {}
  for _, l in ipairs(t and t.layouts or {}) do
    local w = wibox.widget(option_template())
    w:buttons(awful.button({}, 1, function() awful.layout.set(l, t); repaint() end))
    cells[#cells + 1] = { widget = w, layout = l, screen = s }
    grid:add(w)
  end
  repaint()
  popup = awful.popup{
    screen = s, ontop = true, visible = true, type = "dialog",
    placement = awful.placement.centered,
    bg = palette.paper_2, fg = palette.ink_2,
    border_width = bw, border_color = palette.over(palette.theme, "border_strong", palette.paper_2),
    shape = gears.shape.rectangle,
    widget = { grid, margins = palette.px(8), widget = wibox.container.margin },
  }
  shown[popup] = true
end

-- the keygrabber's stop_key is the modifier *name* (Mod4): it matches the
-- Super_L/Super_R keysyms too, which a raw key compare would not
local function start()
  local mod = config.modkey
  local function step(d) return function() awful.layout.inc(d); repaint() end end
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
      compat.keybinding({ mod },          "space",  step(1)),
      compat.keybinding({ mod, "Shift" }, "space",  step(-1)),
      compat.keybinding({ mod },          "Escape", function(g) g:stop() end),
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

-- is Mod down now? Not when the cycle comes from the palette, normal mode's
-- `space` or MCP's send_keys. nil: this awesome can't tell, so assume it is
local function mod_down()
  local active = awesome._active_modifiers
  if not active then return true end
  for _, m in ipairs(active) do
    if m == config.modkey then return true end
  end
  return false
end

-- without Mod no release would close the popup, and its grab would eat the
-- next key (#507): show it for FLASH seconds, with no grab
local FLASH = 1
local function flash(s)
  show(s)
  local mine = popup
  gears.timer.start_new(FLASH, function()
    if popup == mine then L.hide() end
    return false
  end)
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
  local held = mod_down()
  local grabbed = held and start()
  awful.layout.inc(dir)
  if grabbed then show(s) elseif not held then flash(s) end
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
