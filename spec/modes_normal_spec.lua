-- normal mode's keytable (#190) fed through vimado/modal with fake commands
local modal = require("vimado.modal")
local normal = require("vimado.modes.normal")
local document = require("vimado.document")

describe("normal mode keytable", function()
  local calls, cmd, st

  before_each(function()
    calls = {}
    cmd = setmetatable({}, { __index = function(_, name)
      return function(...) calls[#calls + 1] = { name, ... } end
    end })
    st = modal.start(normal.keytable(cmd), { name = "normal" })
  end)

  -- type keys ("3", "g", "Control+w" as { "Control" }, "w"), run the
  -- actions; -> the exit flag. A table { mods..., key } is a chord.
  local function keys(...)
    local exited = false
    for _, k in ipairs({ ... }) do
      local mods, key = {}, k
      if type(k) == "table" then mods, key = { table.unpack(k, 1, #k - 1) }, k[#k] end
      local actions
      st, actions = modal.feed(st, mods, key, "press")
      for _, a in ipairs(actions) do
        if a.kind == "run" then a.fn(a.ctx) elseif a.kind == "exit" then exited = true end
      end
    end
    return exited
  end
  local CW = { "Control", "w" }

  it("binds every document motion under its keys, counts passed on", function()
    keys("j", "3", "k", "5", "G", "g", "g", "h", "l", "0", "$", "w", "2", "b", "e", "}", "{", "*", "#")
    assert.are.same({
      { "motion", "j" }, { "motion", "k", 3 }, { "motion", "G", 5 }, { "motion", "gg" },
      { "motion", "h" }, { "motion", "l" }, { "motion", "0" }, { "motion", "$" },
      { "motion", "w" }, { "motion", "b", 2 }, { "motion", "e" }, { "motion", "}" },
      { "motion", "{" }, { "motion", "*" }, { "motion", "#" },
    }, calls)
  end)

  it("covers document.motions exactly: a new motion gets a key", function()
    local kt, seen = normal.keytable(cmd), {}
    for name in pairs(document.motions) do
      local t = kt
      for i = 1, #name - 1 do t = t and t[name:sub(i, i)] end
      local last = name:sub(-1)
      local found = t and t[last] ~= nil
      for _, p in ipairs(t and t.patterns or {}) do found = found or p[1] == "%" .. last end
      seen[name] = found
    end
    for name in pairs(document.motions) do assert.is_true(seen[name], name) end
  end)

  it("10j is a count, 0 alone is the first-client motion", function()
    keys("1", "0", "j", "0")
    assert.are.same({ { "motion", "j", 10 }, { "motion", "0" } }, calls)
  end)

  it("f / F read the class letter; ; and , repeat it, reversed for ,", function()
    keys("f", "x", "2", "F", "k", ";", ",")
    assert.are.same({ { "motion", "f", nil, "x" }, { "motion", "F", 2, "k" },
                      { "motion", "F", nil, "k" }, { "motion", "f", nil, "k" } }, calls)
  end)

  it("; before any find does nothing", function()
    keys(";", ",")
    assert.are.same({}, calls)
  end)

  it("gt / gT move between screens, {n}gt goes to screen n", function()
    keys("g", "t", "g", "T", "2", "g", "t")
    assert.are.same({ { "screen", 1 }, { "screen", -1 }, { "screen_to", 2 } }, calls)
  end)

  it("<C-o> / <C-i> walk the jumplist, '' swaps with the last jump", function()
    keys({ "Control", "o" }, "3", { "Control", "o" }, { "Control", "i" }, "'", "'")
    assert.are.same({ { "jump_back", 1 }, { "jump_back", 3 }, { "jump_forward", 1 }, { "jump_previous" } }, calls)
  end)

  it("<C-w> holds the window commands", function()
    keys(CW, "h", CW, "3", "j")
    keys(CW, "L", CW, "w", CW, "q", CW, "c", CW, "o", CW, "f")
    keys(CW, ">", "3", CW, "<", CW, "+", CW, "-", CW, "]", CW, "[", CW, "=")
    keys(CW, "space", CW, " ")
    assert.are.same({
      { "focus", "left", 1 }, { "motion", "j", 3 },
      { "swap", "right" }, { "cycle", 1 }, { "close" }, { "close" }, { "maximize" }, { "float" },
      { "mwfact", 1 }, { "mwfact", -3 }, { "nmaster", 1 }, { "nmaster", -1 },
      { "ncol", 1 }, { "ncol", -1 }, { "reset" },
      { "layout", 1 }, { "layout", 1 },
    }, { table.unpack(calls, 1, 17) })
  end)

  it("<C-w> S-space, T and p", function()
    keys(CW, { "Shift", "space" }, CW, { "Shift", " " }, CW, "T", CW, "p")
    assert.are.same({ { "layout", -1 }, { "layout", -1 }, { "client_to_screen" }, { "pointer" } }, calls)
  end)

  it("3<C-w>j: the count at the root reaches the window command", function()
    keys("3", CW, "j")
    assert.are.same({ { "focus", "down", 3 } }, calls)
  end)

  it(": opens the palette, M media mode", function()
    keys(":", "M")
    assert.are.same({ { "palette" }, { "media" } }, calls)
  end)

  it("ZZ leaves the mode, ZQ opens the session dialog and leaves", function()
    assert.is_true(keys("Z", "Z"))
    st = modal.start(normal.keytable(cmd), { name = "normal" })
    assert.is_true(keys("Z", "Q"))
    assert.are.same({ { "session" } }, calls)
  end)

  it("drops #157's keys: t…, s…, dd, g<n>, /, o, P", function()
    keys("t", "s", "d", "d", "g", "4", "/", "o", "P")
    assert.are.same({}, calls)
  end)

  it("shows <C-w> as ^W while it is pending", function()
    keys(CW)
    assert.are.equal("^W", modal.pending(st))
  end)

  it("labels every key for the keyhint", function()
    local function check(kt, where)
      for _, item in ipairs(modal.help(kt)) do
        local e = kt[item.key]
        assert.is_string(item.label, where .. item.key)
        if item.sub and e then check(e, where .. item.key) end
      end
    end
    check(normal.keytable(cmd), "")
  end)
end)

describe("normal.motion_keys", function()
  it("hands any handler the motion's name, count and argument", function()
    local got = {}
    local kt = normal.motion_keys(function(...) got[#got + 1] = { ... } end)
    local st = modal.start({ d = kt })
    local function feed(k)
      local actions
      st, actions = modal.feed(st, {}, k, "press")
      for _, a in ipairs(actions) do if a.kind == "run" then a.fn(a.ctx) end end
    end
    for _, k in ipairs({ "3", "d", "w", "d", "f", "x", "d", "g", "g" }) do feed(k) end
    assert.are.same({ { "w", 3 }, { "f", nil, "x" }, { "gg" } }, got)
  end)

  it("merge keeps sub-states and replaces actions", function()
    local fn = function() end
    local out = normal.merge({ g = { g = { fn, label = "a" } } }, { g = { t = { fn, label = "b" } } })
    assert.are.equal("a", out.g.g.label)
    assert.are.equal("b", out.g.t.label)
  end)
end)
