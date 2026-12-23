-- vimado/piece.lua — the gutter's minimap cell (.wm-aux-cell, #274): a shogi
-- piece, an upright 17px pentagon with a 4px roof, painted on a vimado/draw
-- canvas. The sidebar's minimap and the scroll layout's edge tabs (#610) draw
-- it. Plain at .75 (the caller's group alpha), the master a dot at the apex,
-- a promotion (agent > urgent > marked) inks glyphs, outline and a solid
-- roof, frozen dashes the outline, docked walls its left side (#651), an inset
-- (#712) tones its body, the cursor
-- fills it with the accent. A ghost (a minimized client, #738) is hollow:
-- dashed like a frozen one, faded by the caller's group alpha. A raised
-- one (a floating client, #735) is lifted as on screen: the piece and an
-- offset copy behind it share the cell's box (vimado/minimap.raised).
-- .is-big (#325): a one-column text at 13px, not 10px. Runtime.
local gears = require("gears")
local cairo = require("lgi").cairo
local palette = require("vimado.palette")
local density = require("vimado.density")
local draw = require("vimado.draw")
local inset = require("vimado.inset")
local minimap = require("vimado.minimap")

local M = {}

-- str in lb at (x, y, w, h), col at alpha
function M.label_at(lb, cr, context, str, x, y, w, h, col, alpha)
  cr:save()
  local r, g, b = gears.color.parse_color(col)
  cr:set_source_rgba(r, g, b, alpha or 1)
  lb:draw(cr, context, str, x, y, w, h)
  cr:restore()
end

-- --wm-on-fg: manga's ink, nahui's accent-fg
function M.on_fg() return palette.skin == "nahui" and palette.role.accent_fg or palette.ink end

local promoted_ink = { agent = "agent", urgent = "client_border_urgent", marked = "client_border_marked" }

-- a painter: :draw(context, cr, c, r, fg, accent) paints minimap cell c
-- (vimado/minimap.row) in box r ({ x, y, w }: its side r.w), in the line's fg
-- and the accent. Its labels are its own: make one per canvas. scale (default
-- 1) sizes its labels for a smaller piece (the bar's deck draws 13px ones, #767)
function M.new(scale)
  scale = scale or 1
  local nahui = palette.skin == "nahui"
  local function font(f) return scale == 1 and f or density.scale_font(f, scale) end
  local function label(f, valign)
    return draw.label{ font = font(f or palette.fonts.gutter_xs), valign = valign }
  end
  local big_font = density.scale_font(palette.fonts.gutter_xs, 1.3)
  local text, big = label(), label(big_font)
  -- a label over its mark: set on baselines, top-aligned (the lines are
  -- shorter than the fonts' line heights, so centred boxes would overlap)
  local text_top, small_top, big_top = label(nil, "top"), label(palette.fonts.gutter_2xs, "top"), label(big_font, "top")
  -- outline weights and dashes stay fractional (dpx rounds 1.5 to 2):
  -- manga 1.5px square, nahui 1px with rounded base corners
  local dpi = palette.metrics.dpi_scale
  local line_w = (nahui and 1 or 1.5) * dpi
  local dash = nahui and { 2 * dpi, 1.5 * dpi } or { 2.5 * dpi, 1.5 * dpi }

  -- the piece's outline (--wm-aux-piece-fill) at x, in 17ths of its side k
  local function piece(cr, x, y, k)
    local function p(px, py) return x + px * k, y + py * k end
    -- a quadratic corner (the CSS path's Q) as cairo's cubic
    local function quad(x0, y0, qx, qy, x1, y1)
      local ax, ay = p(x0 + 2 / 3 * (qx - x0), y0 + 2 / 3 * (qy - y0))
      local bx, by = p(x1 + 2 / 3 * (qx - x1), y1 + 2 / 3 * (qy - y1))
      local ex, ey = p(x1, y1)
      cr:curve_to(ax, ay, bx, by, ex, ey)
    end
    cr:new_path()
    cr:move_to(p(1, 4)); cr:line_to(p(8.5, 0.5)); cr:line_to(p(16, 4))
    if nahui then
      cr:line_to(p(17, 15)); quad(17, 15, 17, 17, 15, 17)
      cr:line_to(p(2, 17)); quad(2, 17, 0, 17, 0, 15)
    else
      cr:line_to(p(17, 17)); cr:line_to(p(0, 17))
    end
    cr:close_path()
  end
  -- str with its baseline at y
  local function label_on(lb, cr, context, str, x, y, w, col, alpha)
    M.label_at(lb, cr, context, str, x, y - lb:baseline(context, str), w, y, col, alpha)
  end
  local function fill(cr, col)
    cr:set_source(gears.color(col))
    cr:fill()
  end

  -- a raised cell's lift (#735) in box r, ink the cell's: draws the offset
  -- copy, returns the piece's smaller box
  local raise = minimap.raise(palette.skin)
  local function lift(cr, r, ink)
    local b = minimap.raised(r, palette.px(raise.off))
    local cp = b.copy
    if raise.kind == "echo" then
      cr:save()
      piece(cr, cp.x, cp.y, cp.w / 17)
      cr:clip_preserve()
      fill(cr, palette.role[raise.bg])
      piece(cr, cp.x, cp.y, cp.w / 17)
      cr:set_source(gears.color(raise.fg and palette.role[raise.fg] or ink))
      cr:set_line_width(2 * raise.line * dpi)
      cr:stroke()
      cr:restore()
    else
      piece(cr, cp.x, cp.y, cp.w / 17)
      fill(cr, ink)
    end
    -- the piece's body is open: knock it out of the copy, so the lift shows
    -- only past its right and bottom and the label reads on the line's ground
    local pc = b.piece
    cr:save()
    cr:set_operator(cairo.Operator.CLEAR)
    piece(cr, pc.x, pc.y, pc.w / 17)
    cr:fill()
    cr:restore()
    return pc
  end

  local P = {}
  function P.draw(_, context, cr, c, r, fg, accent)
    local role = palette.role
    local state = c.state and role[promoted_ink[c.state]]
    local ink_c = c.cursor and M.on_fg() or state or (c.frozen and role.client_border_frozen) or fg
    if c.raised then r = lift(cr, r, ink_c) end
    local k, y = r.w / 17, r.y
    local roof = c.cursor and (state or accent) or state
    cr:save()
    piece(cr, r.x, y, k)
    cr:clip()
    if c.cursor then cr:rectangle(r.x, y, r.w, r.w); fill(cr, accent) end
    if roof then cr:rectangle(r.x, y, r.w, 4 * k); fill(cr, roof) end
    -- docked (#651): a 3px wall on the left side under the roof, whatever the edge
    if c.docked then cr:rectangle(r.x, y + 4 * k, 3 * k, 13 * k); fill(cr, ink_c) end
    -- an inset (#712): the body under the roof toned in the cell's ink, light
    -- enough that its label reads
    if c.inset then
      local t = inset.cell_tone(palette.skin)
      cr:push_group()
      draw.tone(cr, t, ink_c, nil, r.x, y + 4 * k, r.w, 13 * k, palette.metrics.dpi_scale)
      cr:pop_group_to_source()
      cr:paint_with_alpha(t.alpha)
    end
    if c.master then -- the apex dot, knocked out of a promoted roof
      cr:arc(r.x + 8.5 * k, y + 2.7 * k, 1.1 * k, 0, 2 * math.pi)
      fill(cr, (state and not c.cursor) and role.aux_bg or ink_c)
    end
    -- the 13px body under the roof: an 8px label line over a 5px mark line
    -- (label caps 4.5-11.5, the mark's x-height 12.5-16.5); a big label
    -- (.is-big: 10px over 3px) sits a px lower
    if c.mark then
      label_on(c.big and big_top or text_top, cr, context, c.text, r.x, y + (c.big and 12.5 or 11.5) * k, r.w, ink_c)
      label_on(small_top, cr, context, c.mark, r.x, y + 16.5 * k, r.w, ink_c, 0.7)
    else
      M.label_at(c.big and big or text, cr, context, c.text, r.x, y + 4 * k, r.w, 13 * k, ink_c)
    end
    -- the outline inside the shape: the clip keeps the inner half of a
    -- doubled stroke, so it sits flush at any scale
    piece(cr, r.x, y, k)
    cr:set_source(gears.color(c.cursor and (nahui and accent or role.aux_fg) or ink_c))
    cr:set_line_width(2 * line_w)
    cr:set_line_join("MITER")
    if c.frozen or c.ghost then cr:set_dash(dash, 0) end
    cr:stroke()
    cr:restore()
  end
  return P
end

return M
