-- vimado/sidebar.lua — vimado aux wibar (mockup .awm-sidebar): a paper
-- column (metrics.sidebar_width, 32px normal) on the left with the document's
-- minimap (one row per line: its number and a cell per client, vimado/minimap,
-- #226), sys widgets and a rotated player. The column grows by cells only.
-- On portrait screens it becomes a bottom row (vimado.aux decides). Zb
-- toggles it; the top wibar then lists all tags instead of the viewed ones.
local luacompat = require("vimado.luacompat")
local awful = require("awful")
local wibox = require("wibox")
local gears = require("gears")
local beautiful = require("beautiful")
local palette = require("vimado.palette")
local skin = require("vimado.skin")
local config = require("vimado.config")
local ink = require("vimado.ink")
local aux = require("vimado.aux")
local states = require("vimado.states")
local minimap = require("vimado.minimap")
local liner = require("vimado.liner")
local density = require("vimado.density")
local wibar_gradient = require("vimado.wibar_gradient")
local sysmon = require("vimado.widgets.sysmon")
local volume = require("vimado.widgets.volume")
local mpd = require("vimado.widgets.mpd")
local fold = require("vimado.fold")
local linefold = require("vimado.linefold")
local folder = require("vimado.folder")
local ui = require("vimado.ui")
local compat = require("vimado.compat")
local draw = require("vimado.draw")
local hold = require("vimado.hold")

local S = {}

local function esc(s) return gears.string.xml_escape(s) end
local function span(col, s)
  return "<span foreground='"..col.."'>"..s.."</span>"
end

-- click a cell: view its line (the row's own button does) and focus it
local function focus_cell(c)
  if c and c.valid then c:emit_signal("request::activate", "vimado.minimap", { raise = true }) end
end

-- the skin's gutter weights (skin.traits): the strip's edge and the section
-- rules, 1.5px (2) in manga, a hairline in nahui
local function edge_px() return skin.traits[palette.skin].gutter_edge end

-- the rule between sections (border-top / border-left)
local function section(w, horiz)
  local e = edge_px()
  return wibox.widget{ w,
    top = horiz and 0 or e, left = horiz and e or 0,
    color = palette.role.aux_border, widget = wibox.container.margin }
end

-- fill-only boxes (state bar, occupancy dot) get an empty textbox child:
-- 4.3's background:draw paints nothing without one
-- every builder registers its teardown in `trash` (ink subscriptions, the
-- mpd watcher, poll timers) so a rebuild leaves nothing running behind it
local function build_taglist(s, mode, horiz, trash, bar)
  -- a rebuild (rotate, resolution) trashes this taglist, but awful keeps its
  -- instance (weak) until collected: a dead one draws and resizes nothing,
  -- and never touches the bar that replaced its own
  local dead = false
  trash[#trash + 1] = function() dead = true end
  -- each line's render and the lines due one, weak by tag: a deleted
  -- (volatile) line's entries go with it (dropped on deactivation below)
  local cells = setmetatable({}, { __mode = "k" })
  local dirty = setmetatable({}, { __mode = "k" })
  -- the vertical bar grows to the widest row, never below
  -- metrics.sidebar_width; set once the rows of a repaint are drawn
  local widths = setmetatable({}, { __mode = "k" })
  -- a finalized tag can still come out of pairs() on a weak-keyed table
  -- until the next collection, and indexing it raises (#246)
  local function alive(t)
    local ok, on = pcall(function() return t.activated end)
    return ok and on
  end
  local resize, settle -- below: the bar's width from `widths`
  local flushing = false
  local function drop(t)
    if not t.activated then
      cells[t], dirty[t], widths[t] = nil, nil, nil
      resize() -- the widest line may be the one that went
    end
  end
  tag.connect_signal("property::activated", drop)
  trash[#trash + 1] = function() tag.disconnect_signal("property::activated", drop) end

  local pending = false
  local function flush()
    pending = false
    if dead then return end
    flushing = true -- protected: an error in a render must not leave it set
    for t in pairs(dirty) do
      dirty[t] = nil
      if alive(t) and cells[t] then gears.protected_call(cells[t]) end
    end
    flushing = false
    settle()
  end
  -- signals come in bursts (a retag, a swap): one repaint per pass, of the
  -- lines they touch; render() itself skips a line that looks the same
  local function mark(t) if not dead then dirty[t] = true end end
  local function schedule()
    if dead or pending or next(dirty) == nil then return end
    pending = true
    gears.timer.delayed_call(flush)
  end
  local function repaint_all()
    for t in pairs(cells) do mark(t) end
    schedule()
  end
  local function repaint_client(c, other)
    for _, x in ipairs({ c, other }) do
      if x and x.valid then
        for _, t in ipairs(x:tags()) do mark(t) end
      end
    end
    schedule()
  end
  local sub = ink.subscribe(repaint_all)
  trash[#trash + 1] = function() ink.unsubscribe(sub) end
  -- a paragraph's ink (t p, t a) is no tag property: the taglist doesn't see it (#361)
  local function paragraphs(on) if on == s then repaint_all() end end
  awesome.connect_signal("vimado::paragraphs", paragraphs)
  trash[#trash + 1] = function() awesome.disconnect_signal("vimado::paragraphs", paragraphs) end
  -- folds (#231): a closed fold's first line draws the fold; the lines it
  -- hides (t.hide) leave the bar, and their widths with them
  local function on_folds(fs)
    if dead or fs ~= s then return end
    for t in pairs(widths) do
      if alive(t) and t.hide then widths[t] = nil end
    end
    resize()
    repaint_all()
  end
  awesome.connect_signal("vimado::folds", on_folds)
  trash[#trash + 1] = function() awesome.disconnect_signal("vimado::folds", on_folds) end
  -- the taglist repaints on tag changes and focus; a cell also changes when
  -- clients swap, hide, stick or change class
  for _, sig in ipairs({ "swapped", "property::minimized", "property::hidden", "property::class",
      "property::sticky", "property::vimado_scratch" }) do
    client.connect_signal(sig, repaint_client)
    trash[#trash + 1] = function() client.disconnect_signal(sig, repaint_client) end
  end

  -- each line's words: its visible clients in mod+j order (cut, minimized
  -- sticky and scratch ones are absent, as vimado/document skips them). One
  -- pass over the clients serves every line until the next delayed calls (awful's
  -- taglist renders all lines at once), or until a client change: a render
  -- between two changes (hover) must not leave the queued update a stale pass
  local words
  local function stale() words = nil end
  for _, sig in ipairs({ "manage", "unmanage", "tagged", "untagged", "swapped", "property::screen",
      "property::minimized", "property::hidden", "property::sticky", "property::class",
      "property::vimado_scratch" }) do
    client.connect_signal(compat.signal(sig), stale)
    trash[#trash + 1] = function() client.disconnect_signal(compat.signal(sig), stale) end
  end
  -- a cell's label (minimap.labels, #275), kept per client: a browser
  -- retitles on every page, which costs one compare and repaints only when
  -- the resolved label changes
  local rules, labels = config.minimap.labels, setmetatable({}, { __mode = "k" })
  local function label_of(c)
    if labels[c] == nil then labels[c] = minimap.label(rules, c.class, c.name) or false end
    return labels[c] or nil
  end
  local function relabel(c)
    local was = labels[c]
    labels[c] = nil
    if #rules > 0 and (label_of(c) or false) ~= was then stale(); repaint_client(c) end
  end
  for _, sig in ipairs({ "property::name", "property::class" }) do
    client.connect_signal(sig, relabel)
    trash[#trash + 1] = function() client.disconnect_signal(sig, relabel) end
  end
  -- the piece's promotions and freeze (agent > urgent > marked, frozen dashed);
  -- property::marked, not marked/unmarked: awful 4.3 emits those before it
  -- stores c.marked (#212)
  local function restate(c) stale(); repaint_client(c) end
  -- and the mark letter on the cell (#325; vimado_mark: the letters, sorted)
  for _, sig in ipairs({ "property::urgent", "property::marked", "property::vimado_agent", "property::vimado_frozen",
      "property::vimado_mark" }) do
    client.connect_signal(sig, restate)
    trash[#trash + 1] = function() client.disconnect_signal(sig, restate) end
  end
  local show_marks = config.minimap.marks
  local function words_of(t)
    if not words then
      words = {}
      gears.timer.delayed_call(function() words = nil end)
      for _, c in ipairs(client.get(s)) do
        if awful.client.focus.filter(c) and not (c.hidden or c.minimized or c.sticky or c.vimado_scratch) then
          for _, ct in ipairs(c:tags()) do
            local l = words[ct] or {}
            l[#l + 1] = { id = compat.client_id(c), class = c.class, c = c, label = label_of(c),
              letter = show_marks and c.vimado_mark and c.vimado_mark:sub(1, 1) or nil, agent = c.vimado_agent,
              urgent = c.urgent, marked = c.marked, frozen = c.vimado_frozen }
            words[ct] = l
          end
        end
      end
    end
    return words[t] or {}
  end

  -- line t heading a closed fold (#231): the fold's run, else nil
  local function closed_fold(t)
    if not t.vimado_fold_closed then return nil end
    local rows = {}
    for i, x in ipairs(s.tags) do rows[i] = { fold = x.vimado_fold, closed = x.vimado_fold_closed } end
    local r = linefold.find(rows, t.index)
    return (r and r.closed and r.first == t.index) and r or nil
  end

  -- the row's px terms (.wm-aux-line: padding 5px 5px 5px 6px, gap 2px;
  -- .wm-aux-cell 17px, #274); the vertical bar's width is summed from the
  -- same ones (vimado/minimap.width)
  local cell_px, gap_px = palette.px(17), palette.px(2)
  local pad_l, pad_r = horiz and palette.px(9) or palette.px(6), horiz and palette.px(9) or palette.px(3)
  local pad_v = horiz and 0 or palette.px(mode.compact and 4 or 5)
  local edge = horiz and 0 or edge_px() -- the bar's ink edge (build: margin right)
  -- the cells wrap to minimap.rows rows of COLS (#325); the portrait bar is
  -- one cell tall, so it keeps one row
  local rows = horiz and 1 or config.minimap.rows
  local cap = minimap.COLS * rows
  local row_rule = ui.rule(palette.role.aux_rule, horiz) -- a line's rule inside its paragraph

  -- text widths, measured in the font they are drawn with (colour aside)
  local measure, measured = wibox.widget.textbox(), {}
  local function text_w(text, font)
    local k = font .. "\0" .. text
    if not measured[k] then
      measure.font = font
      measure.markup = esc(text)
      measured[k] = (compat.preferred_size(measure, s))
    end
    return measured[k]
  end

  local function fit_width()
    if dead or horiz then return end
    local w = palette.metrics.sidebar_width
    for t, n in pairs(widths) do if alive(t) and t.screen == s then w = math.max(w, n) end end
    -- 4.3's attached placement puts a plain width change back: detach,
    -- resize, then re-attach, which also moves the struts
    if bar.width ~= w then
      if bar.detach_callback then bar.detach_callback(); bar.detach_callback = nil end
      bar.width = w
      compat.reattach(bar)
    end
  end
  local resizing = false
  function resize()
    if dead or horiz or resizing then return end
    resizing = true
    -- a flush runs it at its end, ahead of the redraw its renders queued:
    -- the bar is laid out and drawn once, at its new width (#545)
    if flushing then return end
    gears.timer.delayed_call(function() resizing = false; fit_width() end)
  end
  function settle()
    if resizing then resizing = false; fit_width() end
  end
  -- a line moved to another screen (the `t` leader) leaves this bar's widths
  tag.connect_signal("property::screen", resize)
  trash[#trash + 1] = function() tag.disconnect_signal("property::screen", resize) end

  -- --wm-on-fg: manga's ink, nahui's accent-fg
  local function on_fg() return palette.skin == "nahui" and palette.role.accent_fg or palette.ink end
  local function label(font, valign)
    return draw.label{ font = font or palette.fonts.gutter_xs, valign = valign }
  end
  local function label_at(lb, cr, context, str, x, y, w, h, col, alpha)
    cr:save()
    local r, g, b = gears.color.parse_color(col)
    cr:set_source_rgba(r, g, b, alpha or 1)
    lb:draw(cr, context, str, x, y, w, h)
    cr:restore()
  end
  -- the line number (.num) as one canvas: a recolour or a new number only
  -- repaints it, and the line stays few widgets deep (below). It heads the
  -- first row of a wrapped line (.is-wrap); the portrait bar centres it
  local function num_widget()
    local lb = draw.label{ font = palette.fonts.gutter, markup = true }
    local markup, fg, num_w = "", palette.role.aux_fg, 0
    local self = draw.canvas{ name = "vimado.sidebar.num", screen = s,
      size = function(width, height)
        return math.min(num_w, width), math.min(horiz and palette.metrics.aux_height - 2 or cell_px, height)
      end,
      paint = function(_, cr, w, h, context)
        label_at(lb, cr, context, markup, 0, horiz and math.max(0, (h - cell_px) / 2) or 0, w, cell_px, fg)
      end }
    -- str: the number as vimado_widget_tree reads it; m: as Pango markup
    function self:show(str, m, w, f)
      local grown = w ~= num_w
      markup, num_w, fg = m, w, f
      rawset(self, "vimado_text", str)
      if grown then self:relayout() else self:redraw() end
    end
    return self
  end
  -- a line's cells as one self-drawn widget (#262): awesome 4.3's widget
  -- caches are weak, so every GC cycle dropped the fit of the ~5 widgets a
  -- cell took and the next change re-fitted them all. This one fits from the
  -- row's numbers, and a change that keeps its width only repaints it.
  -- A vimado/draw canvas (#393): Clay keeps it on somewm as an image. .wm-aux-cell (#274): a shogi piece, an upright 17px
  -- pentagon with a 4px roof; plain at .75, the master a dot at the apex,
  -- a promotion (agent > urgent > marked) inks glyphs, outline and a solid
  -- roof, frozen dashes the outline, the cursor fills it with the accent.
  -- .is-more: a dashed box, 8px text, as wide as its text (min 17px).
  -- .is-big (#325): a one-column text at 13px, not 10px; .mark: the letter
  -- in 7px bold on the cell's top-right corner, ringed in task-mark
  local big_font = density.scale_font(palette.fonts.gutter_xs, 1.3)
  local mark_font = density.scale_font(palette.fonts.gutter_2xs, 7 / 8)
  local nahui = palette.skin == "nahui"
  -- outline weights and dashes stay fractional (dpx rounds 1.5 to 2):
  -- manga 1.5px square, nahui 1px with rounded base corners
  local dpi = palette.metrics.dpi_scale
  local line_w = (nahui and 1 or 1.5) * dpi
  local dash = nahui and { 2 * dpi, 1.5 * dpi } or { 2.5 * dpi, 1.5 * dpi }
  local promoted_ink = { agent = "agent", urgent = "client_border_urgent", marked = "client_border_marked" }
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
  local function cells_widget()
    local text, small, big = label(), label(palette.fonts.gutter_2xs), label(big_font)
    -- a label over its mark: set on baselines, top-aligned (the lines are
    -- shorter than the fonts' line heights, so centred boxes would overlap)
    local text_top, small_top, big_top = label(nil, "top"), label(palette.fonts.gutter_2xs, "top"), label(big_font, "top")
    local letter = label(mark_font)
    local row, rects, fg, accent = { cells = {} }, { width = 0, height = 0 }, nil, nil
    -- the side bar's rows are as wide as the bar, so the widget keeps room
    -- for COLS cells: a cell more or less (a move) repaints, not re-lays out
    -- the bar, unless it adds or drops a row. The portrait row is as wide as its
    -- cells, and so is every row on somewm: Clay solves the whole tree on a
    -- change anyway, and an image can't shrink to the bar as a fit does
    local reserve = (horiz or compat.somewm) and 0 or minimap.COLS * cell_px + (minimap.COLS - 1) * gap_px
    local function extent() return math.max(rects.width, reserve), math.max(rects.height, cell_px) end
    -- str with its baseline at y
    local function label_on(lb, cr, context, str, x, y, w, col, alpha)
      label_at(lb, cr, context, str, x, y - lb:baseline(context, str), w, y, col, alpha)
    end
    local function fill(cr, col)
      cr:set_source(gears.color(col))
      cr:fill()
    end
    -- one piece in box r (its side r.w, k its 17th)
    local function draw_piece(context, cr, c, r)
      local k, y = r.w / 17, r.y
      local role = palette.role
      local state = c.state and role[promoted_ink[c.state]]
      local ink_c = c.cursor and on_fg() or state or (c.frozen and role.client_border_frozen) or fg
      local roof = c.cursor and (state or accent) or state
      cr:save()
      piece(cr, r.x, y, k)
      cr:clip()
      if c.cursor then cr:rectangle(r.x, y, r.w, r.w); fill(cr, accent) end
      if roof then cr:rectangle(r.x, y, r.w, 4 * k); fill(cr, roof) end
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
        label_at(c.big and big or text, cr, context, c.text, r.x, y + 4 * k, r.w, 13 * k, ink_c)
      end
      -- the outline inside the shape: the clip keeps the inner half of a
      -- doubled stroke, so it sits flush at any scale
      piece(cr, r.x, y, k)
      cr:set_source(gears.color(c.cursor and (nahui and accent or role.aux_fg) or ink_c))
      cr:set_line_width(2 * line_w)
      cr:set_line_join("MITER")
      if c.frozen then cr:set_dash(dash, 0) end
      cr:stroke()
      cr:restore()
    end
    -- .mark: the letter's box, its top-right corner 3px right of and 2px
    -- over the cell's, kept inside the widget (4.3 clips a widget to its box)
    local function draw_letter(context, cr, r, str, w)
      local bw, bh = math.max(palette.px(8), text_w(str, mark_font) + 2 * palette.dpx(1)), palette.px(9)
      local x = math.min(r.x + r.w + palette.px(3), w) - bw
      local y = math.max(r.y - palette.px(2), 0)
      local lw = palette.dpx(1)
      cr:rectangle(x, y, bw, bh); fill(cr, palette.role.aux_bg)
      cr:rectangle(x + lw / 2, y + lw / 2, bw - lw, bh - lw)
      cr:set_source(gears.color(palette.role.task_mark))
      cr:set_line_width(lw)
      cr:stroke()
      label_at(letter, cr, context, str, x, y, bw, bh, palette.role.aux_fg)
    end
    local function paint(_, cr, w, _, context)
      for i, r in ipairs(rects) do
        local c = row.cells[i]
        cr:push_group()
        local strong
        if c then
          strong = c.cursor or c.master or c.state or c.frozen
          draw_piece(context, cr, c, r)
        else -- +n: a dashed box, filled when the cursor is among the hidden
          strong = row.more_cursor
          local lw, h = palette.dpx(1), r.h
          if strong then cr:rectangle(r.x, r.y, r.w, h); fill(cr, accent) end
          label_at(small, cr, context, "+" .. row.more, r.x, r.y, r.w, h, strong and on_fg() or fg)
          cr:set_source(gears.color(strong and accent or fg))
          cr:set_line_width(lw)
          cr:set_dash({ 2 * lw, lw }, 0)
          cr:rectangle(r.x + lw / 2, r.y + lw / 2, r.w - lw, h - lw)
          cr:stroke()
          cr:set_dash({}, 0)
        end
        cr:pop_group_to_source()
        cr:paint_with_alpha(strong and 1 or 0.75)
      end
      -- letters last: a corner overhangs the next cell
      for i, c in ipairs(row.cells) do
        if c.letter then draw_letter(context, cr, rects[i], c.letter, w) end
      end
    end
    local self = draw.canvas{ name = "vimado.sidebar.cells", screen = s, paint = paint,
      size = function(width, height)
        local w, h = extent()
        return math.min(w, width), math.min(h, height)
      end }
    self.targets = {} -- the client each cell's click focuses
    -- the row to draw (vimado/minimap.row) in the line's fg and the accent
    function self:show(r, f, a)
      local more = 0
      if r.more then
        more = math.max(cell_px, text_w("+" .. r.more, palette.fonts.gutter_2xs) + 2 * palette.px(1)
          + 2 * palette.dpx(1))
      end
      local old_w, old_h = extent()
      row, fg, accent = r, f, a
      rects = minimap.rects(r, { cell = cell_px, gap = gap_px, more = more, cols = minimap.COLS })
      -- vimado_widget_tree reads labels and initials, never a title (#275)
      rawset(self, "vimado_text", minimap.text(r))
      local new_w, new_h = extent()
      if new_w ~= old_w or new_h ~= old_h then self:relayout() else self:redraw() end
      return rects.width
    end
    -- middle-click (or a long press): a cell's action list, the +n cell's folded clients (#323)
    self:connect_signal("button::press", function(_, x, y, button)
      if button ~= 1 and button ~= 2 then return end
      local i = minimap.hit(rects, x, y)
      if not i then return end
      local function actions()
        if i <= #row.cells then require("vimado.clientmenu").open(self.targets[i])
        else require("vimado.clientmenu").open_folded({ luacompat.unpack(self.targets, i) }) end
      end
      if button == 1 then
        local function click() if i <= #row.cells then focus_cell(self.targets[i]) end end
        -- long press on: focus on release, the action list on a hold (#575)
        if hold.on() then hold.press(click, actions) else click() end
      else
        actions()
      end
    end)
    return self
  end

  -- 4.3's list_update resets the layout and re-adds every line on each
  -- update: a relayout of the whole bar, which re-fits every textbox in it
  -- once a GC cycle dropped the caches. Keep the lines when the same ones
  -- come back in the same order (#262)
  local function lines_layout()
    local l = horiz and wibox.layout.fixed.horizontal() or wibox.layout.fixed.vertical()
    local reset, add = l.reset, l.add
    local old, n, diverged
    function l:reset()
      old, n, diverged = self._private.widgets, 0, false
      gears.timer.delayed_call(function() -- trailing lines gone (a deleted last line)
        if not diverged and n < #old then
          diverged = true
          local keep = {}
          for i = 1, n do keep[i] = old[i] end
          reset(self)
          if n > 0 then add(self, luacompat.unpack(keep)) end
        end
      end)
    end
    function l:add(w)
      n = n + 1
      if not diverged and old[n] == w then return end
      if not diverged then
        diverged = true
        local keep = {}
        for i = 1, n - 1 do keep[i] = old[i] end
        reset(self)
        if #keep > 0 then add(self, luacompat.unpack(keep)) end
      end
      add(self, w)
    end
    return l
  end

  -- the state bar (a margin's colour paints it: no widget of its own): 3px
  -- left of the row's padding. The portrait bar has it along the bottom, over
  -- the row, so there it is a box in a stack (align, not place: a filling
  -- place claims the whole bar height in fit())
  local bar_px = palette.dpx(skin.traits[palette.skin].gutter_mark)
  local function with_bar(row)
    if not horiz then return { row, id = "bar", left = bar_px, widget = wibox.container.margin } end
    return { row,
      { nil, nil,
        { wibox.widget.textbox(), id = "bar", forced_height = bar_px, widget = wibox.container.background },
        layout = wibox.layout.align.vertical },
      layout = wibox.layout.stack }
  end

  return awful.widget.taglist{
    screen = s,
    filter = awful.widget.taglist.filter.all,
    buttons = gears.table.join(
      hold.button(function(t) t:view_only() end, awful.tag.viewtoggle),
      awful.button({ "Shift" }, 1, awful.tag.viewtoggle),
      awful.button({ "Control" }, 1, awful.tag.viewtoggle),
      awful.button({}, 3, awful.tag.viewtoggle)),
    layout = lines_layout,
    -- few widgets per line: a line that wraps moves every line below it, and
    -- 4.3 lays out and draws each widget of a moved line again (#545)
    widget_template = {
      {
        with_bar{
          { -- the line number, then its cells (.wm-aux-line > .num, .wm-aux-cell)
            { id = "num", widget = num_widget },
            { id = "cells", widget = cells_widget },
            spacing = gap_px,
            layout = wibox.layout.fixed.horizontal,
          },
          id = "pad",
          top = pad_v, bottom = pad_v, left = horiz and pad_l or pad_l - bar_px, right = pad_r,
          widget = wibox.container.margin,
        },
        id = "bg", widget = wibox.container.background, -- hover / active fills
      },
      id = "cell",
      bottom = horiz and 0 or 1, right = horiz and 1 or 0,
      color = row_rule, widget = wibox.container.margin,
      create_callback = function(self, t)
        local function one(id) return self:get_children_by_id(id)[1] end
        local bg = one("bg")
        -- under the line, in the tree only while it shows
        local under
        if palette.skin == "nahui" then
          -- paragraphs (#361): nahui's 4px blank-line band (surface-1, a hairline
          -- each side: its own, then the line's rule) under a paragraph's last line
          under = wibox.widget{
            { wibox.widget.textbox(), bg = palette.role.surface_1, widget = wibox.container.background },
            top = horiz and 0 or 1, left = horiz and 1 or 0, color = palette.role.aux_rule,
            forced_height = not horiz and palette.px(4) + 1 or nil, forced_width = horiz and palette.px(4) + 1 or nil,
            widget = wibox.container.margin }
        else
          -- a closed fold (#371): manga's folded page edge, a hairline and a 2px
          -- gap over the row's own rule (which turns solid ink, the second line)
          under = wibox.widget{
            { wibox.widget.textbox(), forced_height = not horiz and palette.px(2) or nil,
              forced_width = horiz and palette.px(2) or nil, widget = wibox.container.background },
            top = horiz and 0 or 1, left = horiz and 1 or 0, color = palette.role.aux_fg,
            widget = wibox.container.margin }
        end
        local bg_under = wibox.widget{ bg, under,
          layout = horiz and wibox.layout.fixed.horizontal or wibox.layout.fixed.vertical }
        local function show_under(on)
          local w = on and bg_under or bg
          if self.widget ~= w then self.widget = w end
        end
        local hover = false
        local num, box, stripe_w = one("num"), one("cells"), one("bar")
        -- the last render's look: a render that would draw the same touches
        -- no widget, so nothing is redrawn (#253)
        local last_key

        self.render = function()
          if dead or not t.activated then return end
          local accent = ink.current()
          local active = t == aux.primary_tag(s)
          local sel = t.selected and not active
          local urgent = not active and states.tag_urgent(t)
          local list, fold = words_of(t), closed_fold(t)
          -- a closed fold shows every window in it, numbered by its range (3›6)
          if fold then
            local all = {}
            for i = fold.first, fold.last do
              for _, w in ipairs(words_of(s.tags[i])) do all[#all + 1] = w end
            end
            list = all
          end
          -- its paragraph (#361): manga's ink rail where no state edge is, the
          -- break under a paragraph's last line (manga a solid rule, nahui a band);
          -- a closed fold's row takes its first line's ink, its last line's break
          local marks = minimap.paragraph_marks(liner.inks(s))
          local frow = fold and minimap.fold_row(palette.skin, fold.first, fold.last, marks)
          local para = frow and frow.para or marks[t.index] or {}
          local label = frow and frow.label or tostring(t.index)
          local chevron = frow and frow.chevron
          local fg, fill, stripe
          if active then
            fg, fill, stripe = palette.role.aux_tag_fg_focus, palette.role.aux_tag_bg_focus, accent.color
          elseif urgent then -- .wm-tag.is-urgent: tag-fg-urgent on danger-soft
            fg, fill = palette.ansi.red, palette.ansi_soft.red
          elseif sel then
            fg, fill, stripe = palette.role.aux_fg, palette.role.aux_tag_bg_selected, palette.role.aux_fg
          else
            fg, fill = (#list > 0) and palette.role.aux_fg or (nahui and palette.role.aux_label or palette.ink_4), hover and accent.soft or nil
          end
          -- nahui's fold sits on a surface-1 band; a state fill wins (#371)
          if fold and not fill and nahui then fill = palette.role.surface_1 end
          if not stripe and para.ink and not nahui then stripe = palette.ansi[para.ink] end
          -- .num min-width 1.4ch: every number as wide as the widest (10..20
          -- take two digits), so the cells line up in a column
          local num_w = math.max(palette.px(10), text_w(tostring(#s.tags), palette.fonts.gutter),
            fold and text_w((chevron or "") .. label, palette.fonts.gutter) or 0)
          local focus = client.focus
          local row = minimap.row(list, focus and compat.client_id(focus), cap)
          local key = minimap.line_key(row, { label = label, num_w = num_w, fg = fg, fill = fill, stripe = stripe,
            accent = accent.color, last = para.last, fold = fold })
          -- targets before the key check: the key knows a client by its XID,
          -- which a new client can reuse at the same spot with the same look
          -- every client, past the shown cells too: the +n cell's middle-click lists those
          for i = 1, #list do box.targets[i] = list[i].c end
          for i = #list + 1, #box.targets do box.targets[i] = nil end
          if key == last_key then return end
          last_key = key

          num:show((chevron or "") .. label, (chevron and span(palette.role.aux_label, chevron) or "") .. esc(label), num_w, fg)
          local cells_w = box:show(row, fg, accent.color)
          local w = minimap.width{ pad_l = pad_l, num = num_w, gap = gap_px, cells = { cells_w },
            cell_gap = gap_px, pad_r = pad_r, edge = edge }
          if widths[t] ~= w then
            widths[t] = w
            resize()
          end
          bg.bg = fill
          stripe_w[horiz and "bg" or "color"] = stripe
          show_under(nahui and para.last or not nahui and fold)
          if not nahui then
            local rule = para.last and palette.dpx(1.5) or 1
            if horiz then self.right = rule else self.bottom = rule end
            self.color = (para.last or fold) and palette.role.aux_fg or row_rule
          end
        end
        self:connect_signal("mouse::enter", function() hover = true; self.render() end)
        self:connect_signal("mouse::leave", function() hover = false; self.render() end)
        cells[t] = self.render
        self.render()
      end,
      -- through the same pass as the client signals: on a tag switch awful
      -- updates before the new line's focus lands, and again after it (#527)
      update_callback = function(_, t) mark(t); schedule() end,
    },
  }
end

-- pause: functions(hidden) the bar calls when it hides or shows (#255).
-- Folded (#326): the cells two to a row (one run when horizontal), then the
-- toggle (▾ / ›); vimado::fold re-lays them out and re-paces their polls.
local function build_sys(s, horiz, trash, pause)
  local box = wibox.widget{
    layout = horiz and wibox.layout.fixed.horizontal or wibox.layout.fixed.vertical }
  local ids, cells, folds = {}, {}, {}
  local function add(id, w, f)
    ids[#ids + 1], cells[id], folds[id] = id, w, f
  end
  for _, make in ipairs{ { "cpu", sysmon.cpu }, { "mem", sysmon.mem }, { "gpu", sysmon.gpu },
                         { "net", sysmon.net }, { "vol", volume.cell } } do
    local w, c, h = make[2](horiz)
    h:set("screen", s)  -- the object: RandR can renumber screens
    add(make[1], w, c.fold)
    trash[#trash + 1] = function() c.stop(); h:remove() end
    pause[#pause + 1] = function(hidden) if hidden then c.pause() else c.resume() end end
  end
  if require("vimado.widgets.battery").start() then
    local w, unwatch, cell = sysmon.battery(horiz)
    add("bat", w, cell.fold)
    trash[#trash + 1] = unwatch
  end

  local foldable = folder.foldable(ids)
  local toggle = wibox.widget{ font = palette.fonts.mono_2xs, [compat.ALIGN] = "center", valign = "center",
    widget = wibox.widget.textbox }
  toggle:buttons(gears.table.join(awful.button({}, 1, folder.toggle)))
  local toggle_box = wibox.widget{ toggle,
    top = horiz and 0 or 2, bottom = horiz and 0 or 2, left = horiz and 6 or 0, right = horiz and 6 or 0,
    widget = wibox.container.margin }

  local function layout()
    box:reset()
    for _, id in ipairs(ids) do folds[id](folder.is_folded(id)) end
    local rows = horiz and fold.rows(ids, function() return false end) or fold.rows(ids, folder.is_folded)
    for _, row in ipairs(rows) do
      if horiz or not folder.is_folded(row[1]) then
        cells[row[1]].bottom = horiz and 0 or 1
        box:add(cells[row[1]])
      else
        -- folded: the pair centred on one ruled row (each cell as wide as its text)
        local pair = { spacing = palette.dpx(4), layout = wibox.layout.fixed.horizontal }
        for i, id in ipairs(row) do cells[id].bottom = 0; pair[i] = cells[id] end
        box:add(wibox.widget{ { pair, halign = "center", widget = wibox.container.place },
          bottom = 1, color = ui.rule(palette.role.aux_rule), widget = wibox.container.margin })
      end
    end
    -- .side-widget:last-child: no rule, unless the toggle follows
    if not foldable then
      local last = cells[ids[#ids]]
      last.bottom, last.right = 0, 0
    end
    if foldable then
      local open = folder.is_open()
      toggle.markup = span(palette.role.aux_label, horiz and (open and "‹" or "›") or (open and "▴" or "▾"))
      box:add(toggle_box)
    end
  end
  layout()
  awesome.connect_signal("vimado::fold", layout)
  trash[#trash + 1] = function() awesome.disconnect_signal("vimado::fold", layout) end
  return section(box, horiz)
end

local function build_player(mode, horiz, trash, pause)
  local nahui = palette.skin == "nahui"
  local size = palette.px(horiz and 20 or 22)
  local playtxt = wibox.widget{ [compat.ALIGN] = "center", valign = "center", font = palette.fonts.mono_sm,
    widget = wibox.widget.textbox }
  local playbg = wibox.widget{
    { playtxt, forced_width = size - 4, forced_height = size - 4, widget = wibox.container.background },
    widget = wibox.container.background }
  local play = wibox.widget{ playbg, margins = palette.dpx(2), color = palette.role.aux_border,
    forced_width = size, forced_height = size, widget = wibox.container.margin }
  play:buttons(gears.table.join(awful.button({}, 1, mpd.toggle)))

  -- one line tall, or long titles wrap to a second line/column instead of
  -- ellipsizing (.side-track: white-space: nowrap; text-overflow: ellipsis).
  -- the place keeps that height: rotate/align lay children out full-size
  -- the bold artist is a second run (#397); somewm cuts it to the room the
  -- 4.3 layouts give it: the row less play and percent, or the 280px column
  local pct = wibox.widget{ [compat.ALIGN] = "center", font = palette.fonts.mono_2xs, widget = wibox.widget.textbox }
  local track_text = draw.runs{ font = palette.fonts.mono_sm, ellipsize = "end",
    forced_height = beautiful.get_font_height(palette.fonts.mono_sm),
    span = horiz and function()
      return palette.px(320) - 4 * palette.dpx(8) - size - compat.preferred_size(pct)
    end or palette.px(280) }
  -- the track: vimado_widget_tree withholds it without the MCP private tier
  rawset(track_text, "vimado_private", true)
  local track = wibox.widget{ track_text, valign = "center", halign = "left",
    widget = wibox.container.place }

  -- stacked (#326, .wm-aux-player.is-stacked): the bar runs along the
  -- track, so it takes no length of its own; its length is the track's
  local prog = wibox.widget{
    max_value = 100, value = 0,
    border_width = palette.dpx(1), border_color = palette.role.aux_border,
    background_color = palette.paper_2,
    forced_height = palette.dpx(4),
    widget = wibox.widget.progressbar }

  local playing = false
  local function paint()
    local a = ink.current().color
    playbg.bg = a
    prog.color = a
    playtxt.markup = span(palette.paper, playing and "∥" or "▶")
  end
  ink.subscribe(paint)
  trash[#trash + 1] = function() ink.unsubscribe(paint) end

  local last
  local function on_track(m)
    -- every poll calls back: an unchanged track must not redraw the bar
    local key = ("%s\0%s\0%s"):format(m.track, m.playing, m.pct)
    if key == last then return end
    last = key
    playing = m.playing
    local art, title = m.track:match("^(.-) %- (.+)$")
    -- first: the track's room on somewm is the row less its width
    pct.markup = span(palette.role.aux_label, m.pct)
    track_text.markup = art
      and ("<b>"..span(palette.role.aux_fg, esc(art)).."</b>"..span(nahui and palette.role.aux_label or palette.ink_4, " — ")
        ..span(nahui and palette.role.aux_label or palette.ink_2, esc(title)))
      or span(nahui and palette.role.aux_label or palette.ink_2, esc(m.track))
    prog.value = m.pct
    paint()
  end
  mpd.watch(on_track)
  trash[#trash + 1] = function() mpd.unwatch(on_track) end
  -- hidden: stop polling the player (the last watcher stops mpd's timer)
  pause[#pause + 1] = function(hidden)
    mpd.unwatch(on_track)
    if not hidden then mpd.watch(on_track) end
  end
  paint()

  if horiz then
    -- text over bar
    local stack = wibox.widget{ track, prog, spacing = palette.dpx(3), layout = wibox.layout.fixed.vertical }
    return section(wibox.widget{
      { { play, right = palette.dpx(8), widget = wibox.container.margin },
        { stack, valign = "center", widget = wibox.container.place },
        { pct, left = palette.dpx(8), widget = wibox.container.margin },
        layout = wibox.layout.align.horizontal },
      left = palette.dpx(8), right = palette.dpx(8), forced_width = palette.px(320), widget = wibox.container.margin,
    }, horiz)
  end

  -- text beside bar, both rotated: the bar is as long as the track
  local rtrack = wibox.widget{ { track, direction = "east", widget = wibox.container.rotate },
    strategy = "max", height = palette.px(280), widget = wibox.container.constraint }
  local rprog = wibox.widget{ prog, direction = "east", widget = wibox.container.rotate }
  local thick, gap = palette.dpx(4), palette.dpx(3)
  -- as tall as the track, not the bar (which takes any height offered)
  local stack = draw.row{ spacing = gap,
    fit = function(self, ctx, width, height)
      local tw, th = wibox.widget.base.fit_widget(self, ctx, rtrack, math.max(width - thick - gap, 0), height)
      return tw + gap + thick, th
    end,
    layout = function(self, ctx, width, height)
      local tw = wibox.widget.base.fit_widget(self, ctx, rtrack, math.max(width - thick - gap, 0), height)
      return { wibox.widget.base.place_widget_at(rtrack, 0, 0, tw, height),
               wibox.widget.base.place_widget_at(rprog, tw + gap, 0, thick, height) }
    end }
  stack:add(rtrack, rprog)
  local items = {
    { play, halign = "center", widget = wibox.container.place },
    { stack, halign = "center", widget = wibox.container.place },
    pct,
  }
  items.spacing = mode.compact and 6 or 8
  items.layout = wibox.layout.fixed.vertical
  local pad = mode.compact and 6 or 8
  return section(wibox.widget{ items, top = pad, bottom = pad, widget = wibox.container.margin }, horiz)
end

local function build(s, mode, visible)
  local horiz = mode.orient == "horizontal"
  local trash, pause = {}, {}

  local bar = awful.wibar{
    position = horiz and "bottom" or "left", screen = s,
    width  = (not horiz) and palette.metrics.sidebar_width or nil,
    height = horiz and palette.metrics.aux_height or nil,
    bg = palette.role.aux_bg, fg = palette.role.aux_fg, visible = visible }
  bar:connect_signal("mouse::enter", require("vimado.barfocus").queue) -- the pointer may have changed screens (#519)

  -- somewm's frame grows a screen's workarea past the screen when the tiled
  -- clients' minimum heights overflow it (25 in a tile column), and a
  -- stretched side bar grows along (#435): hold it to the top of its slot,
  -- as tall as the room from there to the screen's bottom
  if compat.somewm and not horiz then
    local function fit_screen()
      if not s.valid then return end
      local g = s.geometry
      local h = g.y + g.height - bar.y
      if h > 0 and bar.height ~= h then bar.height = h end
    end
    bar.stretch = false
    bar.align = "top"
    bar.height = s.workarea.height
    bar:connect_signal("property::y", fit_screen)
    s:connect_signal("property::geometry", fit_screen)
    trash[#trash + 1] = function()
      bar:disconnect_signal("property::y", fit_screen)
      s:disconnect_signal("property::geometry", fit_screen)
    end
  end

  -- vivid themes: the screen-side edge takes the accent (vital's sidebar)
  local stops = wibar_gradient.stops(palette.role, "aux_bg")
  if stops then
    local len = horiz and palette.metrics.aux_height or palette.metrics.sidebar_width
    -- the edge sits against the screen edge: left for the side bar, bottom for the portrait one
    draw.bg(bar, { type = "linear", from = horiz and { 0, len } or { 0, 0 },
      to = horiz and { 0, 0 } or { len, 0 }, stops = stops }, palette.role.aux_bg)
  end

  local tail = { layout = horiz and wibox.layout.fixed.horizontal or wibox.layout.fixed.vertical }
  if mode.sys then tail[#tail + 1] = build_sys(s, horiz, trash, pause) end
  tail[#tail + 1] = build_player(mode, horiz, trash, pause)

  bar:setup{
    { build_taglist(s, mode, horiz, trash, bar), nil, tail,
      layout = horiz and wibox.layout.align.horizontal or wibox.layout.align.vertical },
    -- 1.5px ink edge against the desktop (border-right / border-top)
    right = horiz and 0 or edge_px(), top = horiz and edge_px() or 0,
    color = palette.role.aux_border, widget = wibox.container.margin,
  }
  compat.ignore_wallpaper(bar) -- else every tag switch repaints it whole (#527)
  -- a hidden bar polls nothing (Zb, gutter = false); showing it reads now
  local hidden = false
  local function apply()
    if hidden == not bar.visible then return end
    hidden = not bar.visible
    for _, f in ipairs(pause) do f(hidden) end
  end
  bar:connect_signal("property::visible", apply)
  apply()
  -- a rebuild or a removed screen: no late signal may restart the old cells
  trash[#trash + 1] = function() bar:disconnect_signal("property::visible", apply) end
  return bar, trash
end

local function dispose(s)
  for _, f in ipairs(s.manga_aux_trash) do f() end
  s.manga_aux_trash = {}
end

function S.setup(s)
  local g = s.geometry
  s.manga_aux_mode = aux.mode(g.width, g.height)
  s.mygutter, s.manga_aux_trash = build(s, s.manga_aux_mode, config.gutter)

  -- some RandR changes replace the screen object outright (a fresh setup()
  -- runs for the new one), so the old bar's timers/watchers must die here
  s:connect_signal("removed", function() dispose(s) end)

  -- the mockup's container queries are live: rebuild when a resolution change
  -- or rotation (docking, xrandr) crosses a breakpoint, keeping Zb state
  s:connect_signal("property::geometry", function()
    local ng = s.geometry
    local mode = aux.mode(ng.width, ng.height)
    if aux.same_mode(mode, s.manga_aux_mode) then return end
    local visible = s.mygutter.visible
    dispose(s)
    s.mygutter:remove()
    s.manga_aux_mode = mode
    s.mygutter, s.manga_aux_trash = build(s, mode, visible)
  end)
  return s.mygutter
end

return S
