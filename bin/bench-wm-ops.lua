-- bin/bench-wm-ops.lua — in-process window-management timing, loaded into a
-- nested awesome by bin/bench-wm-ops.sh (vimado or the stock rc.lua alike).
-- Only reads the WM and drives awful's public API; it changes no vimado code.
--
-- Timing: an op starts in a timer callback and ends when awesome emits
-- "refresh" with the op's signal seen. gears.timer connected its delayed-call
-- runner to "refresh" before this file loads, so our handler runs after every
-- deferred arrange / redraw / wallpaper the op queued: wall = the whole Lua
-- pass, cpu = os.clock (process CPU, so idle waits don't count).
-- Key probe: the same "refresh" end sets the root property _BENCH_MARK, which
-- bin/bench-xprobe.c waits for after injecting keys with XTEST. Under somewm
-- (BENCH_BACKEND=somewm, #772) there is no X root: each marker is its
-- monotonic time, a line in $BENCH_DIR/marks, which bin/bench-wlprobe.c reads.
-- Results: TSV lines in $BENCH_DIR/<wm>.tsv; <tag>.done files signal the shell.
local awful = require("awful")
local gears = require("gears")
local GLib = require("lgi").GLib
-- LuaJIT builds (awesome-luajit, #247) have 5.1's global unpack only
local unpack = table.unpack or unpack -- luacheck: ignore 113

-- scroll layout bench (vimado only; #612); nil when vimado is not loaded
local kscroll, klayouts
do
  local ok, m = pcall(require, "vimado.layouts.scroll")
  if ok then kscroll = m end
end
do
  local ok, m = pcall(require, "vimado.layouts")
  if ok then klayouts = m end
end

local B = {}
local DIR = assert(os.getenv("BENCH_DIR"), "BENCH_DIR unset")
local WM = os.getenv("BENCH_WM") or "wm"
local function now() return GLib.get_monotonic_time() end -- us
-- somewm emits request::manage / request::unmanage only, never 4.3's names
local SOMEWM = os.getenv("BENCH_BACKEND") == "somewm"
local MANAGE = SOMEWM and "request::manage" or "manage"
local UNMANAGE = SOMEWM and "request::unmanage" or "unmanage"

local function append(file, line)
  local f = assert(io.open(DIR .. "/" .. file, "a"))
  f:write(line, "\n")
  f:close()
end
local function done(tag) append(tag .. ".done", "ok") end
local function log(msg) append(WM .. ".log", os.date("%H:%M:%S ") .. msg) end

local waiting    -- { kinds = {..}, cb = fn } for an in-process op
local armed      -- { kinds = {..} } for the key probe's marker
local suppress   -- a restore ran this pass: its signals don't count
local marks = 0
local arranges = 0 -- per-op arrange count when counting
local count_arranges = false -- whether to count arranges and log them

-- ── end-of-pass detection ──────────────────────────────────────────────────
-- signal kinds an op (or a key) waits for; set by the emitters below
local seen = {}
local function saw(kind) return function() seen[kind] = true end end
tag.connect_signal("property::selected", saw("tag"))
tag.connect_signal("property::layout", saw("layout"))
client.connect_signal("focus", saw("focus"))
client.connect_signal("swapped", saw("swap"))
client.connect_signal("tagged", saw("move"))
client.connect_signal(MANAGE, saw("manage"))
client.connect_signal(UNMANAGE, saw("unmanage"))
-- scroll layout view changes emit vimado::strip (#612)
awesome.connect_signal("vimado::strip", saw("strip"))
-- awful.layout.arrange emits "arrange" on the screen; used to time a pure
-- re-arrange, e.g. with clients already parked, and to count arranges (#612).
-- The handler is connected once at load; count_arranges controls counting.
awful.screen.connect_for_each_screen(function(s)
  s:connect_signal("arrange", function()
    saw("arrange")()
    if count_arranges then arranges = arranges + 1 end
  end)
end)

-- "paint": a deferred call ran (gears' delayed calls are where wibox
-- drawables repaint and awful arranges): the felt scenarios' kind, which has no
-- signal of its own. wibox.drawable looks timer.delayed_call up on each draw,
-- so wrapping the field catches every repaint queued after this file loads
do
  local delayed = gears.timer.delayed_call
  gears.timer.delayed_call = function(f, ...)
    return delayed(function(...) seen.paint = true; return f(...) end, ...)
  end
end
-- a popup closing unmaps without a repaint: its pass counts as one
drawin.connect_signal("property::visible", saw("paint")) -- luacheck: ignore 113

local function any(kinds)
  for _, k in ipairs(kinds) do if seen[k] then return true end end
  return false
end

local mark
if SOMEWM then
  -- unbuffered, kept open: one write per marker, like set_xproperty
  local f = assert(io.open(DIR .. "/marks", "a"))
  f:setvbuf("no")
  mark = function() f:write(now(), "\n") end
else
  awesome.register_xproperty("_BENCH_MARK", "number")
  mark = function() awesome.set_xproperty("_BENCH_MARK", marks) end
end
local function pass()
  seen = {}
  marks = marks + 1
  mark()
  if armed.after then armed.after() end
end
if SOMEWM then
  -- somewm's drawable.draw only queues the drawable; it repaints at the next
  -- frame's clay::declare, never through delayed_call, so in-place redraws
  -- (a typed query) went unseen. do_redraw is the one shared upvalue every
  -- drawable's repaint goes through, ones built before this file included.
  -- It runs while the frame is composed, after that loop's "refresh": the
  -- pass is marked here, or it would wait for an unrelated later event
  local new = require("wibox.drawable").new
  for i = 1, math.huge do
    local name, redraw = debug.getupvalue(new, i)
    if not name then error("bench: no do_redraw upvalue in somewm's wibox.drawable") end
    if name == "do_redraw" then
      debug.setupvalue(new, i, function(...)
        seen.paint = true
        if armed and not suppress and any(armed.kinds) then pass() end
        return redraw(...)
      end)
      break
    end
  end
end
awesome.connect_signal("refresh", function()
  if suppress then suppress = false; seen = {}; return end
  if waiting and any(waiting.kinds) then
    local w = waiting
    waiting, seen = nil, {}
    return w.cb()
  end
  if armed and any(armed.kinds) then return pass() end
end)

-- count arranges per screen during an op; used to verify scroll = 1 arrange.
-- The handler is connected once at load; on/off just reset the count and flag.
local function count_arranges_on()
  arranges = 0
  count_arranges = true
end
local function count_arranges_off()
  count_arranges = false
end

-- ── state the ops share ────────────────────────────────────────────────────
local s
local function tags() return s.tags end
local function line1_client()
  for _, c in ipairs(tags()[1]:clients()) do if c.valid then return c end end
end

-- line 1 in scroll with its strip arranged (the cursor set): scroll.scroll and
-- scroll.align return false on a strip that was never arranged, so the op did
-- nothing and no event came (#682). wide widens the cursor's column one
-- preset and starts at the first column: the default 3 columns of 1/3 fill
-- the view exactly, and the last has nothing to its right, so scroll(1)
-- moves neither view nor cursor. A no-op when scroll_bench already did it
function B.to_scroll(wide)
  local t = tags()[1]
  if t.layout == klayouts.by_name.scroll and kscroll.active(s) then return end
  awful.layout.set(klayouts.by_name.scroll, t)
  awful.layout.arrange(s)
  if not wide then return end
  -- the cursor starts on the strip's last column, which has nothing to its
  -- right: put it on the first, widen it, view at the start
  local first = awful.client.tiled(s)[1]
  if first then client.focus = first end
  awful.layout.arrange(s)
  kscroll.step_width(s, 1)
  kscroll.align(s, "start")
end

-- view line 1, tile everywhere, focus its first client: every batch starts here
function B.prep()
  s = screen.primary
  for i = 1, #tags() do awful.layout.set(awful.layout.suit.tile, tags()[i]) end
  tags()[1]:view_only()
  local c = line1_client()
  if c then client.focus = c; c:raise() end
  seen = {}
  -- back-to-back ops outrun Lua 5.3's incremental GC (a 125 MB heap over
  -- ~20 MB live, #305): collect before every batch and key op, outside the
  -- timed windows and the same in both WMs, so one batch's garbage isn't the
  -- next one's GC debt and the nested awesome stays under 200 MB
  collectgarbage("collect")
end

-- ── the ops: same awful calls in both WMs ──────────────────────────────────
local moved
local spawned = {}
local OPS = {
  tag_next      = { "tag", function() awful.tag.viewnext(s) end },
  tag_prev      = { "tag", function() awful.tag.viewprev(s) end },
  tag_index     = { "tag", function(i) tags()[i % 2 == 1 and 3 or 1]:view_only() end },
  -- a pair: away then back, so every batch leaves the lines as it found them
  move_client   = { "move", pair = { { "move", "move_client" }, { "move", "move_client" } }, function(i)
    if i % 2 == 1 then
      moved = client.focus
      moved:move_to_tag(tags()[2])
    else
      moved:move_to_tag(tags()[1])
    end
  end },
  swap          = { "swap", function() awful.client.swap.byidx(1, client.focus) end },
  focus         = { "focus", function() awful.client.focus.byidx(1) end },
  layout_toggle = { "layout", function(i)
    awful.layout.set(i % 2 == 1 and awful.layout.suit.fair or awful.layout.suit.tile)
  end },
  layout_cycle  = { "layout", function() awful.layout.inc(1) end },
  -- scroll-vs-tile pairs (#612). tile_* set tile first so vimado's own tile
  -- baseline is measured under the same runner; scroll_* set scroll first.
  -- focus/swap are the same awful calls; the difference is the layout.
  tile_focus    = { "focus", function() awful.layout.set(awful.layout.suit.tile, tags()[1]); awful.client.focus.byidx(1) end },
  tile_swap     = { "swap",  function() awful.layout.set(awful.layout.suit.tile, tags()[1]); awful.client.swap.byidx(1, client.focus) end },
  -- toggle scroll / tile so this op always emits a layout change (#612)
  scroll_set    = { "layout", function()
    if not klayouts then return end
    local t = tags()[1]
    if t.layout == klayouts.by_name.scroll then
      awful.layout.set(awful.layout.suit.tile, t)
    else
      awful.layout.set(klayouts.by_name.scroll, t)
    end
  end },
  scroll_focus  = { "focus", function() if klayouts then awful.layout.set(klayouts.by_name.scroll, tags()[1]); awful.client.focus.byidx(1) end end },
  scroll_swap   = { "swap",  function() if klayouts then awful.layout.set(klayouts.by_name.scroll, tags()[1]); awful.client.swap.byidx(1, client.focus) end end },
  -- scrolling moves the cursor to the next in-view column, so focus fires
  scroll_right  = { "focus", function() if kscroll then B.to_scroll(true); kscroll.scroll(s, 1) end end },
  scroll_left   = { "focus", function() if kscroll then B.to_scroll(true); kscroll.scroll(s, -1) end end },
  -- align moves the view without moving the cursor; emits vimado::strip
  scroll_align  = { "strip", function() if kscroll then B.to_scroll(true); kscroll.align(s, "end") end end },
  -- a pair: odd runs spawn, even runs close that client, so the line never
  -- holds more than one extra xterm (a batch of spawns would pile up 200,
  -- grow the tasklist under the timing and overflow tile's geometry).
  -- wall includes xterm's own startup / exit; cpu is awesome's alone
  spawn_close   = { "manage", pair = { { "manage", "spawn" }, { "unmanage", "close" } }, function(i)
    if i % 2 == 1 then
      local t = "bench-x-" .. i
      spawned[#spawned + 1] = t
      return awful.spawn({ "xterm", "-T", t, "-e", "sh" }, false)
    end
    local want = table.remove(spawned, 1)
    for _, c in ipairs(client.get()) do
      if c.name == want then return c:kill() end
    end
    error("close: no client " .. tostring(want))
  end },
}
B.ORDER = { "tag_next", "tag_prev", "tag_index", "move_client", "swap", "focus",
            "layout_toggle", "layout_cycle", "spawn_close" }

-- ── sampler: time-weighted stacks (os.clock deltas between count hooks) ────
-- C time between two hooks lands on the next sampled Lua line, so a cairo
-- paint shows up in the Lua function that called it.
local prof
-- a redraw's drawable -> "WxH+X+Y", to tell the bars, titlebars and popups apart
local dlabel = setmetatable({}, { __mode = "k" })
local function drawable_label(lvl)
  local _, d = debug.getlocal(lvl, 1)
  if type(d) ~= "table" or not d.drawable then return "drawable ?" end
  local l = dlabel[d]
  if not l then
    local ok, g = pcall(function() return d.drawable:geometry() end)
    l = ok and ("drawable %dx%d+%d+%d"):format(g.width, g.height, g.x, g.y) or "drawable ?"
    dlabel[d] = l
  end
  return l
end
local function hook()
  local t = os.clock()
  local d = t - prof.last
  local top = debug.getinfo(2, "Sl")
  if top then
    local k = top.short_src .. ":" .. (top.currentline or 0)
    prof.self[k] = (prof.self[k] or 0) + d
  end
  local fs, ms, root, draw = {}, {}, nil, nil
  local lvl = 2
  while true do
    local info = debug.getinfo(lvl, "Sn")
    if not info then break end
    if info.what ~= "C" then
      local src = info.short_src
      local k = src .. ":" .. info.linedefined .. " " .. (info.name or "?")
      if not fs[k] then fs[k] = true; prof.fn[k] = (prof.fn[k] or 0) + d end
      if not ms[src] then ms[src] = true; prof.mod[src] = (prof.mod[src] or 0) + d end
      -- outermost frame outside gears' plumbing (delayed-call runner,
      -- protected_call, emit_signal) and us: the handler that owns the sample
      if not src:find("/gears/", 1, true) and not src:find("bench-wm-ops", 1, true) then
        root = k
      end
      if info.name == "do_redraw" and src:find("wibox/drawable.lua", 1, true) then
        draw = drawable_label(lvl + 1) -- +1: drawable_label is a frame itself
      end
    end
    lvl = lvl + 1
  end
  if root then prof.root[root] = (prof.root[root] or 0) + d end
  if draw then prof.draw[draw] = (prof.draw[draw] or 0) + d end
  prof.total = prof.total + d
  prof.last = os.clock()
end
local function prof_start()
  prof = { self = {}, fn = {}, mod = {}, root = {}, draw = {}, total = 0, last = os.clock() }
  debug.sethook(hook, "", 200)
end
local function prof_dump(file)
  debug.sethook()
  local out = assert(io.open(DIR .. "/" .. file, "w"))
  out:write(("total_cpu_ms\t%.1f\n"):format(prof.total * 1e3))
  -- fn_vimado: fn rows from vimado's own files (a WM without them gets none)
  prof.fn_vimado = {}
  for k, v in pairs(prof.fn) do
    if k:find("vimado/", 1, true) and not k:find("bench-wm-ops", 1, true) then prof.fn_vimado[k] = v end
  end
  for _, sec in ipairs({ "root", "draw", "fn", "fn_vimado", "mod", "self" }) do
    local rows = {}
    for k, v in pairs(prof[sec]) do rows[#rows + 1] = { k, v } end
    table.sort(rows, function(a, b) return a[2] > b[2] end)
    out:write("## ", sec, "\n")
    for i = 1, math.min(25, #rows) do
      out:write(("%6.1f%%\t%8.2fms\t%s\n"):format(100 * rows[i][2] / math.max(prof.total, 1e-9),
        rows[i][2] * 1e3, rows[i][1]))
    end
  end
  out:close()
  prof = nil
end

-- ── runner ─────────────────────────────────────────────────────────────────
-- run op `name` n times (after `warm` discarded runs), `gap` s apart; tail > 0
-- also records process CPU from the op's start until `tail` s later
local function run_op(name, n, warm, gap, phase, tail, k)
  local op = OPS[name]
  local i = 0
  local per = op.pair and 2 or 1
  log(("%s %s: %d runs"):format(phase, name, (n + warm) * per))
  local function step()
    i = i + 1
    if i > (n + warm) * per then return k() end
    -- j: the run number; kind / label: what this run waits for / records as
    local j = math.ceil(i / per)
    local kind, label = op[1], name
    if op.pair then kind, label = unpack(op.pair[2 - i % 2]) end
    if count_arranges then arranges = 0 end
    local w0, c0 = now(), os.clock()
    local ok, err = pcall(op[2], i)
    if not ok then log(name .. ": " .. tostring(err)); return k() end
    -- generous: the sampler slows an op several times over
    local guard = gears.timer.start_new(prof and 30 or 5, function()
      if waiting then
        waiting, seen = nil, {}
        log(("%s #%d: timed out waiting for %s"):format(label, j, kind))
        step()
      end
      return false
    end)
    waiting = { kinds = { kind }, cb = function()
      guard:stop()
      local w1, c1 = now(), os.clock()
      local function rec(cpu_tail)
        if j > warm then
          append(WM .. ".tsv", ("api\t%s\t%s\t%d\t%d\t%d\t%s"):format(phase, label, j - warm,
            w1 - w0, math.floor((c1 - c0) * 1e6), cpu_tail and math.floor(cpu_tail * 1e6) or ""))
          if count_arranges then
            append("arranges.tsv", ("%s\t%s\t%d\t%d"):format(phase, label, j - warm, arranges))
          end
        end
        gears.timer.start_new(gap, function() step(); return false end)
      end
      if tail > 0 then
        local left = tail - (w1 - w0) / 1e6
        gears.timer.start_new(math.max(left, 0.001), function() rec(os.clock() - c0); return false end)
      else
        rec()
      end
    end }
    -- signals that fire synchronously during the op are already in `seen`;
    -- process them on the next tick so the callback runs even if no further
    -- refresh is queued (scroll layout changes can emit property::layout
    -- before `waiting` exists, #612)
    if seen[kind] then
      gears.timer.delayed_call(function()
        if waiting and any(waiting.kinds) then
          local w = waiting
          waiting, seen = nil, {}
          w.cb()
        end
      end)
    end
  end
  step()
end

local function chain(list, each, final)
  local j = 0
  local function nxt()
    j = j + 1
    if j > #list then return final() end
    each(list[j], nxt)
  end
  nxt()
end

-- ops: list of names (default ORDER). A batch preps once per op.
function B.run(tag_, phase, n, warm, gap, ops, tail)
  chain(ops or B.ORDER, function(name, nxt)
    B.prep()
    -- let the prep's own passes and X replies settle
    gears.timer.start_new(0.3, function()
      run_op(name, n, warm, gap, phase, tail or 0, nxt)
      return false
    end)
  end, function() B.prep(); done(tag_) end)
end

-- scroll-vs-tile interleaved rounds (#612). Each round runs the same action
-- under tile then scroll (or scroll then tile) so per-round deltas cancel
-- host load. B.prep() runs before every op so state is predictable; scroll
-- focus and swap then start from line 1 already arranged in scroll, outside
-- the timed window, so they time the op and not the tile -> scroll switch
-- (#643; that switch is what scroll_set times). Also counts arranges per
-- op: a scroll costs one at most.
local SCROLL_PAIRS = { { "tile_focus", "scroll_focus" },
                       { "tile_swap", "scroll_swap" },
                       { "scroll_set", "scroll_right" },
                       { "scroll_set", "scroll_align" } }
function B.scroll_bench(tag_, phase, n, warm, gap)
  if not klayouts or not klayouts.by_name.scroll then
    log("scroll_bench: vimado scroll layout not available")
    return done(tag_)
  end
  count_arranges_on()
  count_arranges = true
  chain(SCROLL_PAIRS, function(names, nxt)
    local total = (n + warm) * 2
    local i = 0
    local function step()
      i = i + 1
      if i > total then return nxt() end
      local round = math.ceil(i / 2)
      -- alternate which side goes first each round
      local a, b = names[1], names[2]
      if round % 2 == 0 then a, b = b, a end
      local name = (i % 2 == 1) and a or b
      B.prep()
      if name == "scroll_focus" or name == "scroll_swap" then
        awful.layout.set(klayouts.by_name.scroll, tags()[1])
      elseif name == "scroll_right" or name == "scroll_align" then
        B.to_scroll(true)
      end
      gears.timer.start_new(0.05, function()
        run_op(name, 1, round <= warm and 1 or 0, gap, phase, 0, function()
          gears.timer.start_new(gap, function() step(); return false end)
        end)
        return false
      end)
    end
    step()
  end, function()
    count_arranges = false
    count_arranges_off()
    B.prep(); done(tag_)
  end)
end

-- idle CPU over `secs`, for the tail columns' baseline
function B.idle(tag_, secs)
  local c0 = os.clock()
  gears.timer.start_new(secs, function()
    append(WM .. ".tsv", ("idle\tbaseline\tidle\t1\t%d\t%d\t"):format(math.floor(secs * 1e6),
      math.floor((os.clock() - c0) * 1e6)))
    done(tag_)
    return false
  end)
end

-- idle CPU with tiled clients all visible (#612)
function B.tile_idle(tag_, secs)
  s = screen.primary
  for i = 1, #tags() do awful.layout.set(awful.layout.suit.tile, tags()[i]) end
  tags()[1]:view_only()
  awful.layout.arrange(s)
  gears.timer.start_new(0.5, function()
    local c0 = os.clock()
    gears.timer.start_new(secs, function()
      append(WM .. ".tsv", ("idle\ttile_visible\tidle\t1\t%d\t%d\t"):format(
        math.floor(secs * 1e6), math.floor((os.clock() - c0) * 1e6)))
      done(tag_)
      return false
    end)
    return false
  end)
end

-- idle CPU with scroll clients mostly parked off-screen (#612)
function B.scroll_idle(tag_, secs)
  if not kscroll then return done(tag_) end
  s = screen.primary
  awful.layout.set(klayouts.by_name.scroll, tags()[1])
  kscroll.align(s, "end")
  awful.layout.arrange(s)
  gears.timer.start_new(0.5, function()
    local c0 = os.clock()
    gears.timer.start_new(secs, function()
      append(WM .. ".tsv", ("idle\tscroll_parked\tidle\t1\t%d\t%d\t"):format(
        math.floor(secs * 1e6), math.floor((os.clock() - c0) * 1e6)))
      done(tag_)
      return false
    end)
    return false
  end)
end

-- sampled run of each op: hook on for the whole batch (op + tail)
function B.profile(tag_, n, gap, ops)
  chain(ops or B.ORDER, function(name, nxt)
    B.prep()
    gears.timer.start_new(0.3, function()
      prof_start()
      run_op(name, n, 0, gap, "profile", 0, function()
        prof_dump(WM .. "-prof-" .. name .. ".txt")
        nxt()
      end)
      return false
    end)
  end, function() B.prep(); done(tag_) end)
end

-- the sampler over `secs` of idle: what the polling cells cost
function B.idle_profile(tag_, secs)
  prof_start()
  gears.timer.start_new(secs, function()
    prof_dump(WM .. "-prof-idle.txt")
    done(tag_)
    return false
  end)
end

-- ── key probe support ──────────────────────────────────────────────────────
-- arm the marker for `kinds`; "move" restores the moved client after each key
local function counts()
  local c = {}
  for i = 1, #tags() do c[i] = #tags()[i]:clients() end
  return table.concat(c, ",")
end

function B.arm(kinds)
  B.prep()
  -- a drifted desktop (a key that missed, a line vimado removed) shows here
  log("arm " .. table.concat(kinds, ",") .. ": clients per tag " .. counts())
  armed = { kinds = kinds }
  if kinds[1] == "move" then
    -- a client on line 2 that wasn't there at arm time is the one the key moved
    local home = setmetatable({}, { __mode = "k" })
    for _, c in ipairs(tags()[2]:clients()) do home[c] = true end
    armed.after = function()
      gears.timer.start_new(0.03, function()
        for _, c in ipairs(tags()[2]:clients()) do
          if not home[c] then
            suppress = true
            c:move_to_tag(tags()[1])
            tags()[1]:view_only()
            client.focus = c
          end
        end
        return false
      end)
    end
  end
end
function B.disarm() armed = nil; seen = {} end

-- ── felt scenarios (#505): keys timed to the last repaint ──────────────────
-- the shell injects each scenario's keys with bench-xprobe -S; armed on
-- "paint", every refresh pass that repainted sets the marker. profile: the
-- sampler runs over the scenario's keys, dumped on disarm
-- the line switches (#749) want open lines: felt_setup's folds are erased
-- while one is armed, and made again on disarm (the other scenarios keep them)
local function line_scenario(name) return name == "line" or name:find("^line%-") ~= nil end
local FOLD = { 2, 3 }
-- -P (#787): what an ink change costs, per part, in os.clock ms: every
-- ink.subscribe callback (named by its source line), ink.set as a whole,
-- wallpaper.set and the surface sets under it (compat.wallpaper). Wrapped
-- once at felt setup, summed per armed scenario, dumped on disarm to
-- inkprobe.tsv: phase, scenario, part, calls, ms. The sync part only: the
-- drawables those calls mark dirty repaint in awesome's C refresh after.
-- os.clock counts the GC steps that land in a part too: the busier the
-- pass, the more a big allocator (wallpaper render) is charged for them.
local INKPROBE = os.getenv("BENCH_INKPROBE") == "1"
local probe -- part -> { calls, s } while a scenario is armed
local function pack(...) return { n = select("#", ...), ... } end
local function timed(part, fn)
  return function(...)
    if not probe then return fn(...) end
    local t0 = os.clock()
    local r = pack(fn(...))
    local e = probe[part] or { 0, 0 }
    e[1], e[2] = e[1] + 1, e[2] + os.clock() - t0
    probe[part] = e
    return unpack(r, 1, r.n)
  end
end
local function inkprobe_wrap()
  local ink = require("vimado.ink")
  local subs
  for i = 1, math.huge do
    local name, v = debug.getupvalue(ink.subscribe, i)
    if not name then break end
    if name == "subscribers" then subs = v end
  end
  assert(subs, "inkprobe: vimado.ink has no subscribers upvalue")
  -- unsubscribe compares the caller's handle: map it to its wrapper, so a
  -- closed client's titlebar still comes off. Later subscribers stay unwrapped
  local wrapper = setmetatable({}, { __mode = "k" })
  for i, fn in ipairs(subs) do
    local info = debug.getinfo(fn, "S")
    subs[i] = timed(("sub %s:%d"):format(info.short_src:gsub("^.*/vimado/", "vimado/"), info.linedefined), fn)
    wrapper[fn] = subs[i]
  end
  local unsubscribe = ink.unsubscribe
  function ink.unsubscribe(fn) return unsubscribe(wrapper[fn] or fn) end
  ink.set = timed("ink.set", ink.set)
  local wp, compat = require("vimado.wallpaper"), require("vimado.compat")
  -- its parts: the surface's render and the corner stamp (upvalues of set)
  for i = 1, math.huge do
    local name, v = debug.getupvalue(wp.set, i)
    if not name then break end
    if name == "render" or name == "set_stamp" then debug.setupvalue(wp.set, i, timed("wallpaper " .. name, v)) end
  end
  wp.set = timed("wallpaper.set", wp.set)
  compat.wallpaper = timed("compat.wallpaper", compat.wallpaper)
  log(("inkprobe: %d subscribers wrapped"):format(#subs))
end

function B.felt_arm(name, profile, phase)
  if line_scenario(name) then require("vimado.liner").folds(screen.primary, "erase") end
  B.prep()
  -- the mat scenarios (#796): focus and resize the desk's floating GUI client
  -- (the inset). B.prep leaves a tiled one focused, and a resize takes only a
  -- floating client; the desk has one mat client per line
  if os.getenv("BENCH_SCENE") == "desk" and (name == "focus" or name == "resize") then
    for _, c in ipairs(tags()[1]:clients()) do
      if c.floating and c.class == "BenchGui" then client.focus = c; c:raise(); break end
    end
  end
  log("felt arm " .. name .. ": clients per tag " .. counts())
  armed = { kinds = { "paint" }, name = name, phase = phase or "warm" }
  if profile then prof_start(); armed.prof = name end
  if INKPROBE then probe = {} end
end
function B.felt_disarm()
  if armed and armed.prof then prof_dump(WM .. "-prof-felt_" .. armed.prof .. ".txt") end
  if probe and armed then
    for part, e in pairs(probe) do
      append("inkprobe.tsv", ("%s\t%s\t%s\t%d\t%.2f"):format(armed.phase, armed.name, part, e[1], e[2] * 1000))
    end
  end
  probe = nil
  local name = armed and armed.name
  B.disarm()
  if name and line_scenario(name) then
    require("vimado.liner").folds(screen.primary, "create", unpack(FOLD))
  end
end

-- lines 2 and 3 folded closed, so j / k from line 1 land on a closed fold
-- (vimado only; the gutter shows the fold row)
function B.felt_setup(tag_)
  local liner = require("vimado.liner")
  if INKPROBE and not B.inkprobed then inkprobe_wrap(); B.inkprobed = true end
  liner.folds(screen.primary, "create", unpack(FOLD))
  B.prep()
  gears.timer.start_new(0.5, function()
    log("felt setup: folds on lines 2-3, " .. #tags() .. " tags")
    done(tag_)
    return false
  end)
end

-- restart to usable: the time from awesome.restart() to the last repaint of
-- the new instance's start (no repaint for SETTLE s). The monotonic clock is
-- system-wide, so t0 survives the exec in a file
local RESTART = DIR .. "/restart.t0"
local SETTLE = 0.3
function B.restart(i)
  local f = assert(io.open(RESTART, "w"))
  f:write(now(), " ", i, "\n")
  f:close()
  -- after this call's D-Bus reply: an exec inside it leaves awesome-client
  -- waiting for one
  gears.timer.start_new(0.05, function() awesome.restart(); return false end)
end
do
  local f = io.open(RESTART)
  if f then
    -- a line, not read("n"): LuaJIT 2.1 wants "*n"
    local t0, i = (f:read("*l") or ""):match("^(%d+) (%d+)")
    f:close()
    t0, i = tonumber(t0), tonumber(i)
    os.remove(RESTART)
    local first, last
    awesome.connect_signal("refresh", function()
      if seen.paint then
        last = now()
        first = first or last
        seen.paint = nil
      end
    end)
    gears.timer.start_new(0.05, function()
      if not (last and now() - last > SETTLE * 1e6) then return true end
      append(WM .. ".tsv", ("felt\twarm\trestart#0:restart\t%d\t%d\t\t\t%d"):format(i, last - t0, first - t0))
      done("restart")
      return false
    end)
  end
end

-- ── desktop setup: `lines` lines of `per` clients each ──────────────────────
-- plain: xterms. desk (#749): per line, kittys (xterms without kitty) whose
-- shell sets a long program title once it runs (vimado names terminals from
-- it, #710), one xterm, and two GUI-class xterms (BenchGui: not a terminal,
-- so vimado's inset mat, #712) with long titles, the last one floating (#733)
-- and the line's last focus.
-- The client is told by its WM_CLASS instance bench-<k>, which no title
-- change touches
local DESK = os.getenv("BENCH_SCENE") == "desk"
local KITTY = os.getenv("BENCH_KITTY") == "1"
-- -X (#787): each line's tiled GUI client is a GTK3 window (bin/bench-gtk.py),
-- re-themed by the nested xsettingsd when vimado flips the slot
local GTK = os.getenv("BENCH_EXTERNAL") == "1"
-- -I (#787): line k gets INKS[k], so every line switch changes the ink
local INKS = os.getenv("BENCH_INKS") == "1"
  and { "red", "blue", "green", "magenta", "yellow", "cyan", "white", "black" } or nil
local TITLES = {
  "nvim ~/dev/vimado/vimado/modes/normal/float.lua",
  "htop --sort-key PERCENT_CPU",
  "ssh me@garden.example.org -t tmux new-session -A -s main",
  "~/dev/vimado/.claude/worktrees/perf-749-felt-line-switch",
  "git log --oneline --graph --decorate --all",
  "less /var/log/pacman.log",
  "python3 -m http.server 8000 --bind 127.0.0.1",
}
local GUI_TITLES = {
  "Window management latency: a very long document title - Bench Browser",
  "~/Pictures/screenshots/2026-12-23 desk layout with many windows.png - Bench Viewer",
}
local function desk_argv(k, per)
  local col = (k - 1) % per + 1
  local inst = "bench-" .. k
  if col > per - 2 then
    local title = GUI_TITLES[col - (per - 2)]
    if GTK and col == per - 1 then
      return { "python3", os.getenv("BENCH_SRC") .. "/bin/bench-gtk.py", inst, title }
    end
    return { "xterm", "-name", inst, "-class", "BenchGui", "-T", title, "-e", "sh" }
  end
  local title = TITLES[(k - 1) % #TITLES + 1]
  -- the program title comes after the client is managed: a title change, as
  -- kitty's shell integration makes one when a command starts
  local sh = ("sleep 1; printf '\\033]2;%%s\\007' '%s'; exec sh"):format(title)
  if col == per - 2 or not KITTY then
    return { "xterm", "-name", inst, "-T", inst, "-e", "sh", "-c", sh }
  end
  return { "kitty", "--name", inst, "--title", inst, "sh", "-c", sh }
end

function B.setup(tag_, lines, per)
  s = screen.primary
  local liner_ok, liner = pcall(require, "vimado.liner")
  if liner_ok and tags()[1].vimado_line then
    while #tags() < lines do liner.insert(s, #tags() + 1) end
  end
  assert(#tags() >= lines, "need " .. lines .. " tags, have " .. #tags())
  if INKS then
    assert(tags()[1].vimado_line, "-I needs vimado's lines (t.vimado_ink)")
    for i = 1, lines do tags()[i].vimado_ink = INKS[(i - 1) % #INKS + 1] end
  end
  local want, got, n, placed = lines * per, {}, 0, false
  local function argv(k)
    return DESK and desk_argv(k, per) or { "xterm", "-T", "bench-" .. k, "-e", "sh" }
  end
  -- a Wayland kitty (somewm) has no WM_CLASS instance: its first title, then
  -- the key kept on the client, since that title changes
  local function key(c)
    if c.bench_k then return c.bench_k end
    local pat = "^bench%-(%d+)$"
    local k = tonumber(((DESK and c.instance or c.name) or ""):match(pat) or (c.name or ""):match(pat))
    if k then c.bench_k = k end
    return k
  end
  local function put(k)
    local line = math.ceil(k / per)
    if line > 1 then got[k]:move_to_tag(tags()[line]) end
    if DESK and k % per == 0 then got[k].floating = true end
  end
  local on_manage, on_unmanage
  -- the desk's titles change a second after the shells start
  local settle = DESK and 3 or 0.5
  local function finish()
    if n < want then -- a client that died is starting again
      log(("setup: %d of %d clients, waiting"):format(n, want))
      return true
    end
    client.disconnect_signal(MANAGE, on_manage)
    client.disconnect_signal(UNMANAGE, on_unmanage)
    -- the desk: each line's last focus is its floating GUI client, so a line
    -- switch lands on (and leaves) it every start: otherwise focus history
    -- is down to manage order and the switches' cost flips per start (#749)
    if DESK then
      for line = 1, lines do
        tags()[line]:view_only()
        client.focus = got[line * per]
      end
    end
    B.prep()
    log("setup: " .. #tags() .. " tags, clients per tag " .. counts())
    done(tag_)
    return false
  end
  on_manage = function(c)
    local k = key(c)
    if not k then return end
    got[k], n = c, n + 1
    if placed then return put(k) end
    if n == want then
      placed = true
      gears.timer.delayed_call(function()
        for i = 1, want do put(i) end
        B.prep()
        gears.timer.start_new(settle, finish)
      end)
    end
  end
  -- a client that exits before setup is done (a loaded host's kitty can lose
  -- its child, #749) starts again, so the scene keeps lines x per clients
  local respawns = 0
  on_unmanage = function(c)
    local k = key(c)
    if not (k and got[k] == c) then return end
    got[k], n = nil, n - 1
    respawns = respawns + 1
    if respawns > want then return log("setup: too many clients exited; giving up") end
    log(("setup: bench-%d exited, starting it again"):format(k))
    awful.spawn(argv(k), false)
  end
  client.connect_signal(MANAGE, on_manage)
  client.connect_signal(UNMANAGE, on_unmanage)
  for k = 1, want do awful.spawn(argv(k), false) end
  -- a setup that hangs (a client that never maps) says how far it got
  gears.timer.start_new(10, function()
    if placed then return false end
    log(("setup: %d of %d clients managed"):format(n, want))
    return true
  end)
end

_G.bench = B
log("bench loaded in " .. WM)
return B
