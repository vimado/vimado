-- vimado/bardeck.lua — the bar's minimap while the gutter hides (#767; the vimado
-- artifact's BarSpace card, 2A spine): the deck vimado/deck.lua lays out, drawn
-- on one vimado/draw canvas in the taglist's cell. Each line a card (aux-bg,
-- 1px aux-fg; nahui border-strong, 2px radius), the viewed one on top (1.5px
-- edge, manga a 2px fg-1 offset) with its number in the accent and its
-- clients as 13px pieces (vimado/piece.lua, the gutter's, scaled); the others
-- numbered slivers. Paragraph ink a 2px top edge (manga), urgent in
-- client-border-urgent, a mark the task-mark badge on the sliver. A click
-- views that line, a scroll steps lines.
--
-- Work per line switch: one delayed call (the switch's signals coalesce into
-- it, after tagfocus's focus), one pass over the screen's clients, one key
-- compare, one paint of this canvas (a relayout only when its width changes).
-- Nothing runs while the deck is hidden (the gutter shows): it catches up on
-- show. Runtime.
local awful = require("awful")
local gears = require("gears")
local cairo = require("lgi").cairo
local wibox = require("wibox")
local palette = require("vimado.palette")
local config = require("vimado.config")
local ink = require("vimado.ink")
local aux = require("vimado.aux")
local deck = require("vimado.deck")
local minimap = require("vimado.minimap")
local termname = require("vimado.termname")
local liner = require("vimado.liner")
local insetmat = require("vimado.insetmat")
local compat = require("vimado.compat")
local draw = require("vimado.draw")
local piece = require("vimado.piece")
local hold = require("vimado.hold")

local B = {}

local function esc(s) return gears.string.xml_escape(s) end

-- the gutter's guard for minimap.labels / minimap.marks functions: the same
-- sites, so an error toasts once for both bars
local function guarded(fn, knob)
  return require("vimado.guard").wrap(fn, knob, { title = "vimado · gutter" })
end

-- B.new(s, undo) -> the deck's canvas, with :show(on) (the cell shows it
-- while the gutter hides; hidden, it repaints nothing)
function B.new(s, undo)
  local nahui = palette.skin == "nahui"
  local role = palette.role
  local function sub(f) undo[#undo + 1] = f end

  -- the card's 96-dpi px (the BarSpace card's .bs-card): boxes in whole px,
  -- borders fractional, as the card's 1.5px are
  local k, dk = palette.metrics.chrome_scale, palette.metrics.dpi_scale
  local bar_h = palette.metrics.wibar_height
  local piece_px = palette.px(13)
  local border, top_border = 1 * dk, 1.5 * dk
  local metrics = { x0 = palette.px(4), right = palette.px(4), top = palette.px(4), h = bar_h - palette.px(8),
    drop = 1.5 * k, num_min = palette.px(7), inner = palette.px(4.5), sliver = palette.px(8),
    pad = palette.px(6), mark = palette.px(7), gap = palette.px(2), piece = piece_px, piece_gap = palette.px(2),
    tail = palette.px(5.5), overlap = palette.px(3), para_gap = nahui and palette.px(3) or 0 }
  local shadow = palette.px(2)
  local radius = nahui and palette.px(2) or 0
  local badge_w, badge_h = palette.px(8), palette.px(9)
  local num_font, badge_font = palette.fonts.gutter_xs, palette.fonts.gutter_2xs
  local cap = config.minimap.cols * config.minimap.rows

  -- text widths in the font they are drawn with
  local measure, measured = wibox.widget.textbox(), {}
  local function text_w(text, font)
    local key = font .. "\0" .. text
    if not measured[key] then
      measure.font = font
      measure.markup = esc(text)
      measured[key] = (compat.preferred_size(measure, s))
    end
    return measured[key]
  end

  -- labels (minimap.labels, then what runs in a terminal), kept per client
  local rules = {}
  for i, r in ipairs(config.minimap.labels or {}) do
    rules[i] = type(r) == "function" and guarded(r, ("minimap.labels[%d]"):format(i)) or r
  end
  local labels = setmetatable({}, { __mode = "k" })
  local function label_of(c)
    if labels[c] == nil then
      local tn = termname.client(c, config)
      labels[c] = minimap.label(rules, c.class, c.name, { client = c }) or (tn and tn.label) or false
    end
    return labels[c] or nil
  end
  local show_marks = config.minimap.marks
  if type(show_marks) == "function" then show_marks = guarded(show_marks, "minimap.marks") end
  local function letter_of(c)
    local own = c.vimado_mark and c.vimado_mark:sub(1, 1) or nil
    return minimap.letter(show_marks, { client = c, mark = own }, own)
  end

  -- the model: the deck's lines, the viewed line's row, their key and boxes
  local model, row, plan = { lines = {}, view = 1 }, { cells = {} }, { cards = {}, width = 0 }
  local extent_w = 0 -- the canvas's width (render)
  local targets = {} -- each entry's tag
  local accent, key, shown = nil, nil, false

  -- one pass over the screen's clients: each line's urgent and first mark
  -- letter, the viewed line's words (as the gutter's: cut, sticky and
  -- scratch ones absent, a minimized one a ghost)
  local function gather()
    local view_t = aux.primary_tag(s)
    local per = {}
    for i in ipairs(s.tags) do per[i] = {} end
    local words = {}
    for _, c in ipairs(client.get(s)) do
      local word = awful.client.focus.filter(c) and not (c.hidden or c.sticky or c.vimado_scratch)
      for _, ct in ipairs(c:tags()) do
        local p = ct.index and per[ct.index]
        if p and word then p.n = (p.n or 0) + 1 end
        if p and ct ~= view_t then
          if c.urgent and not c.vimado_cut then p.urgent = true end
          if word and not p.letter then p.letter = letter_of(c) end
        end
        if word and ct == view_t then
          words[#words + 1] = { id = compat.client_id(c), class = c.class, label = label_of(c), ghost = c.minimized or nil,
            agent = c.vimado_agent, urgent = c.urgent, marked = c.marked, frozen = c.vimado_frozen,
            docked = c.vimado_docked, inset = insetmat.is(c) or nil, raised = insetmat.lifted(c) or nil }
        end
      end
    end
    local tags = {}
    for i, t in ipairs(s.tags) do
      tags[i] = { fold = t.vimado_fold, closed = t.vimado_fold_closed, urgent = per[i].urgent, letter = per[i].letter }
    end
    local most = 0 -- the most words a line has: the width the deck keeps (deck.extent)
    for i in ipairs(s.tags) do most = math.max(most, per[i].n or 0) end
    local focus = client.focus
    return deck.lines(tags, liner.inks(s), view_t and view_t.index, palette.skin),
      minimap.row(words, focus and compat.client_id(focus), cap), most
  end

  local painter = piece.new(piece_px / palette.px(17))
  local num_label = draw.label{ font = num_font, markup = true }
  local badge_label = draw.label{ font = badge_font }
  local more_label = draw.label{ font = palette.fonts.gutter_2xs }

  local function fill(cr, col)
    cr:set_source(gears.color(col))
    cr:fill()
  end
  local function card_path(cr, x, y, w, h)
    cr:new_path()
    if radius > 0 then
      cr:save(); cr:translate(x, y); gears.shape.rounded_rect(cr, w, h, radius); cr:restore()
    else
      cr:rectangle(x, y, w, h)
    end
  end
  local function text_at(lb, cr, context, markup, x, y, w, h, col)
    cr:save()
    cr:set_source(gears.color(col))
    lb:draw(cr, context, markup, x, y, w, h)
    cr:restore()
  end

  -- the viewed card's pieces and +n, painted at (ox, oy) -> cr's offset
  local function paint_pieces(cr, context, c, ox, oy)
    for i, p in ipairs(c.pieces) do
      local cell = row.cells[i]
      cr:push_group()
      painter:draw(context, cr, cell, { x = p.x - ox, y = p.y - oy, w = p.w }, role.aux_fg, accent)
      cr:pop_group_to_source()
      local strong = cell.cursor or cell.master or cell.state or cell.frozen or cell.docked
      cr:paint_with_alpha(cell.ghost and 0.4 or strong and 1 or 0.75)
    end
    if c.more then -- +n: the gutter's dashed box, filled while the cursor is in it
      local r, lw = c.more, dk
      local x, y = r.x - ox, r.y - oy
      local lit = row.more_cursor
      if lit then cr:rectangle(x, y, r.w, r.h); fill(cr, accent) end
      text_at(more_label, cr, context, "+" .. row.more, x, y, r.w, r.h, lit and piece.on_fg() or role.aux_fg)
      cr:set_source(gears.color(lit and accent or role.aux_fg))
      cr:set_line_width(lw); cr:set_dash({ 2 * lw, lw }, 0)
      cr:rectangle(x + lw / 2, y + lw / 2, r.w - lw, r.h - lw); cr:stroke()
      cr:set_dash({}, 0)
    end
  end
  -- the pieces as one image per row look (#767): a switch back to a line
  -- whose clients look the same paints it, not each piece. A few rows kept
  local images, n_images = {}, 0
  local function pieces_of(context, c)
    local last = c.more or c.pieces[#c.pieces]
    if not last then return nil end
    local first = c.pieces[1] or c.more
    local x0, y0 = math.floor(first.x), math.floor(first.y)
    local w, h = math.ceil(last.x + last.w) - x0, math.ceil(first.y + first.h) - y0
    -- the pieces sit the same relative to the first wherever the card is
    local k2 = table.concat({ minimap.key(row), accent, w, h, first.x - x0, first.y - y0 }, "\1")
    local img = images[k2]
    if not img then
      if n_images >= 12 then images, n_images = {}, 0 end
      local surf = cairo.ImageSurface(cairo.Format.ARGB32, w, h)
      paint_pieces(cairo.Context(surf), context, c, x0, y0)
      img = surf
      images[k2], n_images = img, n_images + 1
    end
    return img, x0, y0
  end

  local function paint_card(cr, context, c)
    local l = model.lines[c.line]
    local edge = l.urgent and role.client_border_urgent or (nahui and role.border_strong or role.aux_fg)
    local bw = c.top and top_border or border
    if c.top and not nahui then -- the hard offset (manga)
      cr:rectangle(c.x + shadow, c.y + shadow, c.w, c.h); fill(cr, role.fg_1)
    end
    cr:save()
    card_path(cr, c.x, c.y, c.w, c.h)
    cr:clip_preserve()
    fill(cr, role.aux_bg)
    -- a paragraph's ink: a 2px edge along the top (manga)
    if l.ink and not nahui then
      cr:rectangle(c.x, c.y, c.w, palette.px(2)); fill(cr, palette.ansi[l.ink])
    end
    -- a closed fold: a hairline frame 4px inside (.is-fold)
    if l.fold and not c.top then
      local o = palette.px(4) + 0.5 * dk
      cr:rectangle(c.x + o, c.y + o, c.w - 2 * o, c.h - 2 * o)
      cr:set_source(gears.color(role.aux_fg)); cr:set_line_width(dk); cr:stroke()
    end
    -- the border inside the card: the clip keeps a doubled stroke's inner half
    card_path(cr, c.x, c.y, c.w, c.h)
    cr:set_source(gears.color(edge)); cr:set_line_width(2 * bw); cr:stroke()
    cr:restore()
    local num_col = l.urgent and role.client_border_urgent or (c.top and accent or role.aux_label)
    text_at(num_label, cr, context, c.top and "<b>" .. esc(l.label) .. "</b>" or esc(l.label),
      c.num.x, c.y, c.num.w, c.h, num_col)
    if c.top then
      local img, x, y = pieces_of(context, c)
      if img then cr:set_source_surface(img, x, y); cr:paint() end
    elseif l.letter then
      local b = deck.badge(c, border, math.max(badge_w, text_w(l.letter, badge_font) + palette.px(2)), badge_h)
      cr:rectangle(b.x, b.y, b.w, b.h); fill(cr, role.task_mark)
      text_at(badge_label, cr, context, esc(l.letter), b.x, b.y, b.w, b.h, role.task_mark_fg)
    end
  end

  local self = draw.canvas{ name = "vimado.bardeck", screen = s,
    size = function(_, height) return extent_w, math.min(height, bar_h) end,
    paint = function(_, cr, _, _, context)
      for _, c in ipairs(plan.cards) do paint_card(cr, context, c) end
    end }

  local function more_w(n)
    return math.max(piece_px, text_w("+" .. n, palette.fonts.gutter_2xs) + 2 * palette.px(1) + 2 * dk)
  end
  local shape -- the key extent_w was taken for: the lines and the most words, not the view
  local function render()
    if not shown or not s.valid then return end
    local d, r, most = gather()
    accent = ink.current().color
    local k2 = deck.key(d, r, { accent, most })
    if k2 == key then return end
    key, model, row = k2, d, r
    local num = {}
    for _, l in ipairs(d.lines) do num[l.label] = num[l.label] or text_w(l.label, num_font) end
    local t = {}
    for name, v in pairs(metrics) do t[name] = v end
    t.num, t.cells, t.more = num, #r.cells, r.more and more_w(r.more) or nil
    plan = deck.layout(d, t)
    -- the width the cell keeps: the widest view at the most words (#767: a
    -- switch must not relay out the bar), taken again only when that changes
    local old_w = extent_w
    local sk = deck.key({ lines = d.lines, view = 0 }, { cells = {} }, { most })
    if sk ~= shape then
      shape = sk
      local over = most > cap
      t.cells, t.more = over and cap - 1 or most, over and more_w(most - cap + 1) or nil
      extent_w = math.max(deck.extent(d, t), plan.width)
    end
    extent_w = math.max(extent_w, plan.width)
    for i, l in ipairs(d.lines) do targets[i] = s.tags[l.index] end
    for i = #d.lines + 1, #targets do targets[i] = nil end
    rawset(self, "vimado_text", deck.text(d, r)) -- labels and initials only, never a title (#275)
    if extent_w ~= old_w then self:relayout() else self:redraw() end
  end

  local pending = false
  local function schedule()
    if pending or not shown then return end
    pending = true
    gears.timer.delayed_call(function() pending = false; render() end)
  end
  local function on_client(c) if not c or not c.valid or c.screen == s then schedule() end end
  local function on_tag(t) if t.screen == s then schedule() end end
  local function on_screen(on) if on == s then schedule() end end

  for _, sig in ipairs({ "focus", "unfocus", "manage", "unmanage", "tagged", "untagged", "swapped",
      "property::screen", "property::minimized", "property::hidden", "property::sticky", "property::urgent",
      "property::vimado_mark", "property::vimado_scratch", "property::marked", "property::vimado_agent",
      "property::vimado_frozen", "property::vimado_docked", "property::floating", "property::fullscreen",
      "property::maximized" }) do
    local name = compat.signal(sig)
    client.connect_signal(name, on_client)
    sub(function() client.disconnect_signal(name, on_client) end)
  end
  -- a label follows the title (a terminal's program, #710) and the class
  local function relabel(c)
    if labels[c] == nil then return end
    labels[c] = nil
    on_client(c)
  end
  for _, sig in ipairs({ "property::name", "property::class" }) do
    client.connect_signal(sig, relabel)
    sub(function() client.disconnect_signal(sig, relabel) end)
  end
  for _, sig in ipairs({ "property::selected", "property::activated", "property::index", "property::hide" }) do
    tag.connect_signal(sig, on_tag)
    sub(function() tag.disconnect_signal(sig, on_tag) end)
  end
  for _, sig in ipairs({ "vimado::folds", "vimado::paragraphs", "vimado::lines" }) do
    awesome.connect_signal(sig, on_screen)
    sub(function() awesome.disconnect_signal(sig, on_screen) end)
  end
  local ink_sub = ink.subscribe(schedule)
  sub(function() ink.unsubscribe(ink_sub) end)

  -- a click views the card's line (a long press toggles it, as the
  -- taglist's), a scroll steps the lines the bar shows (awful skips hidden ones)
  self:connect_signal("button::press", function(_, x, y, button)
    if button == 4 or button == 5 then
      awful.tag.viewidx(button == 4 and -1 or 1, s)
      return
    end
    if button ~= 1 and button ~= 3 then return end
    local c = deck.hit(plan, x, y)
    local t = c and targets[c.line]
    if not (t and t.valid) then return end
    if button == 3 then awful.tag.viewtoggle(t); return end
    local function view() if t.valid then t:view_only() end end
    if hold.on() then hold.press(view, function() if t.valid then awful.tag.viewtoggle(t) end end) else view() end
  end)

  -- on: the gutter hides and the deck takes the taglist's place
  function self.show(_, on)
    shown = on and true or false
    if shown then render() end
  end
  return self
end

return B
