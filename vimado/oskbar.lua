-- vimado/oskbar.lua — the on-screen keyboard (#464, ADR 0026): one wibox docked
-- at the bottom of the screen focused when it was shown, holding its height
-- as a strut, drawn as one vimado/draw canvas. vimado/osk.lua is the model: the
-- rows, the geometry, the hit test, the taps' ops. A wibox never takes focus,
-- so the keys pressed and released here through compat.fake_key reach the
-- focused client, or a mode's grabber while one holds, like hardware keys
-- (somewm too, #467).
-- Runtime; toggled by `Zk`, the palette's `osk` row and the bar's button at
-- touch / tv (vimado/wibar.lua), which follows "vimado::osk" (shown).
local awful = require("awful")
local gears = require("gears")
local wibox = require("wibox")
local compat = require("vimado.compat")
local config = require("vimado.config")
local density = require("vimado.density")
local digitrow = require("vimado.digitrow")
local draw = require("vimado.draw")
local osk = require("vimado.osk")
local palette = require("vimado.palette")
local xkb = require("vimado.xkb")

local M = {}

local kb        -- the shown keyboard: { s, wb, canvas, state, geo, pressed, look, undo }
local hooked    -- the keymap's change hook is connected (once; it can't be undone)

-- vimado draws a keyboard: the knob on, no external one (`osk.cmd`, #466)
function M.available()
  local o = config.osk
  return o ~= nil and o.enabled and not o.cmd
end

-- the toggle does something here: vimado's keyboard, or the external one
function M.toggles()
  local o = config.osk
  return M.available() or (o ~= nil and o.enabled and require("vimado.oskext").enabled())
end

function M.shown() return kb ~= nil end

local function group()
  return awesome.xkb_get_layout_group and awesome.xkb_get_layout_group() or 0
end
local function names() return awesome.xkb_get_group_names and awesome.xkb_get_group_names() or nil end

-- the mono face at the card's px (already per density; Pango scales pt by DPI)
local function font(px)
  local face = palette.fonts.mono:gsub("%s+[%d%.]+$", "")
  if palette.skin == "nahui" then face = face .. " Medium" end
  local pt = px * 0.75
  return ("%s %s"):format(face, density.whole_points and math.ceil(pt) or pt)
end

-- the ops of a tap; `state` names the keycodes' keysyms (somewm's grabbers)
local function send(ops, state)
  for _, op in ipairs(ops or {}) do
    if op[1] == "down" or op[1] == "up" then
      local syms = state.index.code[op[2]]
      compat.fake_key(op[1] == "down", op[2], syms and syms[1])
    elseif op[1] == "action" then M.run(op[2]) end
  end
end

-- the vimado row's calls: vimado's own entry points, never their combos (ADR 0026)
local ACTIONS = {
  normal  = function() require("vimado.modes").enter("normal") end,
  palette = function() require("vimado.cmdpalette").open() end,
  launch  = function() require("vimado.launcher").open() end,
  group   = function() require("vimado.wibar").next_keyboard_layout() end,
  hide    = function() M.hide() end,
}
function M.run(name) if ACTIONS[name] then ACTIONS[name]() end end

local function stop_repeat()
  if kb and kb.timer then kb.timer:stop(); kb.timer = nil end
end

-- the strip's boxes for the screen's width; the height follows the rows
local function layout()
  kb.geo = osk.geometry(osk.rows(kb.state), { width = kb.s.geometry.width,
    density = palette.metrics.density, scale = palette.metrics.dpi_scale })
end

local function place()
  local g, h = kb.s.geometry, kb.geo.height
  kb.wb:geometry{ x = g.x, y = g.y + g.height - h, width = g.width, height = h }
  compat.edge_strut(kb.wb, "bottom", h)
end

local function relayout()
  if not kb then return end
  local h = kb.geo and kb.geo.height
  layout()
  if kb.geo.height ~= h then
    place()
    awesome.emit_signal("vimado::osk", true, kb.s)
  end
  kb.canvas:relayout()
  kb.canvas:redraw()
end

local function rounded(cr, x, y, w, h, r)
  if r <= 0 then cr:rectangle(x, y, w, h) return end
  gears.shape.rounded_rect(cr, w, h, r)
end

local function fill(cr, color, x, y, w, h, r)
  cr:save()
  cr:translate(x, y)
  cr:set_source(gears.color(color))
  rounded(cr, 0, 0, w, h, r or 0)
  cr:fill()
  cr:restore()
end

-- one cap (K.paint's colours) and its label
local function paint_key(cr, ctx, rect, labels)
  local key = rect.key
  if key.kind == "spacer" then return end
  local look, dx = kb.look, palette.dpx
  local view = osk.view(kb.state, key, palette.skin, digitrow.char)
  local p = osk.paint(look, key, view, kb.pressed == rect, rect.row == 1)
  local x, y, w, h = rect.x, rect.y, rect.w, rect.h
  local r = dx(look.radius)
  if p.shadow then fill(cr, p.shadow, x + dx(1), y + dx(1), w, h, r) end
  if p.frame then
    -- the frame (manga's thin panel border, nahui's 1px) and the 2px bottom edge
    local bw, bottom = palette.skin == "manga" and dx(2) or dx(1), dx(2)
    fill(cr, p.frame, x, y, w, h, r)
    if p.bottom ~= p.frame then fill(cr, p.bottom, x, y + h - bottom, w, bottom) end
    fill(cr, p.bg, x + bw, y + bw, w - 2 * bw, h - bw - bottom, math.max(0, r - bw))
  elseif p.bg then
    fill(cr, p.bg, x, y, w, h, r)
  end
  if p.under then fill(cr, p.under, x, y + h - dx(2), w, dx(2)) end
  if view.label ~= "" then
    cr:set_source(gears.color(p.fg))
    labels[p.small and "small" or "big"]:draw(cr, ctx, view.label, x, y, w, h)
  end
end

local function paint(_, cr, width, _, ctx)
  local look, dx = kb.look, palette.dpx
  cr:set_source(gears.color(look.strip))
  cr:paint()
  fill(cr, look.edge_color, 0, 0, width, dx(look.edge))
  -- the vimado row's rule, in the gap under it
  local band, gap = kb.geo.rows[1], kb.geo.gap
  if band then fill(cr, look.rule, 0, band.y + band.h + math.floor(gap / 2), width, dx(1)) end
  for _, rect in ipairs(kb.geo.rects) do paint_key(cr, ctx, rect, kb.labels) end
end

local function keymap_state()
  return osk.new(digitrow.keymap(), group(), xkb.groups(names() or "")[group() + 1])
end

local function follow()
  if not kb then return end
  kb.state = osk.follow(kb.state, digitrow.keymap(), group(), names())
  relayout()
end

-- a press: the tap's ops now, then its repeat_ops after REPEAT.delay every
-- repeat_interval() while held
local function press(x, y)
  if not kb then return end
  local rect = osk.hit(kb.geo, x, y)
  if not rect then return end
  stop_repeat()
  kb.pressed = rect
  local state, ops, again = osk.tap(kb.state, rect.key)
  kb.state = state
  local rows = #kb.geo.rows
  send(ops, state)
  if not kb then return end -- hide
  if rect.key.kind == "layer" or #osk.rows(kb.state) ~= rows then relayout() else kb.canvas:redraw() end
  if again then
    kb.timer = gears.timer{ timeout = osk.REPEAT.delay / 1000, single_shot = true, autostart = true,
      callback = function()
        if not kb then return end
        send(again, kb.state)
        kb.timer = gears.timer{ timeout = osk.repeat_interval() / 1000, autostart = true,
          callback = function() if kb then send(again, kb.state) end end }
      end }
  end
end

local function release()
  if not kb then return end
  stop_repeat()
  if kb.pressed then kb.pressed = nil; kb.canvas:redraw() end
end

-- the shown keyboard's screen box, for the palette's outside-press grab (#805):
-- nil while hidden. `kind` lets vimado/oskhit.over name it back.
function M.box()
  if not kb then return nil end
  local g = kb.wb:geometry()
  return { x = g.x, y = g.y, width = g.width, height = g.height, kind = "oskbar" }
end

-- feed a grabbed press or release by hand, x and y in screen coordinates: the
-- grab sees no widget events, so the tap would otherwise reach nothing (#805;
-- #763 feeds the popup's canvas the same way). Button 1 only, like the wibox.
function M.forward(pressed, x, y, button)
  if not kb or button ~= 1 then return end
  if pressed then
    local g = kb.wb:geometry()
    press(x - g.x, y - g.y)
  else
    release()
  end
end

-- what the shown keyboard holds now, for MCP (#805): a key down and whether
-- hold-to-repeat is running; nil while hidden
function M.state()
  if not kb then return nil end
  return { pressed = kb.pressed ~= nil, repeating = kb.timer ~= nil }
end

local function on_removed(s) if kb and kb.s == s then M.hide() end end
local function on_geometry() if kb then place(); relayout() end end

function M.show(s)
  if kb or not M.available() then return kb ~= nil end
  s = s or awful.screen.focused()
  if not s then return false end
  kb = { s = s, state = keymap_state(), look = osk.look(palette.skin, palette.role), undo = {} }
  local m = osk.metrics[palette.metrics.density] or osk.metrics.normal
  kb.labels = { big = draw.label{ font = font(m.label) }, small = draw.label{ font = font(m.small) } }
  layout()
  kb.canvas = draw.canvas{ name = "vimado.oskbar",
    size = function(width) return width, kb and kb.geo.height or 0 end,
    paint = function(self, cr, w, h, ctx) if kb then paint(self, cr, w, h, ctx) end end,
    span = s.geometry.width, screen = s }
  kb.wb = wibox{ screen = s, type = "dock", ontop = true, visible = false, bg = kb.look.strip,
    widget = kb.canvas }
  kb.wb:connect_signal("button::press", function(_, x, y, button) if button == 1 then press(x, y) end end)
  kb.wb:connect_signal("button::release", function(_, _, _, button) if button == 1 then release() end end)
  place()
  kb.wb.visible = true
  for _, sig in ipairs({ "xkb::group_changed", "xkb::map_changed" }) do
    awesome.connect_signal(sig, follow)
    kb.undo[#kb.undo + 1] = function() awesome.disconnect_signal(sig, follow) end
  end
  if not hooked then hooked = digitrow.on_keys_changed(follow) end
  s:connect_signal("property::geometry", on_geometry)
  kb.undo[#kb.undo + 1] = function() if s.valid then s:disconnect_signal("property::geometry", on_geometry) end end
  awesome.emit_signal("vimado::osk", true, s)
  return true
end

-- hidden: nothing stays held (a locked modifier is released)
function M.hide()
  if not kb then return end
  local k = kb
  stop_repeat()
  local _, ops = osk.reset(k.state)
  kb = nil
  send(ops, k.state)
  for _, f in ipairs(k.undo) do f() end
  compat.edge_strut(k.wb, "bottom", 0)
  k.wb.visible = false
  awesome.emit_signal("vimado::osk", false, k.s)
end

-- the one toggle (Zk, the palette's row, the bar button): vimado's keyboard, or
-- with `osk.cmd` the external one (vimado.oskext); false when neither is here
function M.toggle()
  if kb then M.hide() return true end
  local o, ext = config.osk, require("vimado.oskext")
  if o and o.enabled and ext.enabled() then
    ext.toggle()
    awesome.emit_signal("vimado::osk", ext.visible(), nil)
    return true
  end
  return M.show()
end

-- once from vimado.setup: a screen going away takes its keyboard; a restart or
-- quit releases a locked modifier
function M.init()
  screen.connect_signal("removed", on_removed)
  awesome.connect_signal("exit", function() M.hide() end)
end

return M
