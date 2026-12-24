-- vimado/bartab.lua — bar tabs (#701, ADR 0030, design BarTabs): the focus tab
-- (the inlaid titlebar of the screen's focused or last-focused client) among
-- chips, its width plan, a tab canvas's parts and their hit test. Pure: no
-- awful/wibox/gears/beautiful; vimado/bartabs.lua draws what this plans.
local tasklist = require("vimado.tasklist")
local M = {}

-- tabs replace the tiled titlebars; titlebars_on_tiled brings the old look back
function M.on(config) return not config.titlebars_on_tiled end

-- wide(list, focus, history) -> index in `list` of the focus tab, or nil.
-- list: the screen's tasks in line order; focus: client.focus (any screen);
-- history: the screen's focus history, latest first. The focused client when
-- listed; else the latest listed one in history that isn't minimized.
function M.wide(list, focus, history)
  local at = {}
  for i, c in ipairs(list) do at[c] = i end
  if focus ~= nil and at[focus] then return at[focus] end
  for _, c in ipairs(history or {}) do
    if at[c] and not c.minimized then return at[c] end
  end
  return nil
end

-- plan(widths, avail, min, more_w, wide, wide_min) -> { order, widths, folded,
-- hidden, cursor }. widths: every task's natural width (the focus tab's is
-- ignored); wide: the focus tab's index or nil. The focus tab keeps at least
-- max(wide_min, 40% of avail) and takes what the chips leave; the chips run
-- tasklist.plan on the rest (shrink the widest, then fold the tail into `+n`).
-- order: task indexes to place, left to right (the focus tab after the shown
-- chips before it); widths[i]: each placed task's width; folded: the indexes
-- behind `+n`. Without a focus tab it is tasklist.plan's.
-- glyph (BarSpace 3A, #768): each task's glyph-only width (glyph + minimap
-- label), a number or one per task; nil skips the step. Chips whose floors
-- overflow go glyph-only from the tail before any folds; glyph[i] = true
-- marks them.
function M.plan(widths, avail, min, more_w, wide, wide_min, glyph)
  local chips = {}
  for i = 1, #widths do if i ~= wide then chips[#chips + 1] = i end end
  local floor = 0
  if wide then floor = math.min(avail, math.max(wide_min, math.floor(avail * 0.4))) end
  local cw, cmin = {}, {}
  for k, i in ipairs(chips) do
    cw[k] = widths[i]
    cmin[k] = type(min) == "table" and min[i] or min
  end
  local room = avail - floor
  local glyphs = M.glyph_only(cw, cmin, room, glyph and chips, glyph)
  for k in pairs(glyphs) do
    local g = type(glyph) == "table" and glyph[chips[k]] or glyph
    cw[k], cmin[k] = g, g
  end
  local p = tasklist.plan(cw, room, cmin, more_w, nil)
  local out = { order = {}, widths = {}, folded = {}, hidden = p.hidden, glyph = {} }
  for k in pairs(glyphs) do out.glyph[chips[k]] = true end
  local used = 0
  for k = 1, p.shown do
    out.widths[chips[k]] = p.widths[k]
    used = used + p.widths[k]
  end
  for k = p.shown + 1, #chips do out.folded[#out.folded + 1] = chips[k] end
  if wide then
    out.widths[wide] = avail - used - (p.hidden > 0 and more_w or 0)
  end
  local placed = false
  for k = 1, p.shown do
    local i = chips[k]
    if wide and not placed and i > wide then
      out.order[#out.order + 1] = wide
      placed = true
    end
    out.order[#out.order + 1] = i
  end
  if wide and not placed then out.order[#out.order + 1] = wide end
  -- the focus tab never folds: the focused client is never behind `+n`
  out.cursor = false
  return out
end

-- glyph_only(widths, floors, room, ids, glyph) -> { [k] = true } for the
-- chips that go glyph-only: from the tail, while the floors overflow `room`.
-- ids[k]: chip k's task index into a per-task `glyph`; a chip whose glyph-only
-- width is no narrower than its floor stays as it is. Nil ids: none.
function M.glyph_only(widths, floors, room, ids, glyph)
  local out = {}
  if not ids then return out end
  local need = 0
  for k = 1, #widths do need = need + floors[k] end
  for k = #widths, 1, -1 do
    if need <= room then break end
    local g = type(glyph) == "table" and glyph[ids[k]] or glyph
    if g < floors[k] then
      out[k] = true
      need = need - floors[k] + g
    end
  end
  return out
end

-- label(c, wide, max_chars, n) -> the tab's text parts. c: { class, name };
-- n: a terminal's vimado/termname name or nil (#710).
-- The focus tab: { app = class lower-case, title = name }, a terminal's
-- { app = program, title = the rest of its line }; a chip: { title =
-- tasklist.label's }.
function M.label(c, wide, max_chars, n)
  if wide then
    if n and n.app then return { app = n.app, title = n.rest or "" } end
    if n and n.cwd then return { app = (c.class or "?"):lower(), title = n.cwd } end
    local class = (c.class and c.class ~= "") and c.class:lower() or "?"
    return { app = class, title = c.name or "" }
  end
  return { title = tasklist.label(c, false, max_chars, n) }
end

-- text(label) -> one line: "app · title", either part alone without the other
function M.text(l)
  local app, title = l.app or "", (l.title or ""):gsub("%s+", " ")
  if app ~= "" and title ~= "" then return app .. " \u{00B7} " .. title end
  return app ~= "" and app or title
end

-- a tab canvas, left to right: pad, glyph, props, title, mark, close, pad,
-- then the 1px divider. o: { pad, gap, glyph, props, mark, close, title }
-- widths, 0 for a part not drawn (no gap beside it).
local function parts(o)
  return { { "props", o.props }, { "title", o.title }, { "mark", o.mark }, { "close", o.close } }
end

-- natural(o) -> a tab's natural width (the title at its own width)
function M.natural(o)
  local w = o.pad + o.glyph + o.pad + 1
  for _, p in ipairs(parts(o)) do
    if p[2] > 0 then w = w + o.gap + p[2] end
  end
  return w
end

-- body(width, o) -> { glyph, props, title, mark, close } as { x, w }: the
-- right parts flush right, the title the room between (never negative). A
-- chip without its close drawn (the room kept for a hover) centres glyph,
-- props and title in what the title leaves, so its sides match (#707).
function M.body(width, o)
  local lead = 0
  if o.close == 0 and o.title > 0 then
    local room = width - 1 - o.pad - o.mark - (o.mark > 0 and o.gap or 0)
      - (o.pad + o.glyph + (o.props > 0 and o.gap + o.props or 0) + o.gap)
    lead = math.max(0, math.floor((room - o.title) / 2))
  end
  local r = { glyph = { x = o.pad + lead, w = o.glyph } }
  local x = o.pad + lead + o.glyph
  if o.props > 0 then
    r.props = { x = x + o.gap, w = o.props }
    x = x + o.gap + o.props
  end
  local right = width - 1 - o.pad
  for _, id in ipairs({ "close", "mark" }) do
    if o[id] > 0 then
      right = right - o[id]
      r[id] = { x = right, w = o[id] }
      right = right - o.gap
    end
  end
  local tx = x + o.gap
  r.title = { x = tx, w = math.max(0, right - lead - tx) }
  return r
end

-- hint(levels, room, want) -> the index of the widest hint the bar keeps
-- (#707). levels: the hint's widths, widest first, the last its smallest
-- (0: hidden); room: the hint's and the tabs' width together; want: what
-- the tabs would take in full (every chip and the focus tab's whole title).
-- The hint gives way to the tabs: shortened, then hidden.
function M.hint(levels, room, want)
  for i, w in ipairs(levels) do
    if room - w >= want then return i end
  end
  return #levels
end

-- drop(n, o, anchor, screen) -> { x, y, w, h }: the `+n` drop list (BarSpace
-- 3A, #768) of n folded clients, under the bar, its right edge on `+n`'s
-- (anchor: `+n`'s { x, w } on the screen; screen: its workarea { x, y, w }),
-- kept on the screen. o: { row, pad, width } (row height, top and bottom pad,
-- the list's width).
function M.drop(n, o, anchor, screen)
  local w = math.min(o.width, screen.w)
  local x = anchor.x + anchor.w - w
  x = math.max(screen.x, math.min(x, screen.x + screen.w - w))
  return { x = x, y = screen.y, w = w, h = 2 * o.pad + n * o.row }
end

-- drop_hit(y, o, n) -> the drop list's row index under y, or nil (the pads)
function M.drop_hit(y, o, n)
  local i = math.floor((y - o.pad) / o.row) + 1
  if y < o.pad or i > n then return nil end
  return i
end

-- hit(rects, x) -> "close" on the close box, else "tab"
function M.hit(r, x)
  local c = r.close
  if c and x >= c.x and x < c.x + c.w then return "close" end
  return "tab"
end

-- click(is_focus_tab) -> "none" on the focus tab (it is the window, ADR
-- 0030), "focus" on a chip (a minimized client comes back)
function M.click(is_focus) return is_focus and "none" or "focus" end

-- the focus tab's window controls: `id` is the vimado/modes/cmd.lua action each
-- runs (as tasklist.CONTROLS), manga the glyph, nahui the line pictogram
M.CONTROLS = {
  { id = "minimize", glyph = "\u{2013}", icon = "ctl_minimize" },
  { id = "maximize", glyph = "\u{25A1}", icon = "ctl_maximize" },
  { id = "close", glyph = "\u{00D7}", icon = "ctl_close", danger = true },
}

-- controls(c, focus, s) -> the controls tab c shows on screen s's bar: all of
-- them on the focused client's tab while it is on s, else none
function M.controls(c, focus, s)
  if focus ~= nil and c == focus and focus.screen == s then return M.CONTROLS end
  return {}
end

-- what a chip (not the wide tab) shows of clientprops.list's entries: the
-- floating glyph, and the sticky one while layers pin (#733), in list order
function M.chip_props(list, pin)
  local out = {}
  for _, e in ipairs(list) do
    if e.id == "floating" or (pin and e.id == "sticky") then out[#out + 1] = e end
  end
  return out
end

return M
