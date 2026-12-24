-- vimado/tabdrop.lua — the `+n` drop list (#768, design BarSpace 3A): the
-- clients folded behind the bar's `+n`, one row each (glyph, name, mark;
-- urgent in client-border-urgent), under the bar, right edge on `+n`'s. A
-- click on a row focuses its client, as a chip does. One vimado/draw canvas in
-- an ontop wibox; geometry and hit test are vimado/bartab.lua's (drop,
-- drop_hit). Closes on a pick, on `+n` again, when the pointer leaves it,
-- on a focus change or a tag switch. Runtime.
local awful = require("awful")
local wibox = require("wibox")
local gears = require("gears")
local palette = require("vimado.palette")
local config = require("vimado.config")
local draw = require("vimado.draw")
local bartab = require("vimado.bartab")
local tasklist = require("vimado.tasklist")
local termname = require("vimado.termname")

local M = {}

local open -- { wb, more, clients }

local function esc(s) return gears.string.xml_escape(s or "") end
local function span(col, s) return "<span foreground='" .. col .. "'>" .. s .. "</span>" end
local function nahui() return palette.skin == "nahui" end

function M.is_open(more) return open ~= nil and open.more == more end

function M.close()
  if not open then return end
  local o = open
  open = nil
  o.wb.visible = false
  if o.more.set_open then o.more.set_open(false) end
end

local function metrics()
  return { row = palette.px(22), pad = palette.px(3), shadow = nahui() and 0 or palette.px(4),
    border = nahui() and palette.dpx(1) or palette.dpx(1) }
end

-- open(more, clients, anchor, s): the list for `clients` under s's bar;
-- anchor: `+n`'s { x, w } on the screen
local function show(more, clients, anchor, s)
  local role = palette.role
  local m = metrics()
  local name_l = draw.label{ font = palette.fonts.ui_sm, align = "left", markup = true }
  local glyph_l = draw.label{ font = palette.fonts.mono_sm, markup = true }
  local mark_l = draw.label{ font = palette.fonts.mark, markup = true }
  local ctx = { dpi = s.dpi }
  local rows, widest = {}, 0
  for i, c in ipairs(clients) do
    local n = termname.client(c, config)
    local name = tasklist.label(c, false, config.tasklist.max_chars, n)
    rows[i] = { glyph = termname.glyph(c.class, n), name = name, mark = c.vimado_mark or "", urgent = c.urgent }
    widest = math.max(widest, name_l:width(ctx, esc(name)))
  end
  local gw, mw, gap = palette.px(12), palette.px(14), palette.px(6)
  local width = math.max(palette.px(150), 2 * palette.px(9) + gw + gap + widest + gap + mw) + m.shadow
  local wa = s.workarea
  local r = bartab.drop(#rows, { row = m.row, pad = m.pad, width = width }, anchor,
    { x = wa.x, y = wa.y, w = wa.width })
  local h = r.h + m.shadow
  local canvas = draw.canvas{ name = "vimado.tabdrop", screen = s,
    size = function() return r.w, h end,
    paint = function(_, cr, w, ch)
      local bw, bh = w - m.shadow, ch - m.shadow
      if m.shadow > 0 then
        cr:set_source(gears.color(role.fg_1))
        cr:rectangle(m.shadow, m.shadow, bw, bh)
        cr:fill()
      end
      cr:set_source(gears.color(nahui() and role.border_strong or role.fg_1))
      cr:rectangle(0, 0, bw, bh)
      cr:fill()
      cr:set_source(gears.color(role.wibar_bg))
      cr:rectangle(m.border, m.border, bw - 2 * m.border, bh - 2 * m.border)
      cr:fill()
      local x0 = palette.px(9)
      for i, row in ipairs(rows) do
        local y = m.pad + (i - 1) * m.row
        local fg = row.urgent and role.client_border_urgent or role.task_fg_normal
        glyph_l:draw(cr, ctx, span(fg, esc(row.glyph)), x0, y, gw, m.row)
        local nx = x0 + gw + gap
        local right = bw - x0
        if row.mark ~= "" then
          local mh = palette.px(14)
          local my = y + math.floor((m.row - mh) / 2)
          cr:set_source(gears.color(role.task_mark))
          cr:rectangle(right - mw, my, mw, mh)
          cr:fill()
          mark_l:draw(cr, ctx, "<span font_weight='700'>" .. span(role.task_mark_fg, esc(row.mark)) .. "</span>",
            right - mw, my, mw, mh)
          right = right - mw - gap
        end
        name_l:draw(cr, ctx, span(fg, esc(row.name)), nx, y, math.max(0, right - nx), m.row)
      end
    end }
  local wb = wibox{ screen = s, x = r.x, y = r.y, width = r.w, height = h, ontop = true, visible = false,
    type = "dropdown_menu", bg = "#00000000", widget = canvas }
  canvas:connect_signal("button::press", function(_, _, y, button)
    if button ~= 1 then return end
    local i = bartab.drop_hit(y, m, #rows)
    local c = i and clients[i]
    M.close()
    if c and c.valid then c:emit_signal("request::activate", "tasklist", { raise = true }) end
  end)
  local entered = false
  wb:connect_signal("mouse::enter", function() entered = true end)
  wb:connect_signal("mouse::leave", function() if entered then M.close() end end)
  open = { wb = wb, more = more, clients = clients }
  wb.visible = true
  if more.set_open then more.set_open(true) end
end

-- toggle(more): opens the list of more.folded under the bar, or closes it.
-- `+n`'s place comes from the click (mouse.current_widget_geometry), else
-- the pointer's x.
function M.toggle(more)
  if M.is_open(more) then return M.close() end
  M.close()
  local live = {}
  for _, c in ipairs(more.folded or {}) do
    if c.valid then live[#live + 1] = c end
  end
  if #live == 0 then return end
  local s = live[1].screen or awful.screen.focused()
  local g, wb = mouse.current_widget_geometry, mouse.current_wibox
  local anchor = (g and wb) and { x = wb.x + g.x, w = g.width } or { x = mouse.coords().x, w = 0 }
  show(more, live, anchor, s)
end

client.connect_signal("focus", M.close)
tag.connect_signal("property::selected", M.close)

return M
