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
local gutter = require("vimado.gutter")
local gutteritems = require("vimado.gutteritems")
local states = require("vimado.states")
local minimap = require("vimado.minimap")
local termname = require("vimado.termname")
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
local insetmat = require("vimado.insetmat")
local draw = require("vimado.draw")
local piece = require("vimado.piece")
local scroll = require("vimado.layouts.scroll")
local hold = require("vimado.hold")
local longpress = require("vimado.longpress")
local layer = require("vimado.layer")

local S = {}

local function esc(s) return gears.string.xml_escape(s) end
local function span(col, s)
  return "<span foreground='"..col.."'>"..s.."</span>"
end

-- click a cell: view its line (the row's own button does) and focus it
-- (a ghost's client is restored first, #738)
local function focus_cell(c)
  if not (c and c.valid) then return end
  if c.minimized then c.minimized = false end
  c:emit_signal("request::activate", "vimado.minimap", { raise = true })
end

-- a user function vimado calls (#652, ADR 0029): logged, toasted once per site,
-- nil on a raise (a label then falls back to vimado's, a section stays empty)
local function guarded(fn, knob)
  return require("vimado.guard").wrap(fn, knob, { title = "vimado · gutter" })
end

-- minimap.labels with its function entries guarded, rules as they are
local function guarded_list(list, knob)
  local out = {}
  for i, r in ipairs(list) do
    out[i] = type(r) == "function" and guarded(r, ("%s[%d]"):format(knob, i)) or r
  end
  return out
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
  -- a scroll line's view moved (#610): its viewport mark follows
  local function on_strip(on, t) if on == s then mark(t); schedule() end end
  awesome.connect_signal("vimado::strip", on_strip)
  trash[#trash + 1] = function() awesome.disconnect_signal("vimado::strip", on_strip) end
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

  -- each line's words: its visible clients in mod+j order (cut, sticky and
  -- scratch ones are absent, as vimado/document skips them; a minimized one is
  -- a ghost at its place, #738: a cell, never a word of the document). One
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
  local rules, labels = guarded_list(config.minimap.labels, "minimap.labels"), setmetatable({}, { __mode = "k" })
  local function label_of(c)
    if labels[c] == nil then
      -- the user's rules first, then what runs in a terminal (#710)
      local tn = termname.client(c, config)
      labels[c] = minimap.label(rules, c.class, c.name, { client = c }) or (tn and tn.label) or false
    end
    return labels[c] or nil
  end
  local function relabel(c)
    local was = labels[c]
    labels[c] = nil
    if (#rules > 0 or config.terminal_names) and (label_of(c) or false) ~= was then stale(); repaint_client(c) end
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
      "property::vimado_mark", "property::vimado_docked" }) do
    client.connect_signal(sig, restate)
    trash[#trash + 1] = function() client.disconnect_signal(sig, restate) end
  end
  -- raised cells (#735): a floating client's cell is lifted as the client is
  -- on screen (vimado/layer.lifted: docks, scratchpads, maximized and
  -- fullscreen ones are not, nor any with layers = false); read in the word pass
  if insetmat.layers() then
    for _, sig in ipairs({ "property::floating", "property::fullscreen", "property::maximized",
        "property::maximized_horizontal", "property::maximized_vertical" }) do
      client.connect_signal(sig, restate)
      trash[#trash + 1] = function() client.disconnect_signal(sig, restate) end
    end
  end
  local show_marks = config.minimap.marks
  if type(show_marks) == "function" then show_marks = guarded(show_marks, "minimap.marks") end
  local function letter_of(c)
    local own = c.vimado_mark and c.vimado_mark:sub(1, 1) or nil
    return minimap.letter(show_marks, { client = c, mark = own }, own)
  end
  local function words_of(t)
    if not words then
      words = {}
      gears.timer.delayed_call(function() words = nil end)
      for _, c in ipairs(client.get(s)) do
        if awful.client.focus.filter(c) and not (c.hidden or c.sticky or c.vimado_scratch) then
          for _, ct in ipairs(c:tags()) do
            local l = words[ct] or {}
            l[#l + 1] = { id = compat.client_id(c), class = c.class, c = c, label = label_of(c), ghost = c.minimized or nil,
              letter = letter_of(c), agent = c.vimado_agent,
              urgent = c.urgent, marked = c.marked, frozen = c.vimado_frozen, docked = c.vimado_docked,
              inset = insetmat.is(c) or nil, raised = insetmat.lifted(c) or nil }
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
  -- the cells wrap to minimap.rows rows of minimap.cols (#325, #704); the portrait bar is
  -- one cell tall, so it keeps one row
  local rows = horiz and 1 or config.minimap.rows
  local cols = config.minimap.cols
  local cap = cols * rows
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

  -- a wider gutter shows longer line names (#704)
  local function name_cols()
    return minimap.name_cols((cols - minimap.COLS) * (cell_px + gap_px), text_w("0", palette.fonts.gutter_xs))
  end

  local board_w -- the pin board row's width (#734), nil while it is empty
  local function fit_width()
    if dead or horiz then return end
    local mine = { board_w }
    for t, n in pairs(widths) do if alive(t) and t.screen == s then mine[#mine + 1] = n end end
    local w = gutter.fit(palette.metrics.sidebar_width, mine)
    -- the clearances (marks, desk inset, stamp) read it (#721)
    if s.vimado_gutter_w ~= w then
      s.vimado_gutter_w = w
      awesome.emit_signal("vimado::gutter_width", s)
    end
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

  local on_fg, label_at = piece.on_fg, piece.label_at
  local function label(font, valign)
    return draw.label{ font = font or palette.fonts.gutter_xs, valign = valign }
  end
  -- the line number (.num) as one canvas: a recolour or a new number only
  -- repaints it, and the line stays few widgets deep (below). It heads the
  -- first row of a wrapped line (.is-wrap); the portrait bar centres it
  local function num_widget()
    local lb = draw.label{ font = palette.fonts.gutter, markup = true }
    -- a named line (#638): its name under the number, on an 8px line below the
    -- 9px one, together one cell's 17px
    local nm = draw.label{ font = palette.fonts.gutter_xs }
    local num_h = palette.px(9)
    local markup, fg, num_w, name, name_fg, name_alpha = "", palette.role.aux_fg, 0, nil, nil, 1
    local self = draw.canvas{ name = "vimado.sidebar.num", screen = s,
      size = function(width, height)
        return math.min(num_w, width), math.min(horiz and palette.metrics.aux_height - 2 or cell_px, height)
      end,
      paint = function(_, cr, w, h, context)
        local y = horiz and math.max(0, (h - cell_px) / 2) or 0
        if not name then return label_at(lb, cr, context, markup, 0, y, w, cell_px, fg) end
        label_at(lb, cr, context, markup, 0, y, w, num_h, fg)
        label_at(nm, cr, context, name, 0, y + num_h, w, cell_px - num_h, name_fg, name_alpha)
      end }
    -- str: the number as vimado_widget_tree reads it; m: as Pango markup; nme:
    -- the shown name (#638) in nme_fg at nme_alpha
    function self:show(str, m, w, f, nme, nme_fg, nme_alpha)
      local grown = w ~= num_w
      markup, num_w, fg = m, w, f
      name, name_fg, name_alpha = nme, nme_fg, nme_alpha or 1
      rawset(self, "vimado_text", nme and (str .. " " .. nme) or str)
      if grown then self:relayout() else self:redraw() end
    end
    return self
  end
  -- a line's cells as one self-drawn widget (#262): awesome 4.3's widget
  -- caches are weak, so every GC cycle dropped the fit of the ~5 widgets a
  -- cell took and the next change re-fitted them all. This one fits from the
  -- row's numbers, and a change that keeps its width only repaints it.
  -- A vimado/draw canvas (#393): Clay keeps it on somewm as an image; its
  -- pieces are vimado/piece (.wm-aux-cell, #274), shared with the edge tabs.
  -- .is-more: a dashed box, 8px text, as wide as its text (min 17px).
  -- .is-ghost (#738): a minimized client's piece, dashed, at 0.4; a click
  -- restores it.
  -- .is-view (#610): a scroll line's cells on screen, at full strength over
  -- a 2px rule, nahui in the accent, manga in the line's fg. .mark (#705): the
  -- letter in 9px bold task-mark-fg on a solid task-mark badge, on the cell's
  -- top-right corner; the font and palette.px follow the density
  local mark_font = density.scale_font(palette.fonts.gutter_2xs, 9 / 8)
  local nahui = palette.skin == "nahui"
  local view_px = palette.px(2)
  -- over(cr, rects, row): paints after the cells (the pin board's dog-ears,
  -- #734); press(self, i, button) -> true takes a press on cell i over
  local function cells_widget(over, press)
    local small, letter = label(palette.fonts.gutter_2xs), label(mark_font)
    local painter = piece.new()
    local row, rects, fg, accent = { cells = {} }, { width = 0, height = 0 }, nil, nil
    -- the side bar's rows are as wide as the bar, so the widget keeps room
    -- for `cols` cells: a cell more or less (a move) repaints, not re-lays out
    -- the bar, unless it adds or drops a row. The portrait row is as wide as its
    -- cells, and so is every row on somewm: Clay solves the whole tree on a
    -- change anyway, and an image can't shrink to the bar as a fit does
    local reserve = (horiz or compat.somewm) and 0 or cols * cell_px + (cols - 1) * gap_px
    -- a viewport mark (.is-view) under the last row adds its rule's height
    local function extent()
      return math.max(rects.width, reserve), math.max(rects.height, cell_px) + (row.view and view_px or 0)
    end
    local function fill(cr, col)
      cr:set_source(gears.color(col))
      cr:fill()
    end
    -- .mark: the badge (minimap.badge), 11x12 with its top-right corner 4px
    -- right of and 3px over the cell's; a 1px aux-bg halo cuts it off the
    -- cell it overhangs
    local function draw_letter(context, cr, r, str, w)
      local b = minimap.badge(r, { text_w = text_w(str, mark_font), w = w, min_w = palette.px(11),
        h = palette.px(12), pad = palette.px(2), dx = palette.px(4), dy = palette.px(3) })
      local halo = palette.dpx(1)
      cr:rectangle(b.x - halo, b.y - halo, b.w + 2 * halo, b.h + 2 * halo); fill(cr, palette.role.aux_bg)
      cr:rectangle(b.x, b.y, b.w, b.h); fill(cr, palette.role.task_mark)
      label_at(letter, cr, context, str, b.x, b.y, b.w, b.h, palette.role.task_mark_fg)
    end
    local function paint(_, cr, w, _, context)
      for i, r in ipairs(rects) do
        local c = row.cells[i]
        cr:push_group()
        local strong
        if c then
          strong = c.cursor or c.master or c.state or c.frozen or c.docked or c.view
          painter:draw(context, cr, c, r, fg, accent)
          if c.view then
            cr:rectangle(r.x, r.y + r.h, r.w, view_px)
            fill(cr, nahui and accent or fg)
          end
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
        cr:paint_with_alpha(c and c.ghost and 0.4 or strong and 1 or 0.75)
      end
      -- letters last: a corner overhangs the next cell
      if over then over(cr, rects, row) end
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
      rects = minimap.rects(r, { cell = cell_px, gap = gap_px, more = more, cols = cols })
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
      if press and press(self, i, button) then return end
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

  -- the pin board (#734, epic #731): sticky clients' row above line 1, the
  -- same on every line, none while no client is pinned. A dog-ear heads it
  -- where a line's number sits, each cell carries one in its corner (the
  -- artifact's Layers card), past them the cells are a line's: marks, the
  -- cursor, promotions, ghosts, +n. A click focuses, a long press or
  -- middle-click opens the actions, a drag onto a line unpins the client
  -- there (#737's placement: after the line's last focused word).
  -- Off the line-switch path: one pass over the screen's clients when a
  -- client joins, leaves or changes on the board, never on a switch; a switch
  -- costs a table lookup per focus change and, with clients pinned, one key
  -- compare on the new ink: it repaints only when the board would look different
  local function pin_board(list)
    local header_w, flap_px, ear_px = palette.px(10), palette.px(9), palette.px(5)
    local pin -- the dog-ears' colour (layer.pin_ink: manga fg-1, nahui the accent)
    local function pin_col()
      return layer.pin_ink(palette.skin) == "accent" and ink.current().color or palette.role.fg_1
    end
    local function fill_poly(cr, pts, col)
      cr:new_path()
      cr:move_to(pts[1], pts[2])
      for i = 3, #pts, 2 do cr:line_to(pts[i], pts[i + 1]) end
      cr:close_path()
      cr:set_source(gears.color(col))
      cr:fill()
    end
    local header = draw.canvas{ name = "vimado.sidebar.board", screen = s,
      size = function(width, height)
        return math.min(header_w, width), math.min(horiz and palette.metrics.aux_height - 2 or cell_px, height)
      end,
      paint = function(_, cr, w, h)
        if not pin then return end
        local d = minimap.dogear(math.max(0, (w - flap_px) / 2), math.max(0, (h - flap_px) / 2), flap_px, flap_px)
        fill_poly(cr, d.flap, pin)
      end }
    rawset(header, "vimado_text", "pin")

    -- a cell dropped on a line of this screen's gutter: unpinned there
    local function drop(c)
      if dead or not (c and c.valid and c.sticky) then return end
      local w, m = mouse.current_wibox, mouse.coords()
      if not w then return end
      local bw = w.border_width or 0
      local t = minimap.drop_line(w:find_widgets(m.x - w.x - bw, m.y - w.y - bw))
      if not (t and t.activated and t.screen == c.screen) then return end
      client.focus = c -- operate works on the focused client's screen
      local undo = require("vimado.modes.cmd").operate("unpin", { id = compat.client_id(c), line = t.index })
      if undo then require("vimado.modes").record_undo(undo) end
    end
    -- the drag, from past the slop until button 1 comes up
    local function drag(c)
      if mousegrabber.isrunning() then return end
      mousegrabber.run(function(m)
        if m.buttons[1] then return true end
        gears.timer.delayed_call(drop, c)
        return false
      end, "fleur")
    end
    -- long press off: a release clicks, a move past the slop drags (hold.lua
    -- does both with it on, and the long press besides)
    local function track(click, on_drag)
      local at = mouse.coords()
      local st = longpress.feed(longpress.IDLE, { "press", at.x, at.y }, longpress.slop(palette.metrics.hit_min))
      mousegrabber.run(function(m)
        local outcome
        st, outcome = longpress.feed(st, m.buttons[1] and { "move", m.x, m.y } or { "release", m.x, m.y })
        if outcome ~= "click" and outcome ~= "drag" then return true end
        gears.timer.delayed_call(outcome == "drag" and on_drag or click)
        return false
      end, "left_ptr")
    end
    local shown = 0 -- the cells drawn (past them: the +n cell)
    local function press(self, i, button)
      if button ~= 1 or i > shown then return false end
      local c = self.targets[i]
      local function click() focus_cell(c) end
      local function on_drag() drag(c) end
      if hold.on() then
        hold.press(click, function() require("vimado.clientmenu").open(c) end, { drag = on_drag })
      elseif mousegrabber.isrunning() then
        click()
      else
        track(click, on_drag)
      end
      return true
    end
    local box = cells_widget(function(cr, rects, row)
      for i = 1, #row.cells do
        local r = rects[i]
        fill_poly(cr, minimap.dogear(r.x, r.y, r.w, ear_px).cut, pin)
      end
    end, press)

    -- the row, then a paragraph's break under it: manga a solid 1.5px rule,
    -- nahui the 4px band between hairlines
    local rule = nahui and 1 or palette.dpx(1.5)
    local row_w = wibox.widget{
      { { header, box, spacing = gap_px, layout = wibox.layout.fixed.horizontal },
        top = pad_v, bottom = pad_v, left = pad_l, right = pad_r, widget = wibox.container.margin },
      bottom = horiz and 0 or rule, right = horiz and rule or 0,
      color = nahui and palette.role.aux_rule or palette.role.aux_fg, widget = wibox.container.margin }
    local board = wibox.widget{ row_w, visible = false,
      layout = horiz and wibox.layout.fixed.horizontal or wibox.layout.fixed.vertical }
    if nahui then
      board:add(wibox.widget{
        { wibox.widget.textbox(), bg = palette.role.surface_1, widget = wibox.container.background },
        bottom = horiz and 0 or 1, right = horiz and 1 or 0, color = palette.role.aux_rule,
        forced_height = not horiz and palette.px(4) + 1 or nil, forced_width = horiz and palette.px(4) + 1 or nil,
        widget = wibox.container.margin })
    end

    -- the board's clients (minimap.on_board, mod+j order), from the last pass
    local words, had, last_key = nil, setmetatable({}, { __mode = "k" }), nil
    local function collect()
      local out, on = {}, setmetatable({}, { __mode = "k" })
      for _, c in ipairs(client.get(s)) do
        if minimap.on_board(c) and awful.client.focus.filter(c) then
          out[#out + 1] = { id = compat.client_id(c), class = c.class, c = c, label = label_of(c),
            ghost = c.minimized or nil, letter = letter_of(c), agent = c.vimado_agent, urgent = c.urgent,
            marked = c.marked, frozen = c.vimado_frozen, docked = c.vimado_docked, inset = insetmat.is(c) or nil,
            raised = insetmat.lifted(c) or nil }
          on[c] = true
        end
      end
      return out, on
    end
    local function render()
      if dead then return end
      if not words then words, had = collect() end
      local focus = client.focus
      local row = minimap.board(words, focus and compat.client_id(focus), cap)
      if not row then
        if board.visible then board.visible = false end
        last_key = nil
        if board_w then board_w = nil; resize() end
        return
      end
      for i = 1, #words do box.targets[i] = words[i].c end
      for i = #words + 1, #box.targets do box.targets[i] = nil end
      shown = #row.cells
      local accent, col = ink.current().color, pin_col()
      local key = minimap.board_key(row, { fg = palette.role.aux_fg, accent = accent, pin = col })
      if not board.visible then board.visible = true end
      if key == last_key then return end
      last_key = key
      if col ~= pin then pin = col; header:redraw() end
      local cells_w = box:show(row, palette.role.aux_fg, accent)
      -- the gutter grows to it as to a line's row (vimado/gutter.fit)
      local w = minimap.width{ pad_l = pad_l, num = header_w, gap = gap_px, cells = { cells_w },
        cell_gap = gap_px, pad_r = pad_r, edge = edge }
      if board_w ~= w then board_w = w; resize() end
    end
    local pending = false
    local function schedule()
      if dead or pending then return end
      pending = true
      gears.timer.delayed_call(function() pending = false; render() end)
    end
    -- a client that is, or was, on the board changed: a new pass
    local function changed(c)
      if had[c] or (c.valid and c.screen == s and minimap.on_board(c)) then words = nil; schedule() end
    end
    for _, sig in ipairs({ "manage", "unmanage", "swapped", "property::screen", "property::sticky",
        "property::vimado_scratch", "property::hidden", "property::minimized", "property::class", "property::name",
        "property::urgent", "property::marked", "property::vimado_agent", "property::vimado_frozen",
        "property::vimado_mark", "property::vimado_docked" }) do
      client.connect_signal(compat.signal(sig), changed)
      trash[#trash + 1] = function() client.disconnect_signal(compat.signal(sig), changed) end
    end
    -- a floating pinned client's cell is raised as a line's (#735)
    if insetmat.layers() then
      for _, sig in ipairs({ "property::floating", "property::fullscreen", "property::maximized",
          "property::maximized_horizontal", "property::maximized_vertical" }) do
        client.connect_signal(sig, changed)
        trash[#trash + 1] = function() client.disconnect_signal(sig, changed) end
      end
    end
    -- the cursor: only a focus change on the board's own clients
    local function focused(c) if had[c] then schedule() end end
    for _, sig in ipairs({ "focus", "unfocus" }) do
      client.connect_signal(sig, focused)
      trash[#trash + 1] = function() client.disconnect_signal(sig, focused) end
    end
    -- a new ink: the lit cell (and nahui's pins) may change; an empty board skips it
    local sub = ink.subscribe(function() if next(had) then schedule() end end)
    trash[#trash + 1] = function() ink.unsubscribe(sub) end
    schedule()
    return wibox.widget{ board, list, layout = horiz and wibox.layout.fixed.horizontal or wibox.layout.fixed.vertical }
  end

  local taglist = awful.widget.taglist{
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
        rawset(self, "vimado_line", t) -- a pin board cell dropped here (#734)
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
        local num, box, stripe_w, pad = one("num"), one("cells"), one("bar"), one("pad")
        -- the number's hover tip (#638), on the number only: right of the side
        -- bar, above the portrait one. Added while the line has a label to show
        local tip = ui.tooltip{ objects = {}, mode = "outside",
          preferred_positions = horiz and { "top" } or { config.gutter_side == "right" and "left" or "right" },
          preferred_alignments = { "middle" } }
        local tipped
        local function tip_for(text)
          if text then tip.text = esc(text); tip.markup = esc(text) end
          if text and not tipped then tip:add_to_object(num); tipped = true
          elseif not text and tipped then tip:remove_from_object(num); tip.visible = false; tipped = false end
        end
        trash[#trash + 1] = function() tip:remove_from_object(num); tip.visible = false end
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
          -- a named line's name (#638) may be wider still: a closed fold has none
          local name = not fold and minimap.line_name(config.minimap.line_names, t.vimado_name, name_cols()) or nil
          local num_w = minimap.num_width{ min = palette.px(10), digits = text_w(tostring(#s.tags), palette.fonts.gutter),
            fold = fold and text_w((chevron or "") .. label, palette.fonts.gutter) or nil,
            name = name and text_w(name, palette.fonts.gutter_xs) or nil }
          -- the hover tip (#638): every line's label, a fold's lines one a row
          local tip_lines = {}
          for i = fold and fold.first or t.index, fold and fold.last or t.index do
            local ft = s.tags[i]
            if ft then tip_lines[#tip_lines + 1] = { label = liner.label(ft), title = liner.title(ft) } end
          end
          local tip_text = minimap.tip(tip_lines)
          local focus = client.focus
          -- a scroll line with hidden words marks its cells on screen (#610)
          local row = minimap.row(list, focus and compat.client_id(focus), cap, not fold and scroll.shown(t) or nil)
          local key = minimap.line_key(row, { label = label, num_w = num_w, fg = fg, fill = fill, stripe = stripe,
            accent = accent.color, last = para.last, fold = fold, name = name, tip = tip_text })
          -- targets before the key check: the key knows a client by its XID,
          -- which a new client can reuse at the same spot with the same look
          -- every client, past the shown cells too: the +n cell's middle-click lists those
          for i = 1, #list do box.targets[i] = list[i].c end
          for i = #list + 1, #box.targets do box.targets[i] = nil end
          if key == last_key then return end
          last_key = key

          -- the name's ink: aux-label, the row's own colour at 0.75 on a lit row
          -- (focus / selected), so it reads on manga's ink block
          local lit = active or sel
          num:show((chevron or "") .. label, (chevron and span(palette.role.aux_label, chevron) or "") .. esc(label), num_w, fg,
            name, lit and fg or palette.role.aux_label, lit and 0.75 or 1)
          tip_for(tip_text)
          local cells_w = box:show(row, fg, accent.color)
          -- the mark's rule takes its height from the row's bottom padding
          if not horiz then pad.bottom = row.view and math.max(0, pad_v - view_px) or pad_v end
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
  return pin_board(taglist)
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

  local pair_w = not horiz and sysmon.pair_width(s) + palette.dpx(4) or 0
  local function single()
    return fold.single(palette.skin, gutter.width(s) - skin.traits[palette.skin].gutter_edge, pair_w)
  end
  local one
  local function layout()
    one = not horiz and single()
    box:reset()
    for _, id in ipairs(ids) do folds[id](folder.is_folded(id)) end
    local rows = horiz and fold.rows(ids, function() return false end) or fold.rows(ids, folder.is_folded, one)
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
  if not horiz then
    -- a wider line widens the gutter: the pairs come back
    local function on_width(sc) if sc == s and s.valid and single() ~= one then layout() end end
    awesome.connect_signal("vimado::gutter_width", on_width)
    trash[#trash + 1] = function() awesome.disconnect_signal("vimado::gutter_width", on_width) end
  end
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
  local right = not horiz and config.gutter_side == "right" -- the side bar on the right (#706)
  local trash, pause = {}, {}

  local bar = awful.wibar{
    position = aux.position(mode.orient, config.gutter_side), screen = s,
    width  = (not horiz) and palette.metrics.sidebar_width or nil,
    height = horiz and palette.metrics.aux_height or nil,
    bg = palette.role.aux_bg, fg = palette.role.aux_fg, visible = visible }
  bar:connect_signal("mouse::enter", require("vimado.barfocus").queue) -- the pointer may have changed screens (#519)

  -- somewm's frame grows a screen's workarea past the screen when the tiled
  -- clients' minimum heights overflow it (25 in a tile column), and a
  -- stretched side bar grows along (#435): hold it to the top of its slot,
  -- as tall as the room from there to the screen's bottom, less what the
  -- bottom edge reserves (vimado's on-screen keyboard, a bottom dock, a layer
  -- surface's zone such as an external keyboard's): a taller gutter holds the
  -- frame's middle row down and pushes them off the screen unreserved (#729, #742)
  if compat.somewm and not horiz then
    local function fit_screen()
      if not s.valid then return end
      local g = s.geometry
      local h = g.y + g.height - bar.y - compat.edge_reserve(s, "bottom")
      if h > 0 and bar.height ~= h then bar.height = h end
    end
    bar.stretch = false
    bar.align = "top"
    bar.height = s.workarea.height
    bar:connect_signal("property::y", fit_screen)
    s:connect_signal("property::geometry", fit_screen)
    awesome.connect_signal("vimado::reserve", fit_screen)
    trash[#trash + 1] = function()
      bar:disconnect_signal("property::y", fit_screen)
      s:disconnect_signal("property::geometry", fit_screen)
      awesome.disconnect_signal("vimado::reserve", fit_screen)
    end
  end

  -- vivid themes: the screen-side edge takes the accent (vital's sidebar)
  local stops = wibar_gradient.stops(palette.role, "aux_bg")
  if stops then
    local len = horiz and palette.metrics.aux_height or palette.metrics.sidebar_width
    -- the edge sits against the screen edge: the side bar's side, bottom for the portrait one
    draw.bg(bar, { type = "linear", from = horiz and { 0, len } or { right and len or 0, 0 },
      to = horiz and { 0, 0 } or { right and 0 or len, 0 }, stops = stops }, palette.role.aux_bg)
  end

  -- the sections (gutter_sections, #652): the head up to the minimap, the
  -- tail at the bar's end; a user builder that raises or returns nil is left out
  local ctx = { screen = s, orient = mode.orient, skin = palette.skin,
    size = horiz and palette.metrics.aux_height or palette.metrics.sidebar_width }
  local function built(sec)
    if sec.id == "taglist" then return build_taglist(s, mode, horiz, trash, bar) end
    if sec.id == "sys" then return build_sys(s, horiz, trash, pause) end
    if sec.id == "player" then return build_player(mode, horiz, trash, pause) end
    if sec.block then -- the bar's items while the gutter shows (#766)
      return require("vimado.gutterfoot").block(s, sec.block, sec.head, trash, edge_px(), palette.role.aux_border)
    end
    if sec.id then -- a `cells` name (#655)
      local spec = require("vimado.usercells").find(config.cells, sec.id)
      return spec and section(require("vimado.widgets.usercell").gutter(s, spec, horiz, trash, pause), horiz)
    end
    local w = guarded(sec.fn, ("gutter_sections[%d]"):format(sec.i))(ctx)
    return w and section(w, horiz)
  end
  local function group(secs)
    local box = { layout = horiz and wibox.layout.fixed.horizontal or wibox.layout.fixed.vertical }
    for _, sec in ipairs(secs) do box[#box + 1] = built(sec) end
    -- the minimap alone stays the align's own child, as it always was
    if #secs == 1 and secs[1].id == "taglist" then return box[1] end
    return box
  end
  local head, tail = aux.sections(config.gutter_sections, mode)
  s.vimado_gutter_sys = gutteritems.holds_sys(head, tail) -- nahui's bar drops its own (#769)
  -- the bar's items that move here (#766): runs of them as one block each
  local moved = gutteritems.moved(config.wibar, config.gutter_sections, mode.orient)
  head, tail = gutteritems.blocks(head, moved), gutteritems.blocks(tail, moved)
  for _, sec in ipairs(head) do if sec.block then sec.head = true end end
  s.vimado_gutter_items = moved

  bar:setup{
    { group(head), nil, group(tail),
      layout = horiz and wibox.layout.align.horizontal or wibox.layout.align.vertical },
    -- 1.5px ink edge against the desktop (border-right / border-left on the right / border-top)
    right = (horiz or right) and 0 or edge_px(), left = right and edge_px() or 0, top = horiz and edge_px() or 0,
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

-- whether the gutter on s shows: Zb's and gutter = "auto"'s (#765) state,
-- not a zen / reveal hide of the bar
function S.shown(s) return s.vimado_gutter_shown end

-- the one change point for "the gutter shows on s" (#766): on a change sets
-- the bar's visibility and signals vimado::gutter_shown (s, on); the bar's
-- moving items (vimado/gutteritems.lua) follow it. Zen / revealer hides stay
-- on bar.visible and do not go through it.
function S.show(s, on)
  if s.vimado_gutter_shown == on then return end
  s.vimado_gutter_shown = on
  if s.mygutter then s.mygutter.visible = on end
  awesome.emit_signal("vimado::gutter_shown", s, on)
end

-- the gutter built: which bar items it holds changed (vimado::gutter_items, s)
local function items_changed(s)
  awesome.emit_signal("vimado::gutter_items", s)
end

function S.setup(s)
  local g = s.geometry
  s.manga_aux_mode = aux.mode(g.width, g.height)
  require("vimado.gutterfoot").wire()
  s.mygutter, s.manga_aux_trash = build(s, s.manga_aux_mode, S.shown(s))
  items_changed(s)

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
    items_changed(s)
  end)
  return s.mygutter
end

return S
