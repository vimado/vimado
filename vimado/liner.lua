-- vimado/liner.lua — dynamic lines at runtime (#223, #224, ADR 0015): makes and
-- deletes a screen's lines (tags), deletes a line its last client left (vimado's
-- volatility: deferred, never the last line), keeps each line's title
-- (t.name) on its name or master, and signals vimado::lines (s, at, delta)
-- when lines come or go. vimado/lines holds the rules. Runtime.
--
-- t.vimado_name: the user's name for a line (:rename), nil when unnamed.
-- t.vimado_pinned: the line stays when it empties (t v, #219); a linewise cut
-- (dd) still takes it.
-- t.vimado_ink: the line's ink (#229, ADR 0020), nil for global_ink; a run of
-- lines in one ink is a paragraph. Ink changes signal vimado::paragraphs (s).
-- t.vimado_line = true marks the tags this module made (all of them).
-- t.vimado_fold / t.vimado_fold_closed: the line's fold (#231, vimado/linefold); the
-- lines a closed fold hides set awful's t.hide, so the taglists skip them.
local awful = require("awful")
local T = require("vimado.skin").t
local gears = require("gears")
local lines = require("vimado.lines")
local linefold = require("vimado.linefold")
local master = require("vimado.master")
local compat = require("vimado.compat")
local termname = require("vimado.termname")

local M = {}

local function config() return require("vimado.config") end

-- client id -> the name a line takes from it as its master (#730,
-- vimado/termname.line: a terminal's program, else its class; false: none),
-- kept so a line switch reads a field and parses no titles; a title or class
-- change updates it
local derived = {}

local function derive(c)
  local id = compat.client_id(c)
  local n = derived[id]
  if n == nil then
    n = termname.line(c, config()) or false
    derived[id] = n
  end
  return n or nil
end

-- the master's name on t: the tiled master of the screen's selected tags
-- (getmaster may be a floating client, #355), so a line out of view (or viewed
-- alongside another) falls back to its first focusable client in mod+j order
local function master_name(t)
  local s = t.screen
  if t.selected and #s.selected_tags == 1 then
    local m = master.pick(awful.client.tiled(s))
    if m and m.valid and not (m.vimado_cut or m.vimado_scratch) then return derive(m) end
  end
  for _, c in ipairs(client.get(s)) do
    if not (c.vimado_cut or c.sticky or c.vimado_scratch) and awful.client.focus.filter(c) then
      for _, ct in ipairs(c:tags()) do if ct == t then return derive(c) end end
    end
  end
  return nil
end

-- t's title (no number): its name, else its master's (vimado/termname.line)
function M.title(t)
  return lines.title(t.vimado_name, master_name(t))
end

-- t's label where it is printed alone: "2 firefox", "1 nvim"
function M.label(t)
  return lines.label(t.index, t.vimado_name, master_name(t))
end

local function retitle(t)
  if not (t and t.activated) then return end
  local title = M.title(t)
  -- awesome keeps "" as nil: compare as strings, or every refresh rewrites it
  if (t.name or "") ~= title then t.name = title end
end

-- every line of s (a title that changes repaints the taglists: property::name)
function M.refresh(s)
  if not (s and s.valid) then return end
  for _, t in ipairs(s.tags) do retitle(t) end
end

local refreshing = {}
local function refresh_later(s)
  if not s or refreshing[s] then return end
  refreshing[s] = true
  gears.timer.delayed_call(function()
    refreshing[s] = nil
    M.refresh(s)
  end)
end

-- ── folds (#231, ADR 0021) ──────────────────────────────────────────────

local function fold_rows(s)
  local rows = {}
  for i, t in ipairs(s.tags) do rows[i] = { fold = t.vimado_fold, closed = t.vimado_fold_closed } end
  return rows
end

-- awful.tag.setproperty emits on every write: write only what changes
local function set_fold(t, fold, closed)
  if t.vimado_fold ~= fold then t.vimado_fold = fold end
  if t.vimado_fold_closed ~= closed then t.vimado_fold_closed = closed end
end

-- a line put at t's index (made or moved there) joins the fold around it
local function adopt(t)
  local a = linefold.adopt(fold_rows(t.screen), t.index)
  set_fold(t, a.fold, a.closed)
end

-- after any change to s's lines or folds: one run per fold, the lines a
-- closed fold hides out of the bars, the cursor line off a hidden one (vim's
-- zc puts the cursor on the fold's start); signals vimado::folds (s)
function M.refold(s)
  if not (s and s.valid) then return end
  local rows = fold_rows(s)
  local split = linefold.normalize(rows)
  if split then
    for i, c in pairs(split) do set_fold(s.tags[i], c.fold or nil, c.closed or nil) end
    rows = fold_rows(s)
  end
  local hidden = linefold.hidden(rows)
  for i, t in ipairs(s.tags) do
    local want = hidden[i] or false
    if (t.hide or false) ~= want then t.hide = want end
  end
  local primary = require("vimado.aux").primary_tag(s)
  if primary and hidden[primary.index] then
    s.tags[linefold.find(rows, primary.index).first]:view_only()
  end
  awesome.emit_signal("vimado::folds", s)
end

local function apply_folds(s, changes)
  if not changes then return nil end
  local was = {}
  for i, c in pairs(changes) do
    local t = s.tags[i]
    if t then
      was[t] = { t.vimado_fold, t.vimado_fold_closed }
      set_fold(t, c.fold or nil, c.closed or nil)
    end
  end
  M.refold(s)
  return function()
    for t, w in pairs(was) do if t.activated then set_fold(t, w[1], w[2]) end end
    M.refold(s)
  end
end

-- a vimado/linefold rule over s's lines: "create" (from, to), "set" (i, how),
-- "delete" (i), "erase", "all" (closed) -> undo closure, or nil when nothing
-- changed
function M.folds(s, rule, ...)
  if not (s and s.valid) then return nil end
  return apply_folds(s, linefold[rule](fold_rows(s), ...))
end

-- a toast: the line cap was reached (vimado has no beep)
local function refuse(s)
  require("naughty").notify { screen = s, title = T("t_lines"),
    text = T("lines_cap"):format(config().max_lines) }
end

-- make an empty line at index `at` on s (1 .. #s.tags + 1) -> the tag, or nil
-- past max_lines (toasts). opts: { name?, layout? (a suit), pinned?, ink? }:
-- without an ink the line joins the paragraph above (lines.insert_ink)
function M.insert(s, at, opts)
  opts = opts or {}
  local n = #s.tags
  if not lines.can_create(n, config().max_lines) then
    refuse(s)
    return nil
  end
  at = math.max(1, math.min(at, n + 1))
  local ink = opts.ink or lines.insert_ink(M.inks(s), at)
  local layout = opts.layout
    or require("vimado.layouts").resolve(require("vimado.settings").tag_layout({}))
  local t = awful.tag.add("", { screen = s, layout = layout })
  t.vimado_line, t.vimado_name, t.vimado_pinned = true, opts.name, opts.pinned or nil
  t.vimado_ink = lines.stored(ink, config().global_ink)
  t.manga_sfx = config().wallpaper_sfx
  if at <= n then t.index = at end
  adopt(t)
  retitle(t)
  M.refold(s)
  awesome.emit_signal("vimado::lines", s, at, 1)
  return t
end

-- delete line t, which must hold no client but cut ones (held in a register:
-- they leave it too) -> true, or false for the screen's last line
function M.delete(t)
  if not (t and t.activated) then return false end
  local s, at = t.screen, t.index
  local fallback = s.tags[lines.fallback(#s.tags, at) or 0]
  if not fallback then return false end
  for _, c in ipairs(t:clients()) do
    if not c.vimado_cut then return false end
    local keep = {}
    for _, ct in ipairs(c:tags()) do if ct ~= t then keep[#keep + 1] = ct end end
    -- never no line: a client on none is lost once the register lets it go
    c:tags(#keep > 0 and keep or { fallback })
  end
  if not t:delete(fallback, true) then return false end
  M.refold(s)
  awesome.emit_signal("vimado::lines", s, at, -1)
  return true
end

-- whether line t holds a client that counts (not one cut into a register)
local function holds(t)
  for _, c in ipairs(t:clients()) do
    if c.valid and not c.vimado_cut then return true end
  end
  return false
end

-- volatility: lines a client left, checked once the retag in flight is done
local candidates = setmetatable({}, { __mode = "k" })
local sweeping = false

local function sweep()
  sweeping = false
  local by_screen = {}
  for t, how in pairs(candidates) do
    if t.activated and t.screen then
      by_screen[t.screen] = by_screen[t.screen] or {}
      by_screen[t.screen][t] = how
    end
  end
  candidates = setmetatable({}, { __mode = "k" })
  for s, cand in pairs(by_screen) do
    local counts = {}
    for i, t in ipairs(s.tags) do
      -- a line nobody left (a new empty line) counts as full: it stays
      -- a pinned line stays unless a linewise cut forced it
      local gone = cand[t] and not holds(t) and (cand[t] == "force" or not t.vimado_pinned)
      counts[i] = gone and 0 or 1
    end
    local tags = s.tags
    for _, i in ipairs(lines.sweep(counts)) do M.delete(tags[i]) end
    refresh_later(s)
  end
end

-- the marked lines, checked now: an operator ends with this, so a key the
-- same main-loop pass handles next (a batched dddd, send_keys) reads the
-- lines as they are; signals alone wait for the deferred sweep
function M.sweep_now()
  if next(candidates) then sweep() end
end

-- line t lost a client (or an operator emptied it): check it soon. force:
-- a linewise cut (dd), which takes a pinned line too
function M.mark(t, force)
  if not (t and t.activated and t.vimado_line) then return end
  candidates[t] = (force or candidates[t] == "force") and "force" or true
  if not sweeping then
    sweeping = true
    gears.timer.delayed_call(sweep)
  end
end

-- the tag the line number `i` of s names, or nil
function M.at(s, i) return s.tags[i] end

-- name line t (`name` "" or nil clears it: the master labels it again)
function M.rename(t, name)
  if not t then return end
  t.vimado_name = (name and name ~= "") and name or nil
  retitle(t)
end

-- pin line t (t v, #219): it stays when it empties; again unpins it -> pinned
function M.pin(t)
  if not (t and t.activated) then return nil end
  t.vimado_pinned = not t.vimado_pinned or nil
  require("naughty").notify { screen = t.screen, title = T("t_lines"),
    text = T(t.vimado_pinned and "line_pinned" or "line_unpinned"):format(t.index) }
  -- unpinned and already empty: volatility takes it now
  if not t.vimado_pinned and not holds(t) then M.mark(t) end
  return t.vimado_pinned == true
end

-- line t's ink name (#229): its own, else global_ink
function M.ink(t)
  return lines.resolve(t and t.vimado_ink, config().global_ink)
end

-- s's line inks in order, resolved (vimado/lines' paragraph rules take these)
function M.inks(s)
  local out = {}
  for i, t in ipairs(s.tags) do out[i] = M.ink(t) end
  return out
end

-- apply a paragraph change { from, to, ink } (lines.toggle / recolor) to s
-- -> its undo, which puts the old inks back
function M.set_ink(s, change)
  local was = {}
  for i = change.from, change.to do
    local t = s.tags[i]
    if t then
      was[#was + 1] = { tag = t, ink = t.vimado_ink }
      t.vimado_ink = lines.stored(change.ink, config().global_ink)
    end
  end
  awesome.emit_signal("vimado::paragraphs", s)
  return function()
    for _, w in ipairs(was) do
      if w.tag.activated then w.tag.vimado_ink = w.ink end
    end
    awesome.emit_signal("vimado::paragraphs", s)
  end
end

local function move_to(t, to)
  local s, from = t.screen, t.index
  to = math.max(1, math.min(to, #s.tags))
  if to == from then return false end
  t.index = to
  adopt(t)
  M.refold(s)
  awesome.emit_signal("vimado::line_moved", s, from, to)
  return true
end

-- move line t to index `to` of its screen (t i, vim's :m, #219); signals
-- vimado::line_moved (s, from, to) so line numbers held elsewhere follow.
-- -> its undo, or nil when it didn't move. The undo puts t back next to the
-- neighbours it had (vimado/lines move_back): lines made or deleted since
-- (volatility, >o) don't send it to a stale index.
function M.move(t, to)
  if not (t and t.activated) then return nil end
  local s, from = t.screen, t.index
  local prev, nxt = s.tags[from - 1], s.tags[from + 1]
  if not move_to(t, to) then return nil end
  return function()
    if not (t.activated and t.screen == s) then return end
    local function idx(x) return x and x.activated and x.screen == s and x ~= t and x.index or nil end
    move_to(t, lines.move_back(t.index, idx(prev), idx(nxt), from, #s.tags))
  end
end

-- ── restart (#225): the document survives awesome.restart() ─────────────

local docstate = require("vimado.docstate")

local function state_path() return docstate.path(os.getenv("XDG_RUNTIME_DIR"), os.getenv("DISPLAY")) end

-- the state read at startup (nil without one) and where its clients go back
local saved, placed

-- this awesome's pid: restart execs in place and keeps it, so the state is
-- read back only by the process that wrote it
local function own_pid()
  local f = io.open("/proc/self/stat", "r")
  if not f then return nil end
  local stat = f:read("l") or ""
  f:close()
  return tonumber(stat:match("^(%d+)"))
end

local warned_no_dir = false

-- write every screen's lines, names, layouts and windows; 0600 (Gio
-- PRIVATE) in the runtime dir. A failure only loses the layout of lines.
local function save()
  local path = state_path()
  if not path then
    -- no runtime dir: no safe place (never /tmp, other users see it)
    if not warned_no_dir then
      warned_no_dir = true
      gears.debug.print_warning("vimado: lines: no XDG_RUNTIME_DIR: the lines don't survive the restart")
    end
    return
  end
  local screens = {}
  local cmd = package.loaded["vimado.modes.cmd"]
  local marks = cmd and cmd.marks_snapshot()
  local marked, marked_seen = {}, {}
  for s in screen do
    local lines, viewed = {}, {}
    for i, t in ipairs(s.tags) do
      local ws, st = {}, {}
      for _, c in ipairs(t:clients()) do
        local id = compat.client_id(c)
        ws[#ws + 1] = id
        if c.vimado_stashed then st[#st + 1] = id end
        if c.marked and not marked_seen[id] then marked_seen[id] = true; marked[#marked + 1] = id end
      end
      lines[i] = { name = t.vimado_name, layout = t.layout and t.layout.name, windows = ws, stashed = st,
                   pinned = t.vimado_pinned, zen = t.vimado_zen, ink = t.vimado_ink,
                   fold = t.vimado_fold, closed = t.vimado_fold_closed,
                   mwfact = t.master_width_factor, nmaster = t.master_count }
      if t.selected then viewed[#viewed + 1] = i end
    end
    local primary = require("vimado.aux").primary_tag(s)
    screens[s.index] = { selected = primary and primary.index or 1, viewed = viewed, lines = lines,
                         zen = require("vimado.zenmode").global() }
  end
  gears.filesystem.make_directories(path:match("^(.*)/"))
  local Gio = require("lgi").Gio
  local ok, err = pcall(function()
    assert(Gio.File.new_for_path(path):replace_contents(docstate.encode(screens, own_pid(), marks, marked), nil, false,
      Gio.FileCreateFlags.PRIVATE, nil))
  end)
  if not ok then gears.debug.print_warning("vimado: lines: can't keep the document: " .. tostring(err)) end
end

-- the global zen flag the restart kept (#331), for vimado/zenmode.lua
local restored_zen
function M.restored_zen() return restored_zen end

-- the letter marks and marked flags a restart kept (#806), for
-- vimado/modes/cmd.lua to apply once every client is back (done on `startup`)
local restored_marks, restored_marked
function M.restored_marks() return restored_marks end
function M.restored_marked() return restored_marked end

-- read the state once and delete it: a crash later must not replay it
local function load()
  local path = state_path()
  local f = path and io.open(path, "r")
  if not f then return end
  local text = f:read("a")
  f:close()
  os.remove(path)
  local screens, err, extra = docstate.decode(text, own_pid())
  if not screens then
    return gears.debug.print_warning("vimado: lines: ignoring " .. path .. ": " .. tostring(err))
  end
  local dropped = docstate.cap(screens, config().max_lines)
  if dropped > 0 then
    gears.debug.print_warning(("vimado: lines: %d line(s) past max_lines not restored"):format(dropped))
  end
  saved, placed = screens, docstate.index(screens)
  restored_zen = require("vimado.zen").restored(screens)
  restored_marks, restored_marked = extra and extra.marks, extra and extra.marked
  -- startup is over once rc.lua ran: a screen added later (hotplug, RandR
  -- replacing one) starts on one line, not on this restart's
  awesome.connect_signal("startup", function() saved, placed = nil, nil end)
end

-- a screen's lines: those it had before a restart, else one, selected
function M.setup(s)
  if #s.tags > 0 then return end
  local mine = saved and saved[s.index]
  if saved then saved[s.index] = nil end
  if not mine then
    local t = M.insert(s, 1)
    if t then t.selected = true end
    return
  end
  -- save stores awesome's name ("fairv"); vimado.layouts.list holds them all
  local list = require("vimado.layouts").list
  for i, l in ipairs(mine.lines) do
    local t = M.insert(s, i, { name = l.name, layout = docstate.find_layout(list, l.layout), ink = l.ink })
    if t then
      if l.mwfact then t.master_width_factor = l.mwfact end
      if l.nmaster then t.master_count = l.nmaster end
      t.vimado_pinned = l.pinned or nil
      t.vimado_zen = l.zen  -- zen scope line (#331): nil takes the zen.on default
      t.vimado_ink = l.ink  -- #229: nil is global_ink, as saved
      set_fold(t, l.fold, l.closed)
    end
  end
  for _, i in ipairs(mine.viewed) do
    if s.tags[i] then s.tags[i].selected = true end
  end
  if #s.selected_tags == 0 and s.tags[1] then s.tags[1].selected = true end
  M.refold(s)
end

-- a client managed at startup goes back to its lines (after awful.rules and
-- ewmh, which put it by _NET_WM_DESKTOP)
local function restore(c)
  local e = placed and placed[compat.client_id(c)]
  if not e then return end
  placed[compat.client_id(c)] = nil
  local s = screen[e.screen]
  if not (s and s.valid) then return end
  local ts = {}
  for _, i in ipairs(e.lines) do ts[#ts + 1] = s.tags[i] end
  if #ts == 0 then return end
  if c.screen ~= s then c.screen = s end
  c:tags(ts)
  if e.stashed then require("vimado.floater").restash(c) end
end

-- line rules (#228): a new client a rule matches goes to its named line on
-- its screen, made where vimado/lines.rule_place says when missing -> true
-- when routed. follow views the line; pinned pins a line it makes.
function M.route(c)
  local rules = config().line_rules
  if not (rules and rules[1]) then return false end
  local rule = lines.rule_match(rules, { class = c.class, instance = c.instance, role = c.role })
  if not rule then return false end
  local s = c.screen
  local names = {}
  for i, t in ipairs(s.tags) do names[i] = t.vimado_name or false end
  local place = lines.rule_place(names, rules, rule.line)
  local t = place.insert and M.insert(s, place.line, { name = rule.line, pinned = rule.pinned })
    or not place.insert and s.tags[place.line]
  if not t then return false end
  local left = c:tags()
  c:move_to_tag(t)
  -- the lines it was put on only lent it a place: an empty one stays
  for _, lt in ipairs(left) do if lt ~= t then candidates[lt] = nil end end
  if rule.follow then t:view_only() end
  return true
end

-- signals, once per session; reads a restart's state (call before setup)
local wired = false
function M.wire()
  if wired then return end
  wired = true
  client.connect_signal("untagged", function(_, t) M.mark(t); refresh_later(t.screen) end)
  client.connect_signal("tagged", function(_, t) refresh_later(t.screen) end)
  client.connect_signal(compat.signal("unmanage"), function(c)
    derived[compat.client_id(c)] = nil
    for _, t in ipairs(c:tags()) do M.mark(t) end
    refresh_later(c.screen)
  end)
  for _, sig in ipairs({ "swapped", "property::minimized", "property::hidden",
      "property::vimado_scratch" }) do
    client.connect_signal(sig, function(c) refresh_later(c.screen) end)
  end
  client.connect_signal("property::class", function(c)
    derived[compat.client_id(c)] = nil
    refresh_later(c.screen)
  end)
  -- a title (#730): a shell retitles on every command, some per keystroke;
  -- only a client already derived (a line asked for it) whose derived name
  -- changed retitles its own lines, and t.name is written only when it differs
  client.connect_signal("property::name", function(c)
    local id = compat.client_id(c)
    local was = derived[id]
    if was == nil then return end
    local n = termname.line(c, config()) or false
    if n == was then return end
    derived[id] = n
    for _, t in ipairs(c:tags()) do retitle(t) end
  end)
  tag.connect_signal("property::selected", function(t)
    refresh_later(t.screen)
    -- foldopen (#231): a line viewed inside a closed fold opens it
    if t.selected and t.vimado_fold_closed then apply_folds(t.screen, linefold.opens(fold_rows(t.screen), t.index)) end
  end)
  load()
  awesome.connect_signal("exit", function(restarting) if restarting then save() end end)
  -- a launch a line rule matches goes to its line (#228); one with no rule
  -- lands on the cursor line, not on every viewed line (awful's default);
  -- tags an awful rule set, and a transient's (it follows its parent), stay
  client.connect_signal(compat.signal("manage"), function(c)
    if awesome.startup then return restore(c) end
    if c.sticky or c.transient_for then return end
    -- scratchpad.lua's manage handler (connected first) has claimed its own
    if not c.vimado_scratch and M.route(c) then return end
    local ts, viewed = c:tags(), c.screen.selected_tags
    if #ts < 2 or #ts ~= #viewed then return end
    local set = {}
    for _, t in ipairs(viewed) do set[t] = true end
    for _, t in ipairs(ts) do if not set[t] then return end end
    local primary = require("vimado.aux").primary_tag(c.screen)
    if not set[primary] then return end
    c:tags({ primary })
    -- the other viewed lines only lent it a place: an empty one stays
    for _, t in ipairs(ts) do if t ~= primary then candidates[t] = nil end end
  end)
end

return M
