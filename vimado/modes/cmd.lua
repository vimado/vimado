-- vimado/modes/cmd.lua — the commands behind the modal keytables (#157, #190):
-- document motions (vimado/document.lua) and the jumplist, <C-w> window
-- commands, tag and screen moves on the focused screen. Written fresh, not
-- ported (vivid's cmd.moon had undefined globals). Runtime: requires awful.
local awful = require("awful")
local T = require("vimado.skin").t
local gears = require("gears")
local aux = require("vimado.aux")
local docstate = require("vimado.docstate")
local document = require("vimado.document")
local jumplist = require("vimado.jumplist")
local lines = require("vimado.lines")
local marks = require("vimado.marks")
local master = require("vimado.master")
local modal = require("vimado.modal")
local compat = require("vimado.compat")

local M = {}

local function activate(c)
  if c then c:emit_signal("request::activate", "vimado.modal", { raise = true }) end
end

-- the focused client's screen, like mod+j; else the mouse's
local function screen_of() return client.focus and client.focus.screen or awful.screen.focused() end

-- max stacks every client on one geometry, so there is no direction: j / k
-- step through them in mod+j order instead
local STACKED = { max = true, fullscreen = true }
local IDX = { down = 1, up = -1 }

-- n steps towards dir ("left", "down", "up", "right"); stops at the edge
function M.focus(dir, n)
  local stacked = STACKED[awful.layout.getname(awful.layout.get(screen_of()))]
  for _ = 1, n do
    local before = client.focus
    if stacked and IDX[dir] then
      awful.client.focus.byidx(IDX[dir])
    else
      awful.client.focus.bydirection(dir)
    end
    if client.focus == before then break end
  end
  activate(client.focus)
end

function M.swap(dir) awful.client.swap.bydirection(dir) end
-- vanilla's mod+Ctrl+Return: the master swaps places with the focused client;
-- the client's own screen (getmaster's default is the focused screen, the
-- pointer's, which ^W T can leave behind); with the tiled master, never a floating client (#355)
function M.swap_master()
  local c = client.focus
  if not c then return end
  local m = master.pick(awful.client.tiled(c.screen))
  if m and c ~= m then c:swap(m) end
end
function M.cycle(n) awful.client.focus.byidx(n); activate(client.focus) end

-- {n}^Ww: the n-th focusable client on the screen, in mod+j order (vim's window n)
function M.window_n(n)
  local i = 0
  for _, c in ipairs(client.get(screen_of())) do
    if c:isvisible() and awful.client.focus.filter(c) then
      i = i + 1
      if i == n then activate(c); return end
    end
  end
end

-- through the freezer, like ^W c: a frozen client is thawed first, or
-- it could never answer WM_DELETE_WINDOW and would stay stopped (#169)
-- c: a client (the action list, #323), else the focused one
function M.close(c)
  c = c or client.focus
  if c then require("vimado.freezer").close(c) end
end

function M.maximize(c)
  c = c or client.focus
  if c then c.maximized = not c.maximized; c:raise() end
end

function M.float(c)
  c = c or client.focus
  if c then awful.client.floating.toggle(c) end
end

-- the tag the t… keys tune; nil when none is selected (then they do nothing)
local function tag() return aux.primary_tag(screen_of()) end

local function clamp(v, lo, hi) return math.max(lo, math.min(hi, v)) end

-- awful drops an out-of-range value instead of clamping it (11t. would do
-- nothing), so set the property clamped
function M.mwfact(steps)
  local t = tag()
  if t then t.master_width_factor = clamp(t.master_width_factor + 0.05 * steps, 0.05, 0.95) end
end
function M.nmaster(d)
  local t = tag()
  if t then t.master_count = math.max(0, t.master_count + d) end
end
function M.ncol(d)
  local t = tag()
  if t then t.column_count = math.max(1, t.column_count + d) end
end
-- <C-w>=: awful's own defaults
function M.reset()
  local t = tag()
  if t then t.master_width_factor, t.master_count, t.column_count = 0.5, 1, 1 end
end
function M.layout(d) awful.layout.inc(d, screen_of()) end
-- the scroll layout's view (#609, vimado/layouts/scroll.lua): no-ops in any other layout
function M.scroll_view(n, axis) require("vimado.layouts.scroll").scroll(screen_of(), n, axis) end
function M.scroll_align(where) require("vimado.layouts.scroll").align(screen_of(), where) end
function M.scroll_width(dir) return require("vimado.layouts.scroll").step_width(screen_of(), dir) end
function M.screen(d) awful.screen.focus_relative(d) end
-- {n}gt: screen n, when there is one
function M.screen_to(n)
  if n >= 1 and n <= screen.count() then awful.screen.focus(screen[n]) end
end

-- the tag leader `t` (#218): the primary tag's layout, gap and fill policy
function M.tag_layout(name)
  local t, l = tag(), awful.layout.suit
  for part in name:gmatch("[^.]+") do l = l and l[part] end
  l = l or require("vimado.layouts").by_name[name]  -- vimado's own: bsp (#17)
  if t and l then t.layout = l end
end
-- d steps of 1 px at 96 dpi, scaled by the DPI only (the gap isn't chrome text)
function M.tag_gap(d)
  local t = tag()
  if t then t.gap = math.max(0, t.gap + d * require("vimado.palette").dpx(1)) end
end
function M.tag_fill_policy()
  local t = tag()
  if t then
    t.master_fill_policy = t.master_fill_policy == "expand" and "master_width_factor" or "expand"
  end
end

-- tags across screens (vimado/tagmove.lua plans, here applied); tag objects are the ids
local function apply_tagmove(planner, ...)
  local s = screen_of()
  local state = { focused = s.index, primary = aux.primary_tag(s), screens = {} }
  for i = 1, screen.count() do
    local tags = {}
    for _, t in ipairs(screen[i].tags) do tags[#tags + 1] = { id = t, selected = t.selected } end
    state.screens[i] = tags
  end
  local plan = planner(state, ...)
  if not plan then return end
  -- set_screen runs c:tags({t}) on each client of the moved tag: a client on
  -- several moved tags would keep only the last, so record them to give back
  local before, seen = {}, {}
  for _, m in ipairs(plan.moves) do
    for _, c in ipairs(m.tag:clients()) do
      if not seen[c] then
        seen[c] = true
        before[#before + 1] = { client = c, tags = c:tags() }
      end
    end
  end
  local from = {}
  for _, m in ipairs(plan.moves) do from[m.tag] = { m.tag.screen.index, m.tag.index } end
  for _, m in ipairs(plan.moves) do m.tag.screen = screen[m.screen] end
  local now = { tag_screen = {}, clients = {} }
  for _, rec in ipairs(before) do
    local c = rec.client
    if c.valid then now.clients[c] = { screen = c.screen.index, tags = c:tags() } end
    for _, t in ipairs(rec.tags) do
      if t.screen then now.tag_screen[t] = t.screen.index end
    end
  end
  for _, fix in ipairs(require("vimado.tagmove").restore(before, now)) do fix.client:tags(fix.tags) end
  -- the lines left one screen and joined another (ADR 0015): the jumplist
  -- follows, and a screen left without a line gets a new one (vimado/liner
  -- sweeps a line the moves emptied once the retags above are done)
  local moved = {}
  for _, m in ipairs(plan.moves) do
    moved[#moved + 1] = { from = from[m.tag], to = { m.tag.screen.index, m.tag.index } }
  end
  for _, e in ipairs(require("vimado.tagmove").line_events(moved)) do
    awesome.emit_signal("vimado::lines", screen[e[1]], e[2], e[3])
  end
  for _, i in ipairs(plan.fill or {}) do
    local t = require("vimado.liner").insert(screen[i], 1)
    if t then plan.selected[i] = { t } end
  end
  -- it also keeps t.selected and restores the old screen's history: set
  -- every touched screen's whole view afterwards
  for i, view in pairs(plan.selected) do
    local want = {}
    for _, t in ipairs(view) do want[t] = true end
    for _, t in ipairs(screen[i].tags) do t.selected = want[t] or false end
  end
  awful.screen.focus(screen[plan.focus])
end
function M.tag_to_screen() apply_tagmove(require("vimado.tagmove").to_next) end
function M.tags_away() apply_tagmove(require("vimado.tagmove").others_away) end
function M.screen_swap(d) apply_tagmove(require("vimado.tagmove").swap, d) end

function M.client_to_screen()
  if client.focus then client.focus:move_to_screen() end
end

local function on_tag(c, t)
  if c.sticky then return true end
  for _, ct in ipairs(c:tags()) do if ct == t then return true end end
  return false
end

-- screen s (default: the focused one) as a vimado/document snapshot (#189):
-- tags are lines (with `selected`), focusable clients in mod+j order are
-- words. -> doc, cursor, { [id] = client }. The cursor's word is the focused
-- client only when it is a visible word on the cursor line (the primary
-- tag); a sticky, minimized or other-tag focus leaves it off the words.
-- Scratchpads (c.vimado_scratch, #287) are never words.
function M.snapshot(s)
  s = s or screen_of()
  local order, lines, by_id = client.get(s), {}, {}
  for i, t in ipairs(s.tags) do
    local words, last = {}, nil
    for _, c in ipairs(order) do
      if awful.client.focus.filter(c) and not c.vimado_scratch and on_tag(c, t) then
        words[#words + 1] = { id = compat.client_id(c), class = c.class, name = c.name,
                              hidden = c.minimized or c.hidden, sticky = c.sticky }
        by_id[compat.client_id(c)] = c
      end
    end
    for _, c in ipairs(awful.client.focus.history.list) do
      if c.valid and not (c.sticky or c.vimado_scratch) and c.screen == s and on_tag(c, t) then last = compat.client_id(c); break end
    end
    lines[i] = { words = words, last = last, selected = t.selected, name = t.vimado_name, pinned = t.vimado_pinned,
                 ink = require("vimado.liner").ink(t), fold = t.vimado_fold, closed = t.vimado_fold_closed }
  end
  local t, c = aux.primary_tag(s), client.focus
  local word
  if t and c and c.screen == s and not (c.sticky or c.minimized or c.hidden or c.vimado_scratch) and on_tag(c, t) then
    word = compat.client_id(c)
  end
  return { lines = lines }, { line = t and t.index or 1, word = word }, by_id
end

-- ── the document (#190) ─────────────────────────────────────────────────

local jumps = jumplist.new()
client.connect_signal(compat.signal("unmanage"), function(c) jumps:forget(compat.client_id(c)) end)
-- lines came or went (vimado/liner, ADR 0015): jumps past them move along
awesome.connect_signal("vimado::lines", function(s, at, delta) jumps:shift(s, at, delta) end)
-- a line moved (t i, #219): jumps on it go with it
awesome.connect_signal("vimado::line_moved", function(s, from, to) jumps:reorder(s, from, to) end)

-- go to a document cursor on screen s: view its line (tag) unless it is
-- already in view (a multi-tag view stays), then focus its word
local function go(s, cur, by_id)
  local t = s.tags[cur.line]
  if t and not t.selected then t:view_only() end
  local c = cur.word and by_id[cur.word]
  if c and c.valid then activate(c) end
end

-- a jumplist position: the screen object (indices shift after a RandR
-- change), the line and the word
local function position(s, cur) return { screen = s, line = cur.line, word = cur.word } end

-- the cursor's position now, for the jumplist and #164's marks
function M.here()
  local s = screen_of()
  local _, cur = M.snapshot(s)
  return position(s, cur)
end

-- run document motion `name` from the cursor; a jump motion records where it
-- left. A motion that can't move does nothing and returns modal.FAIL (a
-- macro replay stops there, #281).
function M.motion(name, count, arg)
  local s = screen_of()
  local doc, cur, by_id = M.snapshot(s)
  local mo = document.motions[name]
  local to = mo(doc, cur, count, arg)
  if not to or to == cur then return modal.FAIL end
  if mo.jump then jumps:push(position(s, cur)) end
  go(s, to, by_id)
  if to.line == cur.line and to.word == cur.word then return modal.FAIL end
end

-- go to a position: its screen if still there, its line, and its word when
-- that is still a visible word on the line (else the line alone, as forget
-- does: a client minimized or moved since isn't brought back)
local function restore(pos)
  if not pos then return end
  local s = pos.screen
  if not (s and s.valid) then return end
  awful.screen.focus(s)
  local doc, _, by_id = M.snapshot(s)
  local word
  for _, w in ipairs(doc.lines[pos.line] and doc.lines[pos.line].words or {}) do
    if w.id == pos.word and not w.hidden and not w.sticky then word = w.id end
  end
  go(s, { line = pos.line, word = word }, by_id)
end

-- go to a position without recording a jump (visual mode's text objects, #160)
function M.move_to(pos) restore(pos) end

-- a jump to `pos` (#164's marks, #193's n / N): record where it left, then go
function M.jump_to(pos)
  if not pos then return end
  jumps:push(M.here())
  restore(pos)
end

-- record the current position as a jump, for an operator that moves the
-- cursor far (dG, d*: #191)
function M.record_jump() jumps:push(M.here()) end

function M.jump_back(n) restore(jumps:back(M.here(), n)) end
function M.jump_forward(n) restore(jumps:forward(n)) end
function M.jump_previous() restore(jumps:previous(M.here())) end

-- a A I o O: launch, then place the new client (vimado/insert.lua, #192)
function M.insert(kind) require("vimado.insert").launch(M, kind) end

-- q{a-z} / @{a-z}: vim macros (#281), kept and replayed by vimado/modes.lua
function M.macro_record(letter) return require("vimado.modes").macro_record(letter) end
function M.macro_play(letter, count) return require("vimado.modes").macro_play(letter, count) end

-- s{role}, s{a A I o O}{role}: the role's default app (vimado/launchapps.lua,
-- #265), placed as the insert key does when there is one
-- A launch that started nothing returns modal.FAIL (#281); one that did
-- arms vimado/insert's claim, so a macro replay waits for its client.
function M.launch_role(key, kind)
  local apps = require("vimado.launchapps")
  local started = false
  require("vimado.insert").launch(M, kind, function(opts)
    local on_spawn = opts.on_spawn
    opts.on_spawn = function(...) started = true; if on_spawn then on_spawn(...) end end
    apps.start(key, opts)
  end)
  if not started then return modal.FAIL end
end

-- ── letter marks (#164) ─────────────────────────────────────────────────

local marked = marks.new()

-- c.vimado_mark is the letters on c (nil when none): the tasklist and the nahui
-- titlebar repaint on property::vimado_mark, as for vimado_frozen
local function paint_mark(c)
  if not (c and c.valid) then return end
  local letters = marked:letters(compat.client_id(c))
  c.vimado_mark = letters ~= "" and letters or nil
end

client.connect_signal(compat.signal("unmanage"), function(c) marked:forget(compat.client_id(c)) end)

-- m{a}: mark the focused client; the letter leaves its old client
function M.mark_set(letter)
  local c = client.focus
  if not (c and marks.valid(letter)) then return end
  local old = marked:set(letter, compat.client_id(c))
  paint_mark(c)
  for _, o in ipairs(client.get()) do
    if compat.client_id(o) == old then paint_mark(o) end
  end
end

-- a restart's marks (#806): the letters and the marked flags, minus clients
-- that went during it (vimado/docstate.keep). Read vimado/liner's decoded state
-- once, after startup: every restart client is managed by then.
function M.marks_restore()
  local liner = require("vimado.liner")
  local saved, flags = liner.restored_marks(), liner.restored_marked()
  if not (saved or flags) then return end
  local alive = {}
  for _, c in ipairs(client.get()) do alive[compat.client_id(c)] = true end
  local letters, flagged = docstate.keep(saved, flags, alive)
  for letter, id in pairs(letters or {}) do marked:set(letter, id) end
  local want = {}
  for _, id in ipairs(flagged or {}) do want[id] = true end
  for _, c in ipairs(client.get()) do
    if want[compat.client_id(c)] then c.marked = true end
    paint_mark(c)
  end
end
awesome.connect_signal("startup", M.marks_restore)

-- the letter marks, for vimado/docstate (#806): { [letter] = X id }
function M.marks_snapshot() return marked:map() end

-- jump to client c wherever it is now: its screen, its first line (the
-- cursor line when it shows on several), through jump_to. A minimized one is
-- not un-minimized. For '{a} and the `/` search pick (#193).
local function jump_to_client(c)
  if not (c and c.valid) then return end
  local s = c.screen
  local doc, cur = M.snapshot(s)
  local line
  for i, l in ipairs(doc.lines) do
    for _, w in ipairs(l.words) do
      if w.id == compat.client_id(c) and (line == nil or i == cur.line) then line = i end
    end
  end
  if line then M.jump_to({ screen = s, line = line, word = compat.client_id(c) }) end
end

-- the marks on their lines, for the list while `'` waits (#330)
function M.mark_rows()
  local snaps = {}
  return marked:rows(function(id)
    for _, c in ipairs(client.get()) do
      if compat.client_id(c) == id then
        local doc = snaps[c.screen]
        if not doc then doc = M.snapshot(c.screen); snaps[c.screen] = doc end
        for i, l in ipairs(doc.lines) do
          for _, w in ipairs(l.words) do
            if w.id == id then return i, c.class or c.name end
          end
        end
      end
    end
  end)
end

-- '{a}: jump to the marked client
function M.mark_jump(letter)
  local id = marks.valid(letter) and marked:get(letter)
  if not id then return modal.FAIL end
  for _, c in ipairs(client.get()) do
    if compat.client_id(c) == id then return jump_to_client(c) end
  end
  return modal.FAIL
end

-- :delmarks / :delm (#807): drop `op.letters` (or every mark with `op.all`),
-- repainting each client that lost one; the docstate's snapshot is `marked`,
-- so a deleted letter is gone after a restart too
function M.delmarks(op)
  local lost = {}
  if op.all then
    for _, id in pairs(marked:map()) do lost[id] = true end
    marked:clear()
  else
    for _, letter in ipairs(op.letters or {}) do
      local id = marked:delete(letter)
      if id then lost[id] = true end
    end
  end
  for _, c in ipairs(client.get()) do
    if lost[compat.client_id(c)] then paint_mark(c) end
  end
end

-- `/`: pick a window in the palette (scoped to clients) and jump to it.
-- remember(query) stores the query for n / N. The palette's row leaves the
-- mode (a launcher row needs the keyboard), so normal mode is re-entered after
-- the jump: `n` works at once, as after a vim search.
function M.search(remember)
  require("vimado.cmdpalette").open{ pick = function(query, c)
    remember(query)
    jump_to_client(c)
    gears.timer.delayed_call(function() require("vimado.modes").enter("normal") end)
  end }
end

-- required lazily: these build their wiboxes on first use
function M.palette() require("vimado.cmdpalette").open() end
function M.session() require("vimado.power").open() end
-- from an action: vimado.modes leaves normal mode first (media's parent)
function M.visual(kind) require("vimado.visualmode").start(kind) end
function M.media() require("vimado.modes").enter("media") end
function M.pointer() require("vimado.modes").enter("pointer") end
-- the operators (#191): vimado/modes/operate.lua; -> an undo closure or nil
-- a put from an empty register returns modal.FAIL (#281)
-- key: the keyname that ran it (a close of several clients asks first, and
-- that key again runs it, #595)
function M.operate(op, how, register, key)
  local operate = require("vimado.modes.operate")
  if op == "put" and not operate.registers:get(register) then return modal.FAIL end
  return operate.operate(op, how, register, key)
end
-- `.` (#194): the last change again; count replaces its own
function M.repeat_change(count, key) return require("vimado.modes.operate").repeat_last(count, key) end
function M.client_mode() require("vimado.modes").enter("client") end

-- ── the desktop keys (ADR 0014; homes per ADR 0016) ──────────────────────
-- what the former global keys ran, unchanged; their keys are in the modes
function M.launcher() require("vimado.launcher").open() end
function M.terminal() require("vimado.spawn").terminal() end
function M.layout_cycle(d) require("vimado.layoutswitcher").cycle(d) end
function M.focus_idx(n) awful.client.focus.byidx(n) end
function M.swap_idx(n) awful.client.swap.byidx(n) end
function M.incmwfact(d) awful.tag.incmwfact(d) end
function M.focus_back()
  awful.client.focus.history.previous()
  if client.focus then client.focus:raise() end
end
-- `t r` (#738): the shown lines' minimized clients, mod+j order; one comes
-- back, several open the palette's pick list
function M.restore()
  local s = awful.screen.focused()
  local list = {}
  for _, c in ipairs(client.get(s)) do
    if c.minimized then
      for _, t in ipairs(s.selected_tags) do
        if on_tag(c, t) then list[#list + 1] = c; break end
      end
    end
  end
  require("vimado.clientmenu").restore(list)
end
-- naughty's own sweep: every toast on every screen, suspended ones included
function M.dismiss_all()
  local naughty = require("naughty")
  naughty.destroy_all_notifications(nil, naughty.notificationClosedReason.dismissedByUser)
end
function M.tag_step(d) if d < 0 then awful.tag.viewprev() else awful.tag.viewnext() end end
function M.tag_last() awful.tag.history.restore() end
function M.urgent() awful.client.urgent.jumpto(false) end
function M.restart() awesome.restart() end
function M.quit() awesome.quit() end
function M.gutter() require("vimado.wibar").toggle_aux() end
function M.xkb_next() require("vimado.wibar").next_keyboard_layout() end
-- the on-screen keyboard (#464); fails where vimado draws none (knob off, osk.cmd, somewm)
function M.osk_toggle() if not require("vimado.oskbar").toggle() then return modal.FAIL end end
-- a no-op on a screen whose wallpaper doesn't rotate (#289)
function M.theme_toggle() require("vimado.daynightsync").toggle() end
function M.fold_toggle() require("vimado.folder").toggle() end
function M.zen_toggle() require("vimado.zenmode").toggle() end
function M.wallpaper_next() require("vimado.wallcycle").next(awful.screen.focused()) end
function M.scratch(name) require("vimado.scratchpad").toggle(name) end
-- the float layer (#736): vimado/floater.lua; a key with nothing to reach fails
function M.float_layer() return require("vimado.floater").toggle() end
function M.float_cycle(n) return require("vimado.floater").cycle(n) end
function M.pin_cycle(n) return require("vimado.floater").pin_cycle(n) end
function M.float_move(dir, n) return require("vimado.floater").move(dir, n) end
function M.float_resize(dir, n) return require("vimado.floater").resize(dir, n) end
function M.float_gather() return require("vimado.floater").gather(false) end
function M.float_gather_all() return require("vimado.floater").gather(true) end
function M.float_stash() return require("vimado.floater").stash() end
function M.ai_toggle() require("vimado.ai").toggle() end
-- the user config in the configured editor, in a terminal (argv: the path is never shell-parsed)
function M.open_config()
  local menus = require("vimado.menus")
  local path = require("vimado.settings").user_path(os.getenv)
  local pid = require("vimado.spawn").run(menus.edit_argv(require("vimado.config"), path))
  if type(pid) ~= "number" then return modal.FAIL end
end
-- the docs on disk under the checkout (vimado/help.lua, #509)
function M.docs()
  return require("vimado.help").list(require("vimado.config").root, function(p)
    local f = io.open(p, "r")
    if f then f:close() end
    return f ~= nil
  end)
end
function M.read_doc(path)
  local f = io.open(path, "r")
  if not f then return nil end
  local s = f:read("a")
  f:close()
  return s
end
-- a doc (path from M.docs; default: the first) in the `docs.viewer`, in the `terminal`
function M.open_doc(path, heading)
  local help, cfg = require("vimado.help"), require("vimado.config")
  if not path then
    local first = M.docs()[1]
    if not first then
      require("vimado.compat").notify{ title = "help", text = require("vimado.skin").strings[require("vimado.palette").skin].menu_docs_none:format(cfg.root) }
      return modal.FAIL
    end
    path = first.path
  end
  local argv = help.argv(cfg.terminal, help.viewer(cfg.docs, os.getenv), path, heading)
  if type(require("vimado.spawn").run(argv)) ~= "number" then return modal.FAIL end
end
-- an ADR (a `help adr` row, #821): vimado/adrscan git-shows the branch file, writes
-- it (front matter stripped) to a temp, then the `docs.viewer` opens that. Async:
-- git missing, no repo or a gone branch just opens nothing.
function M.open_adr(op)
  require("vimado.adrscan").show(op.file, function(path)
    if not path then return end
    local help, cfg = require("vimado.help"), require("vimado.config")
    require("vimado.spawn").run(help.argv(cfg.terminal, help.viewer(cfg.docs, os.getenv), path))
  end)
end
-- awesome's popup reads awful.key.hotkeys on its first show: it gets the keys as
-- the menus print them (mod+: , not mod+Shift+;), the records stay as they are.
-- The development branch and somewm record keys in another shape: theirs is left
function M.help()
  if compat.somewm or compat.git then return require("awful.hotkeys_popup").show_help() end
  local menus = require("vimado.menus")
  local records, shown = awful.key.hotkeys, {}
  for i, hk in pairs(records) do
    local mods, key = menus.typed(hk.mod or {}, hk.key)
    local cap = menus.keycap(key)
    if cap:match("^%p$") then key = gears.string.xml_escape(cap) end -- the popup's text is markup
    shown[i] = setmetatable({ mod = mods, key = key }, { __index = hk })
  end
  awful.key.hotkeys = shown
  local ok, err = pcall(require("awful.hotkeys_popup").show_help)
  awful.key.hotkeys = records
  if not ok then error(err, 0) end
end
function M.volume(how) require("vimado.osd").volume(how) end
function M.brightness(how) require("vimado.osd").brightness(how) end

-- mod+n (ADR 0015): line n, the last one past the end
function M.view_tag(i)
  local s = awful.screen.focused()
  local t = s.tags[lines.view(i, #s.tags)]
  if t then t:view_only() end
end
-- mod+ctrl+n: line n alongside; past the end there is nothing to add
function M.toggle_tag(i)
  local t = awful.screen.focused().tags[i]
  if t then awful.tag.viewtoggle(t) end
end

-- a place (vimado/lines) on s -> its tag, made when `insert`; nil at the cap.
-- `ink`: a new line's paragraph ink (#229; the cursor line's), nil: the one above
local function line_at(s, place, ink)
  if place.insert then return require("vimado.liner").insert(s, place.line, { ink = ink }) end
  return s.tags[place.line]
end

-- mod+shift+n: the focused client (or c) to line n, or to a new last line past it
function M.move_to_tag(i, c)
  c = c or client.focus
  if not c then return end
  local t = line_at(c.screen, lines.move(i, #c.screen.tags))
  if t then c:move_to_tag(t) end
end

-- new line (t n): stay on an empty line, go to an empty next one, or
-- insert one below; view it
function M.new_line()
  local s = screen_of()
  local doc, cur = M.snapshot(s)
  local t = line_at(s, lines.new_line(doc, cur), doc.lines[cur.line] and doc.lines[cur.line].ink)
  if t then t:view_only() end
end

-- t c (#219): the palette's rename row (ADR 0015), the query typed for you
function M.rename_line() require("vimado.cmdpalette").open({ query = "rename " }) end

-- t v (#219): pin the cursor line (it stays when it empties), or unpin it
function M.pin_line()
  require("vimado.liner").pin(aux.primary_tag(screen_of()))
end

-- t i{n} / t i j / t i k (#219, vim's :m): the cursor line to line n, or n
-- lines down / up -> undo closure (back by its old neighbours), nil when it stays
function M.line_move(how, n)
  local liner = require("vimado.liner")
  local s = screen_of()
  local t = aux.primary_tag(s)
  local from = t and t.index
  local to = t and lines.move_target(from, #s.tags, how, n)
  return to and liner.move(t, to) or nil
end

-- ── folds of lines (#231, vimado/linefold) ─────────────────────────────────

local function cursor_line(s)
  local t = aux.primary_tag(s)
  return t and t.index
end

-- t z f{motion} / t z F: fold the lines a vimado/operators target covers,
-- closed, as vim's zf -> undo closure or nil
function M.fold_range(how)
  local s = screen_of()
  local doc, cur = M.snapshot(s)
  local r = require("vimado.operators").range(doc, cur, how)
  if not (r and r.lines and #r.lines > 0) then return nil end
  local from, to = math.huge, 0
  for _, i in ipairs(r.lines) do from, to = math.min(from, i), math.max(to, i) end
  return require("vimado.liner").folds(s, "create", from, to)
end

-- t z o / c / a (how: "open" | "close" | "toggle") and t z d ("delete") on
-- the cursor line's fold -> undo or nil
function M.fold(how)
  local s = screen_of()
  local i = cursor_line(s)
  if not i then return nil end
  if how == "delete" then return require("vimado.liner").folds(s, "delete", i) end
  return require("vimado.liner").folds(s, "set", i, how)
end

-- t z E (every fold goes) / t z R / t z M (open / close them all)
function M.fold_erase() return require("vimado.liner").folds(screen_of(), "erase") end
function M.fold_all(closed) return require("vimado.liner").folds(screen_of(), "all", closed) end

-- vim's :g (#231, the palette's g/pat/cmd row): op.cmd over op.lines (line
-- numbers of screen s when the row was made) -> one undo closure for u, or nil. d / y
-- take every line at once, one register entry as a linewise visual cut;
-- m0 / m$ move each line in turn (m0 reverses them, as vim); fold folds each
-- run of adjacent lines; close closes their clients, the palette asked first (#595).
function M.global(op, s)
  local liner = require("vimado.liner")
  s = s or screen_of()
  local tags = {}
  for _, i in ipairs(op.lines) do tags[#tags + 1] = s.tags[i] end
  if #tags == 0 then return nil end
  if op.cmd == "d" or op.cmd == "y" or op.cmd == "close" then
    local doc = M.snapshot(s)
    local ids, nums = {}, {}
    for _, t in ipairs(tags) do
      nums[#nums + 1] = t.index
      for _, w in ipairs(document.words(doc, t.index)) do ids[#ids + 1] = w.id end
    end
    -- close (#595): the palette's row asked already
    if op.cmd == "close" then
      return M.operate("close", { ids = ids, lines = nums, linewise = true, confirmed = true })
    end
    return M.operate(op.cmd == "d" and "cut" or "yank", { ids = ids, lines = nums, linewise = true }, op.register)
  end
  local undos = {}
  if op.cmd == "fold" then
    local runs = lines.runs_of(op.lines)
    for _, r in ipairs(runs) do undos[#undos + 1] = liner.folds(s, "create", r[1], r[2]) end
  else
    for _, t in ipairs(tags) do
      if t.activated then undos[#undos + 1] = liner.move(t, op.cmd == "m0" and 1 or #s.tags) end
    end
  end
  if #undos == 0 then return nil end
  return function()
    for i = #undos, 1, -1 do undos[i]() end
  end
end

-- t p (#229): a paragraph starts at the cursor line, or, on a paragraph's
-- first line, it joins the one above -> undo closure, nil (beep) on line 1
function M.paragraph_toggle()
  local liner, s = require("vimado.liner"), screen_of()
  local t = aux.primary_tag(s)
  local change = t and lines.toggle(liner.inks(s), t.index)
  return change and liner.set_ink(s, change) or nil
end

-- t a{ink} (#229): the cursor line's paragraph takes ink `name` -> undo
-- closure, nil when it has it already
function M.paragraph_ink(name)
  local liner, s = require("vimado.liner"), screen_of()
  local t = aux.primary_tag(s)
  local change = t and lines.recolor(liner.inks(s), t.index, name)
  return change and liner.set_ink(s, change) or nil
end

-- t e c / t e n / t e w (#219): explode the cursor line by class / client
-- name / one per client (vimado/modes/operate) -> undo closure or nil
function M.explode(by) return M.operate("explode", { by = by }) end

-- send to a new line (mod+shift+o / >o, >O above): the focused client goes to
-- a fresh line below / above the cursor's, and the view follows it
function M.send_new_line(dir)
  local c = client.focus
  if not c then return end
  local doc, cur = M.snapshot(c.screen)
  local t = line_at(c.screen, lines.send(cur, dir or 1), doc.lines[cur.line] and doc.lines[cur.line].ink)
  if not t then return end
  c:move_to_tag(t)
  t:view_only()
  activate(c)
end

-- client keys: c is the client awful hands a client binding, else the focused one
function M.fullscreen(c)
  c = c or client.focus
  if c then c.fullscreen = not c.fullscreen; c:raise() end
end
function M.mark(c)
  c = c or client.focus
  if c then c.marked = not c.marked end
end
function M.minimize(c)
  c = c or client.focus
  if c then c.minimized = true end
end
function M.ontop(c)
  c = c or client.focus
  if c then c.ontop = not c.ontop end
end
-- pin or unpin (#737): unpinning places the client after the cursor's word,
-- as ^W U does (vimado/modes/operate.lua), never where its old tags were
function M.sticky(c)
  c = c or client.focus
  if not c then return end
  if c.sticky then return M.operate("unpin", { id = compat.client_id(c) }) end
  c.sticky = true
end
function M.freeze(c)
  c = c or client.focus
  if c then require("vimado.freezer").toggle(c) end
end

-- Print keys (#140): save a PNG under the pictures dir, copy it, toast the
-- path; screenshot_cmd replaces the region variant
function M.screenshot(variant)
  local naughty = require("naughty")
  local config = require("vimado.config")
  if variant == "region" and config.screenshot_cmd then
    return awful.spawn.with_shell(config.screenshot_cmd)
  end
  local shot = require("vimado.screenshot")
  local c
  if variant == "window" then
    c = client.focus
    if not c then
      compat.notify{ title = T("t_screenshot"), text = T("shot_no_window") }
      return
    end
  end
  local home = os.getenv("HOME")
  local f = home and io.open(home .. "/.config/user-dirs.dirs", "r")
  local userdirs = f and f:read("*a")
  if f then f:close() end
  local ok, dir = pcall(shot.dir, os.getenv("XDG_PICTURES_DIR"), home, userdirs)
  if not ok then
    compat.notify{ title = T("t_shot_failed"), text = tostring(dir), preset = naughty.config.presets.critical }
    return
  end
  local path = shot.file(dir, os.date("%Y%m%d-%H%M%S"))
  compat.screenshot(variant, path, c, function(code, err)
    local t = shot.toast(code, err, path, compat.somewm)
    if not t then return end
    compat.notify{ title = t.title, text = t.text,
      preset = t.critical and naughty.config.presets.critical or nil }
  end)
end

return M
