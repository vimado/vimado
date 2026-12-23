-- normal mode's keytable (#190) fed through vimado/modal with fake commands
local modal = require("vimado.modal")
local normal = require("vimado.modes.normal")
local document = require("vimado.document")
local modehint = require("vimado.modehint")

-- feed keys into st, running the actions: "x" a key, { mods..., key } a chord
local function feeder(kt)
  local st = modal.start(kt, { name = "normal" })
  local feed = {}
  function feed.keys(...)
    local exited = false
    for _, k in ipairs({ ... }) do
      local mods, key = {}, k
      if type(k) == "table" then mods, key = { table.unpack(k, 1, #k - 1) }, k[#k] end
      local actions
      st, actions = modal.feed(st, mods, key, "press")
      for _, a in ipairs(actions) do
        if a.kind == "run" then st = modal.record(st, a.fn(a.ctx))
        elseif a.kind == "undo" then a.fn()
        elseif a.kind == "exit" then exited = true end
      end
      if not st.active then st = modal.start(kt, { name = "normal" }) end
    end
    return exited
  end
  function feed.state() return st end
  return feed
end

describe("normal mode keytable", function()
  local calls, cmd, f

  before_each(function()
    calls = {}
    cmd = setmetatable({}, { __index = function(_, name)
      return function(...) calls[#calls + 1] = { name, ... } end
    end })
    f = feeder(normal.keytable(cmd))
  end)
  local CW = { "Control", "w" }

  it("binds every document motion under its keys, counts passed on", function()
    f.keys("j", "3", "k", "5", "G", "g", "g", "h", "l", "0", "$", "w", "2", "b", "e", "}", "{", "*", "#")
    assert.are.same({
      { "motion", "j" }, { "motion", "k", 3 }, { "motion", "G", 5 }, { "motion", "gg" },
      { "motion", "h" }, { "motion", "l" }, { "motion", "0" }, { "motion", "$" },
      { "motion", "w" }, { "motion", "b", 2 }, { "motion", "e" }, { "motion", "}" },
      { "motion", "{" }, { "motion", "*" }, { "motion", "#" },
    }, calls)
  end)

  it("10j is a count, 0 alone is the first-client motion", function()
    f.keys("1", "0", "j", "0")
    assert.are.same({ { "motion", "j", 10 }, { "motion", "0" } }, calls)
  end)

  it("f / F read the class letter; ; and , repeat it, reversed for ,", function()
    f.keys("f", "x", "2", "F", "k", ";", ",")
    assert.are.same({ { "motion", "f", nil, "x" }, { "motion", "F", 2, "k" },
                      { "motion", "F", nil, "k" }, { "motion", "f", nil, "k" } }, calls)
  end)

  it("; before any find does nothing", function()
    f.keys(";", ",")
    assert.are.same({}, calls)
  end)

  it("gt / gT move between screens, {n}gt goes to screen n", function()
    f.keys("g", "t", "g", "T", "2", "g", "t")
    assert.are.same({ { "screen", 1 }, { "screen", -1 }, { "screen_to", 2 } }, calls)
  end)

  it("^O / ^I walk the jumplist, '' swaps with the last jump; ` is unbound (ADR 0016)", function()
    f.keys({ "Control", "o" }, "3", { "Control", "o" }, { "Control", "i" }, "'", "'", "`", "`")
    assert.are.same({ { "jump_back", 1 }, { "jump_back", 3 }, { "jump_forward", 1 },
                      { "jump_previous" } }, calls)
    assert.is_nil(normal.keytable(cmd)["`"])
  end)

  it("<C-w> holds the window commands", function()
    f.keys(CW, "h", CW, "L", CW, "w", CW, "c", CW, "o", CW, "x", CW, "X")
    f.keys(CW, ">", "3", CW, "<", CW, "+", CW, "-", CW, "]", CW, "[", CW, "=")
    f.keys(CW, "T", CW, "p", CW, "Return")
    assert.are.same({
      { "focus", "left", 1 }, { "swap", "right" }, { "cycle", 1 }, { "close" },
      { "maximize" }, { "swap_idx", 1 }, { "swap_idx", -1 },
      { "mwfact", 1 }, { "mwfact", -3 }, { "nmaster", 1 }, { "nmaster", -1 },
      { "ncol", 1 }, { "ncol", -1 }, { "reset" },
      { "client_to_screen" }, { "pointer" }, { "swap_master" },
    }, calls)
    -- one home each (ADR 0016): q (close), f (client mode), space (root), m (z);
    -- ^W f is the float layer's next floating client since #736, not the toggle
    local cw = normal.keytable(setmetatable({}, { __index = function() return function() end end }))["Control+w"]
    for _, k in ipairs({ "q", "space", "Shift+space", "m" }) do
      assert.is_nil(cw[k], k)
    end
    assert.equal("next floating client", cw.f.label)
  end)

  it("{n}^Ww goes to client n (vim's window n), a count reaches ^W j", function()
    f.keys("3", CW, "w", "2", CW, "j")
    assert.are.same({ { "window_n", 3 }, { "focus", "down", 2 } }, calls)
  end)

  it("Caps Lock doesn't break a Control chord: ^W arrives as Control+W", function()
    f.keys({ "Control", "W" }, "h")
    assert.are.same({ { "focus", "left", 1 } }, calls)
  end)

  it(": opens the palette, M media mode", function()
    f.keys(":", "M")
    assert.are.same({ { "palette" }, { "media" } }, calls)
  end)

  it("u undoes what a change returned", function()
    local undone = 0
    local kt = normal.keytable(cmd)
    kt.x = { function() return function() undone = undone + 1 end end, label = "test change" }
    local g = feeder(kt)
    g.keys("x", "x", "2", "u")
    assert.are.equal(2, undone)
  end)

  it("ZZ leaves the mode, ZQ opens the session dialog and leaves", function()
    assert.is_true(f.keys("Z", "Z"))
    assert.is_true(f.keys("Z", "Q"))
    assert.are.same({ { "session" } }, calls)
  end)

  -- #157's t… came back as the tag leader (#218, spec/modes_normal_tag_spec.lua)
  it("drops #157's s… and g<n>", function()
    f.keys("s", "g", "4")
    assert.are.same({}, calls)
  end)

  it("shows <C-w> as ^W while it is pending", function()
    f.keys(CW)
    assert.are.equal("^W", modal.pending(f.state()))
  end)

  it("labels every key and sub-state for the keyhint", function()
    local function check(kt, where)
      assert.is_string(kt.label, where)
      for _, item in ipairs(modal.help(kt)) do
        -- an operator's cancelling catch-all (#191) stays off the hint
        if item.key ~= ".*" or item.label then assert.is_string(item.label, where .. item.key) end
        local e = kt[item.key]
        if item.sub and e then check(e, where .. item.key) end
      end
    end
    check(normal.keytable(cmd), "")
  end)

  it("the keyhint shows f's class letter as {c} and * as *", function()
    local got = {}
    for _, l in ipairs(modehint.leaves(normal.keytable(cmd))) do got[table.concat(l.keys, " ")] = l.label end
    assert.are.equal("class initial", got["f {c}"])
    assert.are.equal("next of this class", got["*"])
    assert.are.equal("first line (n: line n)", got["g g"])
  end)

  -- #265: s{role}, s{a A I o O}{role}; each launch leaves the mode
  it("launches a role from s, placed when an insert key comes first", function()
    assert.is_true(f.keys("s", "w"))
    assert.is_true(f.keys("s", "o", "t"))
    assert.is_true(f.keys("s", "I", "p"))
    assert.are.same({ { "launch_role", "w", nil }, { "launch_role", "t", "o" }, { "launch_role", "p", "I" } }, calls)
  end)

  it("binds the user's launch letters under s and every insert key (#266)", function()
    local config = require("vimado.config")
    local saved = config.launch
    config.launch = { s = "steam.desktop", mail = false, web = "chromium.desktop" }
    local shared = {}
    local ok, kt = pcall(normal.keytable, cmd, shared)
    config.launch = saved
    assert(ok, kt)
    assert.is_nil(kt.s.m)
    assert.is_nil(kt.s.o.m)
    assert.are.equal("steam", kt.s.s.label)
    assert.are.equal("web", kt.s.w.label)
    assert.are.equal(6, #shared.launch.s)
  end)

  -- #287: ` then an entry's key toggles it and leaves the mode; no knob, no leader
  it("binds the scratch entries under `", function()
    assert.is_nil(normal.keytable(cmd)["`"])
    local config = require("vimado.config")
    local saved = config.scratch
    config.scratch = { term = { key = "t", cmd = "kitty" }, top = { key = "h", cmd = "kitty -e htop" } }
    local ok, kt = pcall(normal.keytable, cmd, {})
    config.scratch = saved
    assert(ok, kt)
    assert.are.equal("term", kt["`"].t.label)
    f = feeder(kt)
    assert.is_true(f.keys("`", "t"))
    assert.is_true(f.keys("`", "h"))
    assert.are.same({ { "scratch", "term" }, { "scratch", "top" } }, calls)
  end)

  it("keeps s's role leaves in shared.launch for the relabel", function()
    local shared = {}
    local kt = normal.keytable(cmd, shared)
    local want = { [kt.s.w] = true, [kt.s.a.w] = true, [kt.s.A.w] = true, [kt.s.I.w] = true,
                   [kt.s.o.w] = true, [kt.s.O.w] = true }
    assert.are.equal(6, #shared.launch.w)
    for _, e in ipairs(shared.launch.w) do assert.is_true(want[e]) end
    for _, e in ipairs(shared.launch.w) do e.label = "web: Firefox" end
    local got = {}
    for _, l in ipairs(modehint.leaves(kt)) do got[table.concat(l.keys, " ")] = l.label end
    assert.are.equal("web: Firefox", got["s w"])
    assert.are.equal("web: Firefox", got["s o w"])
    assert.are.equal("terminal", got["s t"])
  end)

  it("holds 0014's space leader in its homes (ADR 0016)", function()
    local exited = f.keys("space", { "Shift", "space" }, "Tab", "BackSpace", "Return",
      ">", "3", ">", "o", "t", "3", "t", "r", "t", "n", "g", "u",
      "Z", "b", "Z", "i", "Z", "s", "Z", "n", "Z", "w", "Z", "c", "Z", "h", "Z", "f", "Z", "R", "Z", { "Control", "q" }, "z")
    assert.is_false(exited)
    assert.are.same({ { "layout_cycle", 1 }, { "layout_cycle", -1 }, { "focus_back" }, { "tag_last" },
      { "terminal" }, { "move_to_tag", 3 }, { "send_new_line", 1 }, { "toggle_tag", 3 }, { "restore" },
      { "new_line" }, { "urgent" }, { "gutter" }, { "xkb_next" }, { "help" }, { "dismiss_all" },
      { "wallpaper_next" }, { "open_config" }, { "open_doc" }, { "fold_toggle" }, { "restart" }, { "quit" }, { "client_mode" } }, calls)
    -- the launcher leaves the mode
    assert.is_true(f.keys("r"))
  end)
end)

describe("normal parts", function()
  it("each part is a fragment module keys(cmd, shared), merged without clashes", function()
    local cmd = setmetatable({}, { __index = function() return function() end end })
    for _, part in ipairs(normal.PARTS) do
      assert.is_table(require(part).keys(cmd, {}), part)
    end
    assert.has_no.errors(function() normal.keytable(cmd) end)
  end)
end)

describe("normal.merge", function()
  local fn = function() end

  it("merges sub-states and keeps their labels", function()
    local out = normal.merge({ g = { label = "go", g = { fn, label = "a" } } }, { g = { t = { fn, label = "b" } } })
    assert.are.equal("a", out.g.g.label)
    assert.are.equal("b", out.g.t.label)
    assert.are.equal("go", out.g.label)
  end)

  it("concatenates patterns instead of overwriting them", function()
    local out = normal.merge({ patterns = { { "%*", fn } } }, { patterns = { { "%a", fn } } })
    assert.are.same({ "%*", "%a" }, { out.patterns[1][1], out.patterns[2][1] })
    local kt = normal.keytable(setmetatable({}, { __index = function() return fn end }))
    normal.merge(kt, { patterns = { { "%a", fn } } })
    assert.are.equal(2, #kt.patterns)
  end)

  it("raises on a key bound twice, naming its path", function()
    assert.has_error(function() normal.merge({ x = { fn } }, { x = { fn } }) end, "normal: key x bound twice")
    assert.has_error(function() normal.merge({ g = { t = fn } }, { g = { t = { fn } } }) end, "normal: key gt bound twice")
    assert.has_error(function() normal.merge({ d = { fn } }, { d = { w = fn } }) end, "normal: key d bound twice")
    assert.has_error(function() normal.merge({ g = { label = "go" } }, { g = { label = "goto" } }) end,
      "normal: glabel set twice (go, goto)")
  end)

  it("lets an explicit override win", function()
    local other = function() end
    assert.are.equal(other, normal.merge({ x = fn }, { x = other }, true).x)
  end)
end)

describe("normal.motion_keys", function()
  local function run(kt, ...)
    local st = modal.start(kt)
    for _, k in ipairs({ ... }) do
      local actions
      st, actions = modal.feed(st, {}, k, "press")
      for _, a in ipairs(actions) do if a.kind == "run" then a.fn(a.ctx) end end
    end
  end

  it("hands any handler the motion's name, count and argument; ; and , too", function()
    local got = {}
    local d = normal.motion_keys(function(n, c, arg) got[#got + 1] = { n, c, arg } end, {})
    run({ d = d }, "3", "d", "w", "d", "f", "x", "d", ";", "d", ",", "d", "g", "g")
    assert.are.same({ { "w", 3 }, { "f", nil, "x" }, { "f", nil, "x" }, { "F", nil, "x" }, { "gg" } }, got)
  end)

  it("shares the last find between fragments (normal's f, an operator's d;)", function()
    local shared, got = {}, {}
    local kt = normal.motion_keys(function() end, shared)
    kt.d = normal.motion_keys(function(n, c, arg) got[#got + 1] = { n, c, arg } end, shared)
    run(kt, "f", "k", "d", ";")
    assert.are.same({ { "f", nil, "k" } }, got)
  end)

  it("labels the sub-states on the way: g is go", function()
    assert.are.equal("go", normal.motion_keys(function() end).g.label)
  end)

  it("covers document.motions and the ARGS repeats", function()
    local kt = normal.motion_keys(function() end)
    for name in pairs(document.motions) do
      local t = kt
      for i = 1, #name - 1 do t = t and t[name:sub(i, i)] end
      local last = name:sub(-1)
      local found = t and t[last] ~= nil
      for _, p in ipairs(t and t.patterns or {}) do found = found or p[1] == "%" .. last end
      assert.is_true(found, name)
    end
    for key in pairs(normal.ARGS) do assert.is_table(kt[key], key) end
  end)
end)

describe("normal.object_keys", function()
  it("binds iw aw ip ap ic, counted, labelled", function()
    local got = {}
    local kt = normal.object_keys(function(n, c) got[#got + 1] = { n, c } end)
    local st = modal.start({ d = kt })
    for _, k in ipairs({ "d", "i", "w", "2", "d", "a", "p", "d", "i", "c", "d", "i", "p", "d", "a", "w" }) do
      local actions
      st, actions = modal.feed(st, {}, k, "press")
      for _, a in ipairs(actions) do if a.kind == "run" then a.fn(a.ctx) end end
    end
    assert.are.same({ { "iw" }, { "ap", 2 }, { "ic" }, { "ip" }, { "aw" } }, got)
    assert.are.equal("inner", kt.i.label)
    assert.are.equal("around", kt.a.label)
  end)

  it("names only objects document.object knows", function()
    local doc = { lines = { { words = { { id = 1, class = "x" } } } } }
    for prefix, objs in pairs(normal.OBJECTS) do
      for ch in pairs(objs) do
        if ch ~= "label" then
          assert.has_no.errors(function() document.object(doc, { line = 1, word = 1 }, prefix .. ch) end)
        end
      end
    end
  end)
end)

describe("normal mode marks (#164)", function()
  local calls, f
  before_each(function()
    calls = {}
    local cmd = setmetatable({}, { __index = function(_, name)
      return function(...) calls[#calls + 1] = { name, ... } end
    end })
    f = feeder(normal.keytable(cmd))
  end)

  it("m{a} sets, '{a} jumps", function()
    f.keys("m", "a", "'", "b")
    assert.are.same({ { "mark_set", "a" }, { "mark_jump", "b" } }, calls)
  end)

  it("keeps '' as the jumplist's previous position", function()
    f.keys("'", "'")
    assert.are.same({ { "jump_previous" } }, calls)
  end)

  it("ignores a non-letter after m / '", function()
    f.keys("m", "1", "'", "2")
    assert.are.same({}, calls)
  end)
end)

describe("normal mode search (#193)", function()
  local calls, f
  before_each(function()
    calls = {}
    local cmd = setmetatable({}, { __index = function(_, name)
      return function(...) calls[#calls + 1] = { name, ... } end
    end })
    cmd.motion = function(...) calls[#calls + 1] = { "motion", ... } end
    f = feeder(normal.keytable(cmd))
  end)

  it("/ asks cmd.search, whose query n and N then repeat", function()
    f.keys("n")
    assert.are.same({}, calls)
    f.keys("/")
    assert.are.equal("search", calls[1][1])
    calls[1][2]("term") -- the palette's pick remembers the query
    calls = {}
    f.keys("n", "N", "2", "n")
    assert.are.same({ { "motion", "n", nil, "term" }, { "motion", "N", nil, "term" },
      { "motion", "n", 2, "term" } }, calls)
  end)
end)
