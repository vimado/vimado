-- vimado/edgetabs.lua — the scroll layout's edge tabs (#610, ADR 0027, the
-- artifact's Layouts card, .wm-edge-tab): one wibox per screen edge with
-- hidden words, drawn on a vimado/draw canvas in the gutter's look: aux-bg, a
-- hairline on its inner side (nahui aux-rule, manga aux-fg), a chevron
-- pointing out (aux-label), the next hidden word as a gutter piece
-- (vimado/piece) and "+n". hit_min wide, the strip's height; a tap scrolls one
-- column that way. Not ontop: a floating or fullscreen client covers it, and
-- no tiled one does (the layout reserves its width). Redrawn on every arrange
-- of its screen, which also hides it when the line leaves the layout. The
-- model is vimado/edgetab (pure). Runtime.
local edgetab = require("vimado.edgetab")

local M = {}

local per = setmetatable({}, { __mode = "k" }) -- screen -> { before, after }

-- one tab's wibox and canvas on screen s
local function make(s, side)
  local wibox, gears = require("wibox"), require("gears")
  local palette, draw = require("vimado.palette"), require("vimado.draw")
  local piece, skin = require("vimado.piece"), require("vimado.skin")
  local scroll = require("vimado.layouts.scroll")
  local painter = piece.new()
  local chev = draw.label{ font = palette.fonts.mono }
  local count = draw.label{ font = palette.fonts.gutter_2xs, markup = true }
  local tab, rtl, hover = nil, false, false
  local function fill(cr, col)
    cr:set_source(gears.color(col))
    cr:fill()
  end
  -- .wm-edge-tab: padding 8px 0, a column centred, gap 6px: the chevron
  -- (12px), the piece (17px), "+n" (9px bold)
  local function paint(_, cr, w, h, context)
    if not tab then return end
    local role = palette.role
    cr:rectangle(0, 0, w, h); fill(cr, hover and role.aux_tag_bg_selected or role.aux_bg)
    local hair = palette.dpx(skin.traits[palette.skin].gutter_edge)
    local inner_left = edgetab.screen_side(side, rtl) == "right"
    cr:rectangle(inner_left and 0 or w - hair, 0, hair, h)
    fill(cr, palette.skin == "nahui" and role.aux_rule or role.aux_fg)
    local y, gap, cell = palette.px(8), palette.px(6), palette.px(17)
    local chev_h = palette.px(12)
    piece.label_at(chev, cr, context, edgetab.chevron(side, rtl), 0, y, w, chev_h, role.aux_label)
    y = y + chev_h + gap
    painter:draw(context, cr, tab.cell, { x = math.floor((w - cell) / 2), y = y, w = cell }, role.aux_fg, nil)
    y = y + cell + gap
    piece.label_at(count, cr, context, "<b>+" .. tab.count .. "</b>", 0, y, w, palette.px(9), role.aux_fg)
  end
  local width, height = 1, 1
  local canvas = draw.canvas{ name = "vimado.edgetab", screen = s, paint = paint,
    size = function(w, h) return math.min(width, w), math.min(height, h) end }
  local wb = wibox{ screen = s, visible = false, ontop = false, type = "dock",
    bg = palette.role.aux_bg, widget = canvas }
  canvas:connect_signal("button::press", function(_, _, _, button)
    if button == 1 then scroll.scroll(s, edgetab.step(side)) end
  end)
  wb:connect_signal("mouse::enter", function() hover = true; canvas:redraw() end)
  wb:connect_signal("mouse::leave", function() hover = false; canvas:redraw() end)
  local key
  local self = {}
  -- t: a vimado/edgetab tab, or nil to hide; geo its rect
  function self.show(t, geo, r)
    if not t then
      if wb.visible then wb.visible = false end
      key = nil
      return
    end
    local k = edgetab.key(t) .. (r and "r" or "") .. ("\1%d,%d,%d,%d"):format(geo.x, geo.y, geo.width, geo.height)
    if k == key and wb.visible then return end
    key = k
    tab, rtl = t, r
    rawset(canvas, "vimado_text", edgetab.text(t, r))
    if width ~= geo.width or height ~= geo.height then
      width, height = geo.width, geo.height
      canvas:relayout()
    else
      canvas:redraw()
    end
    wb:geometry(geo)
    wb.visible = true
  end
  function self.destroy() wb.visible = false end
  self.wibox = wb
  return self
end

-- the next hidden words' looks, from their clients (the gutter's fields)
local function words_of(v)
  local config, minimap = require("vimado.config"), require("vimado.minimap")
  local out = {}
  for _, side in ipairs(edgetab.SIDES) do
    local id = (v[side] or {})[1]
    local c = id and v.clients[id]
    if c and c.valid then
      out[id] = { class = c.class, label = minimap.label(config.minimap.labels, c.class, c.name),
        agent = c.vimado_agent, urgent = c.urgent, marked = c.marked, frozen = c.vimado_frozen }
    end
  end
  return out
end

-- s's tabs from its active line's last arranged view
function M.update(s)
  if not s or not s.valid then return end
  local awful, scroll = require("awful"), require("vimado.layouts.scroll")
  local t = require("vimado.aux").primary_tag(s)
  local v = t and awful.layout.get(s) == scroll and scroll.view(t)
  local tabs = v and edgetab.tabs(v, words_of(v), v.first, v.edge) or {}
  local mine = per[s]
  if not mine then
    if not next(tabs) then return end
    mine = {}
    per[s] = mine
  end
  for _, side in ipairs(edgetab.SIDES) do
    local tb = tabs[side]
    if tb and not mine[side] then mine[side] = make(s, side) end
    if mine[side] then
      mine[side].show(tb, tb and edgetab.rect(v.area, side, v.rtl, v.tab), v and v.rtl)
    end
  end
end

-- the tabs' wiboxes on s (the MCP widget tree, tests)
function M.wiboxes(s)
  local out = {}
  for _, side in ipairs(edgetab.SIDES) do
    local tb = per[s] and per[s][side]
    if tb and tb.wibox.visible then out[side] = tb.wibox end
  end
  return out
end

function M.setup()
  local awful = require("awful")
  awful.screen.connect_for_each_screen(function(s)
    s:connect_signal("arrange", M.update)
  end)
  screen.connect_signal("removed", function(s)
    for _, tb in pairs(per[s] or {}) do tb.destroy() end
    per[s] = nil
  end)
  -- the next hidden word's look (its state ink, label) changes without an arrange
  local function restate(c) if c.screen then M.update(c.screen) end end
  for _, sig in ipairs({ "property::urgent", "property::marked", "property::class", "property::name",
      "property::vimado_agent", "property::vimado_frozen" }) do
    client.connect_signal(sig, restate)
  end
end

return M
