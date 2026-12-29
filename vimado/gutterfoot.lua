-- vimado/gutterfoot.lua — the bar's items drawn in the side gutter while it
-- shows (#766, BarSpace 1A; which ones: vimado/gutteritems.lua): the launcher's
-- mark (vimado/corner.lua draws it in the corner, #790) and the foot block, top
-- to bottom the palette and osk buttons (touch / tv only, as in the bar), the
-- keyboard-layout cell, the tray (the one systray, one column of 16px icons)
-- and a two-line clock. Runtime.
local wibox = require("wibox")
local gears = require("gears")
local beautiful = require("beautiful")
local palette = require("vimado.palette")
local compat = require("vimado.compat")
local ink = require("vimado.ink")
local gutteritems = require("vimado.gutteritems")
local draw = require("vimado.draw")
local drawgeom = require("vimado.drawgeom")
local lineicon = require("vimado.lineicon")

local G = {}

local function esc(s) return gears.string.xml_escape(s) end
local function span(col, s) return "<span foreground='" .. col .. "'>" .. s .. "</span>" end

local function centred(w)
  return wibox.widget{ w, halign = "center", widget = wibox.container.place }
end

-- the manga mark: ビ as a vimado.draw pictogram, the body's centrelines
-- stroked 3.5u (butt caps, miter joins), the stroke a whole px at this size,
-- and the two ticks filled
local function manga_mark(size)
  local s = size / drawgeom.MARK_UNIT
  local width = drawgeom.mark_stroke(s) / s
  return draw.pictogram{ size = size, unit = drawgeom.MARK_UNIT, name = "vimado.gutterfoot.mark",
    color = palette.role.launch_fg, paint = function(_, cr)
      cr:set_line_width(width)
      cr:set_line_cap("BUTT")
      cr:set_line_join("MITER")
      local function trace(p)
        cr:move_to(p[1][1], p[1][2])
        for i = 2, #p do cr:line_to(p[i][1], p[i][2]) end
      end
      for _, p in ipairs(drawgeom.MARK_BODY) do trace(p) end
      cr:stroke()
      for _, p in ipairs(drawgeom.MARK_TICKS) do
        trace(p)
        cr:close_path()
      end
      cr:fill()
    end }
end

-- .bs-gbtn: the launcher mark, ビ (#848, design FullGutter 6): one shape, the
-- skin its weight. manga the heavy launch_fg stroke on the line's ink block
-- (#797), nahui the accent 24-grid hairline (`launcher`). vimado/corner.lua
-- centres it in the corner (#790); vimado/wibar.lua's bar launcher and compact
-- hint use the same. opts: size (default px(22)), undo (drops the ink
-- subscriber), ground = false (a caller that brings its own block).
function G.mark(o)
  o = o or {}
  local size = o.size or palette.px(22)
  local shape
  if palette.skin == "manga" then
    shape = manga_mark(size)
  else
    shape = lineicon.new("launcher", palette.role.accent, size)
  end
  local ground = gutteritems.mark_ground(palette.skin, ink.current().color)
  if ground and o.ground ~= false then
    local mark = wibox.widget{ shape, bg = ground, widget = wibox.container.background }
    -- the corner lives in the bar's wibox: keep it in the line's ink (undo
    -- drops the subscriber when RandR replaces the screen)
    local function paint(st) mark.bg = st.color end
    ink.subscribe(paint)
    if o.undo then o.undo[#o.undo + 1] = function() ink.unsubscribe(paint) end end
    return mark
  end
  return shape
end

-- the look the bar's systray had before the gutter first took it; whether
-- the gutter's look is the one set now
local bar_look, applied

local function systray_screen()
  local on = beautiful.systray_screen -- unset: awesome's "primary"
  if on and on ~= "primary" then return on end
  return screen.primary
end

-- set the systray's look for where it shows now: vertical while the gutter on
-- its screen shows and holds it, the bar's otherwise. A gutter show / hide or
-- rebuild only.
function G.sync_tray()
  local st = wibox.widget.systray()
  if not st.set_horizontal then return end -- a backend without the 4.3 calls
  if not bar_look then
    bar_look = { horizontal = true, base_size = nil, spacing = beautiful.systray_icon_spacing,
      bg = beautiful.bg_systray }
  end
  local s = systray_screen()
  local in_gutter = (s and s.valid and gutteritems.in_gutter(s.vimado_gutter_shown, s.vimado_gutter_items, "tray")) == true
  if in_gutter == (applied or false) then return end
  applied = in_gutter
  local look = gutteritems.tray_look(in_gutter, palette.role.aux_bg, bar_look, palette.px)
  beautiful.systray_icon_spacing, beautiful.bg_systray = look.spacing, look.bg
  st:set_base_size(look.base_size)
  st:set_horizontal(look.horizontal)
end

-- the tray's look follows every gutter show / hide and rebuild (once per session)
local wired
function G.wire()
  if wired then return end
  wired = true
  awesome.connect_signal("vimado::gutter_shown", G.sync_tray)
  awesome.connect_signal("vimado::gutter_items", G.sync_tray)
  screen.connect_signal("primary_changed", G.sync_tray)
end

-- the tray: no icons, no cell (its gaps would be a blank row)
local function tray(trash)
  local st = wibox.widget.systray()
  local w = centred(st)
  if type(awesome.systray) ~= "function" then return w end
  local function upd() w.visible = (awesome.systray()) > 0 end
  awesome.connect_signal("systray::update", upd)
  trash[#trash + 1] = function() awesome.disconnect_signal("systray::update", upd) end
  upd()
  return w
end

-- two lines of digits (%H over %M, bold mono 20px), the day (%a over %d) in
-- 9px under them. manga: the clock-bg block with the clock-day-bg badge; nahui
-- plain aux-fg. A fixed format: wibar.clock_format stays the bar's.
local function clock(s, trash)
  local role, manga, px = palette.role, palette.skin == "manga", palette.px
  local fg = manga and role.clock_fg or role.aux_fg
  local function digits() return wibox.widget{ font = palette.fonts.gutter_clock, [compat.ALIGN] = "center",
    widget = wibox.widget.textbox } end
  local hh, mm = digits(), digits()
  -- the day's two words on two lines: one line of them is wider than the 32px gutter
  local function small() return wibox.widget{ font = palette.fonts.gutter_clock_day, [compat.ALIGN] = "center",
    widget = wibox.widget.textbox } end
  local wday, mday = small(), small()
  local badge = wibox.widget{ centred(wday), centred(mday), layout = wibox.layout.fixed.vertical }
  local badge_pad = wibox.widget{ badge, left = px(3), right = px(3), widget = wibox.container.margin }
  if manga then
    badge = wibox.widget{ badge_pad, bg = role.clock_day_bg, widget = wibox.container.background }
  end
  local stack = wibox.widget{ centred(hh), centred(mm),
    { centred(badge), top = px(2), widget = wibox.container.margin },
    layout = wibox.layout.fixed.vertical }
  local last
  local function tick()
    local h, m, a, d = os.date("%H"), os.date("%M"), os.date("%a"):upper(), os.date("%d")
    local k = h .. m .. a .. d
    if k == last then return end
    last = k
    hh.markup, mm.markup = span(fg, h), span(fg, m)
    local dfg = manga and role.clock_day or role.aux_label
    wday.markup, mday.markup = span(dfg, esc(a)), span(dfg, esc(d))
  end
  local timer = gears.timer{ timeout = 15, autostart = true, call_now = true, callback = tick }
  trash[#trash + 1] = function() timer:stop() end
  if not manga then return stack end

  local pad = wibox.widget{ stack, left = px(7), right = px(7), top = px(4), bottom = px(3),
    widget = wibox.container.margin }
  -- the block's side padding gives way in a gutter narrower than the digits + 14px
  local digits_w
  local function fit()
    if not s.valid then return end
    digits_w = digits_w or (compat.preferred_size(hh, s))
    local edge = require("vimado.skin").traits[palette.skin].gutter_edge
    local p = px(gutteritems.clock_pad((require("vimado.gutter").width(s) - edge - 2 * px(4)) / px(1),
      digits_w / px(1)))
    if pad.left ~= p then pad.left, pad.right = p, p end
    -- the day badge's 3px pads give way with the block's
    local b = math.min(px(3), p)
    if badge_pad.left ~= b then badge_pad.left, badge_pad.right = b, b end
  end
  local function on_width(sc) if sc == s then fit() end end
  awesome.connect_signal("vimado::gutter_width", on_width)
  trash[#trash + 1] = function() awesome.disconnect_signal("vimado::gutter_width", on_width) end
  fit()
  return wibox.widget{ pad, bg = role.clock_bg, widget = wibox.container.background }
end

local function item(s, id, trash)
  if id == "tray" then return tray(trash) end
  if id == "clock" then return clock(s, trash) end
  local w = require("vimado.wibar").gutter_cell(id, trash)
  return w and centred(w)
end

-- a run of moved ids (gutteritems.blocks) -> the block: ids top to bottom,
-- centred, 6px apart; `head`: above the minimap (its rule under it), else the
-- foot (the rule above it, as the sys section's)
function G.block(s, ids, head, trash, edge, rule)
  local px = palette.px
  local box = { spacing = px(6), layout = wibox.layout.fixed.vertical }
  -- nahui's 24px digits need the room in a 32px gutter: 3px a side, not 4
  local side = px(head and 6 or palette.skin == "nahui" and 3 or 4)
  for _, id in ipairs(ids) do box[#box + 1] = item(s, id, trash) end
  return wibox.widget{
    { box, left = side, right = side, top = px(head and 4 or 6),
      bottom = px(head and 4 or 6), widget = wibox.container.margin },
    top = head and 0 or edge, bottom = head and edge or 0, color = rule, widget = wibox.container.margin }
end

return G
