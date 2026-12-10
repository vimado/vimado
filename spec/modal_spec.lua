local modal = require("vimado.modal")

-- press each key (a string of one-character keys or a list), collecting actions
local function keys(st, seq, mods)
  local all = {}
  if type(seq) == "string" then
    local t = {}
    for c in seq:gmatch(".") do t[#t + 1] = c end
    seq = t
  end
  for _, k in ipairs(seq) do
    local acts
    st, acts = modal.feed(st, mods or {}, k, "press")
    for _, a in ipairs(acts) do all[#all + 1] = a end
  end
  return st, all
end

local function kinds(acts)
  local out = {}
  for i, a in ipairs(acts) do out[i] = a.kind end
  return out
end

local function f() end
local function g() end

describe("modal", function()
  describe("keyname", function()
    it("keeps a plain key and drops Shift on one-character keysyms", function()
      assert.are.equal("g", modal.keyname({}, "g"))
      assert.are.equal("G", modal.keyname({ "Shift" }, "G"))
      -- space by character or keysym is "space", and Shift stays on it
      assert.are.equal("space", modal.keyname({}, " "))
      assert.are.equal("Shift+space", modal.keyname({ "Shift" }, " "))
      -- a Control chord is case-blind (Caps Lock): ^W either way
      assert.are.equal("Control+w", modal.keyname({ "Control" }, "W"))
      assert.are.equal("Control+w", modal.keyname({ "Control", "Lock" }, "W"))
      assert.are.equal("W", modal.keyname({ "Lock" }, "W"))
    end)
    it("prefixes chords in a fixed order and ignores Lock and NumLock", function()
      assert.are.equal("Control+Mod4+i", modal.keyname({ "Mod4", "Lock", "Control", "Mod2" }, "i"))
      assert.are.equal("Shift+Return", modal.keyname({ "Shift" }, "Return"))
    end)
  end)

  describe("start", function()
    it("starts active at the root with nothing pending", function()
      local kt = { label = "normal" }
      local st = modal.start(kt, { name = "normal" })
      assert.is_true(st.active)
      assert.are.equal("normal", st.name)
      assert.are.equal(kt, st.table)
      assert.are.equal("normal", st.label)
      assert.are.same({}, st.path)
      assert.is_nil(st.count)
      assert.are.equal("", modal.pending(st))
    end)
    it("fails fast on a bad keytable", function()
      assert.has_error(function() modal.start(nil) end, "modal: keytable must be a table")
      assert.has_error(function() modal.start({ x = 1 }) end,
        "modal: root.x: expected a function or a table, got number")
      assert.has_error(function() modal.start({ g = { y = "no" } }) end,
        "modal: root.g.y: expected a function or a table, got string")
      assert.has_error(function() modal.start({ patterns = { { "[", f } } }) end,
        "modal: root.patterns[1]: bad pattern [")
      assert.has_error(function() modal.start({ timeout = -1 }) end,
        "modal: root: timeout must be a positive number")
      assert.has_error(function() modal.start({ k = { release = { x = f } } }) end,
        "modal: root.k.release: a release can't open a sub-state")
      assert.has_error(function() modal.start({}, { timeout = 0 }) end,
        "modal: opts.timeout must be a positive number")
    end)
    it("accepts a sub-state that points back up", function()
      local kt = { x = f }
      kt.r = { r = kt }
      assert.has_no.errors(function() modal.start(kt) end)
    end)
  end)

  describe("actions", function()
    it("emits a run with its context and stays in the mode at the root", function()
      local st0 = modal.start({ x = f })
      local st, acts = keys(st0, "x")
      assert.are.same({ "run" }, kinds(acts))
      assert.are.equal(f, acts[1].fn)
      assert.are.same({ key = "x", keys = { "x" }, captures = {} }, acts[1].ctx)
      assert.is_true(st.active)
      assert.are_not.equal(st0, st)
    end)
    it("does not change the state it was given", function()
      local st0 = modal.start({ g = { g = f } })
      keys(st0, "g")
      assert.are.same({}, st0.path)
    end)
    it("ignores an unbound key at the root, and a bare modifier", function()
      local st, acts = keys(modal.start({ x = f }), { "q", "Shift_L" })
      assert.are.same({}, acts)
      assert.is_true(st.active)
    end)
    it("rejects a feed after the mode exited, and an unknown event", function()
      local st = keys(modal.start({ q = { f, exit = true } }), "q")
      assert.has_error(function() modal.feed(st, {}, "x", "press") end, "modal: the mode has exited")
      assert.has_error(function() modal.feed(modal.start({}), {}, "x", "hold") end,
        "modal: unknown event hold")
    end)
    it("binds chords by keyname", function()
      local _, acts = keys(modal.start({ ["Control+i"] = f }), { "i" }, { "Control" })
      assert.are.equal(f, acts[1].fn)
    end)
  end)

  describe("sub-states", function()
    it("enters a nested table, shows its label, and returns to the root after an action", function()
      local kt = { g = { label = "go", g = f } }
      local st = keys(modal.start(kt), "g")
      assert.are.same({ "g" }, st.path)
      assert.are.equal("go", st.label)
      assert.are.equal("g", modal.pending(st))
      local acts
      st, acts = keys(st, "g")
      assert.are.same({ "g", "g" }, acts[1].ctx.keys)
      assert.are.equal(kt, st.table)
      assert.are.same({}, st.path)
    end)
    it("nests more than one level", function()
      local _, acts = keys(modal.start({ a = { b = { c = f } } }), "abc")
      assert.are.same({ "a", "b", "c" }, acts[1].ctx.keys)
    end)
  end)

  describe("patterns", function()
    local kt = { g = { patterns = { { "%d", f, label = "tag n" }, { "(%a)(%a)", g } } } }
    it("match the whole key in order and pass the captures", function()
      local _, acts = keys(modal.start(kt), "g3")
      assert.are.equal(f, acts[1].fn)
      assert.are.same({ "3" }, acts[1].ctx.captures)
      assert.are.equal("tag n", acts[1].ctx.label)
      _, acts = keys(modal.start(kt), { "g", "Up" })
      assert.are.equal(g, acts[1].fn)
      assert.are.same({ "U", "p" }, acts[1].ctx.captures)
    end)
    it("are anchored", function()
      local _, acts = keys(modal.start({ patterns = { { "%a", f } } }), { "Return" })
      assert.are.same({}, acts)
    end)
    it("lose to an exact key", function()
      local _, acts = keys(modal.start({ x = g, patterns = { { "%a", f } } }), "x")
      assert.are.equal(g, acts[1].fn)
    end)
    it("may lead to a sub-state", function()
      local _, acts = keys(modal.start({ patterns = { { "%a", { y = f } } } }), "my")
      assert.are.equal(f, acts[1].fn)
    end)
  end)

  describe("the * fallback", function()
    it("catches any other key in its table and gets the key", function()
      local _, acts = keys(modal.start({ m = { ["*"] = f, a = g } }), "mz")
      assert.are.equal(f, acts[1].fn)
      assert.are.equal("z", acts[1].ctx.key)
      assert.are.same({ "z" }, acts[1].ctx.captures)
    end)
    it("comes after the patterns", function()
      local _, acts = keys(modal.start({ ["*"] = f, patterns = { { "%a", g } } }), "q")
      assert.are.equal(g, acts[1].fn)
    end)
  end)

  describe("the parent fallback", function()
    it("drops an unknown key to the parent and replays it there", function()
      local _, acts = keys(modal.start({ j = f, g = { g = g } }), "gj")
      assert.are.same({ "run" }, kinds(acts))
      assert.are.equal(f, acts[1].fn)
      assert.are.same({ "j" }, acts[1].ctx.keys)
    end)
    it("climbs more than one level and may open a sibling sub-state", function()
      local kt = { a = { b = { c = f } }, t = { x = g } }
      local st, acts = keys(modal.start(kt), "abt")
      assert.are.same({}, acts)
      assert.are.same({ "t" }, st.path)
      _, acts = keys(st, "x")
      assert.are.equal(g, acts[1].fn)
    end)
    it("ends at the root when nobody binds the key", function()
      local st, acts = keys(modal.start({ g = { g = f } }), "gq")
      assert.are.same({}, acts)
      assert.are.same({}, st.path)
      assert.is_true(st.active)
    end)
  end)

  describe("exit, noexit and single_shot", function()
    it("exit leaves the mode after the action", function()
      local st, acts = keys(modal.start({ Z = { Z = { f, exit = true } } }), "ZZ")
      assert.are.same({ "run", "exit" }, kinds(acts))
      assert.is_false(st.active)
      assert.is_nil(st.timeout)
    end)
    it("single_shot leaves after any action in the table or below", function()
      local kt = { single_shot = true, x = f, s = { y = f } }
      local st, acts = keys(modal.start(kt), "x")
      assert.are.same({ "run", "exit" }, kinds(acts))
      st, acts = keys(modal.start(kt), "sy")
      assert.are.same({ "run", "exit" }, kinds(acts))
      assert.is_false(st.active)
    end)
    it("single_shot on a sub-table leaves only from there", function()
      local kt = { x = f, s = { single_shot = true, y = f } }
      local st = keys(modal.start(kt), "x")
      assert.is_true(st.active)
      st = keys(st, "sy")
      assert.is_false(st.active)
    end)
    it("a single_shot mode also leaves on an unbound key", function()
      local st, acts = keys(modal.start({ x = f }, { single_shot = true }), "q")
      assert.are.same({ "exit" }, kinds(acts))
      assert.is_false(st.active)
    end)
    it("noexit keeps a single_shot mode open", function()
      local st, acts = keys(modal.start({ x = { f, noexit = true } }, { single_shot = true }), "x")
      assert.are.same({ "run" }, kinds(acts))
      assert.is_true(st.active)
    end)
  end)

  describe("press and release", function()
    it("runs the press now and the release on the same key's release", function()
      local kt = { s = { k = { press = f, release = g } } }
      local st, acts = keys(modal.start(kt), "sk")
      assert.are.equal(f, acts[1].fn)
      assert.are.same({}, st.path) -- back at the root, the release still finds g
      st, acts = modal.feed(st, {}, "k", "release")
      assert.are.equal(g, acts[1].fn)
      _, acts = modal.feed(st, {}, "k", "release")
      assert.are.same({}, acts)
    end)
    it("ignores releases nobody bound", function()
      local _, acts = modal.feed(modal.start({ x = f }), {}, "x", "release")
      assert.are.same({}, acts)
    end)
    it("may bind only a release", function()
      local st, acts = keys(modal.start({ x = { release = g } }), "x")
      assert.are.same({}, acts)
      _, acts = modal.feed(st, {}, "x", "release")
      assert.are.equal(g, acts[1].fn)
    end)
  end)

  describe("the count prefix", function()
    local kt = { j = f, G = g, ["0"] = g, d = { d = f } }
    it("collects digits at the root and hands the count to the action", function()
      local st = keys(modal.start(kt), "12")
      assert.are.equal(12, st.count)
      assert.are.equal("12", modal.pending(st))
      local acts
      st, acts = keys(st, "j")
      assert.are.equal(12, acts[1].ctx.count)
      assert.is_nil(st.count)
    end)
    it("leaves count nil when none was typed, so G and 3G can differ", function()
      local _, acts = keys(modal.start(kt), "G")
      assert.is_nil(acts[1].ctx.count)
    end)
    it("treats a bound 0 as a key until a count has started", function()
      local _, acts = keys(modal.start(kt), "0")
      assert.are.equal(g, acts[1].fn)
      local st = keys(modal.start(kt), "10")
      assert.are.equal(10, st.count)
    end)
    it("carries through a sub-state", function()
      local st = keys(modal.start(kt), "3d")
      assert.are.equal("3d", modal.pending(st))
      local _, acts = keys(st, "d")
      assert.are.equal(3, acts[1].ctx.count)
    end)
    it("loses to a digit binding at the root and in a sub-state", function()
      local _, acts = keys(modal.start({ ["5"] = f }), "5")
      assert.are.equal(f, acts[1].fn)
      _, acts = keys(modal.start({ g = { patterns = { { "%d", g } } } }), "g5")
      assert.are.equal(g, acts[1].fn)
      assert.is_nil(acts[1].ctx.count)
    end)
    it("clamps at MAX_COUNT", function()
      local st = keys(modal.start(kt), "99999")
      assert.are.equal(modal.MAX_COUNT, st.count)
    end)
    it("is dropped by an unbound key", function()
      local st = keys(modal.start(kt), "3q")
      assert.is_nil(st.count)
    end)
  end)

  describe("the undo stack", function()
    local kt = { x = f, u = { modal.undo, label = "undo" } }
    it("records a function an action returns, and ignores anything else", function()
      local st = modal.start(kt)
      st = modal.record(st, g)
      st = modal.record(st, true)
      st = modal.record(st, nil)
      assert.are.same({ g }, st.undo)
    end)
    it("pops the newest undo first, count times at most", function()
      local u1, u2, u3 = function() end, function() end, function() end
      local st = modal.record(modal.record(modal.record(modal.start(kt), u1), u2), u3)
      local acts
      st, acts = keys(st, "u")
      assert.are.same({ "undo" }, kinds(acts))
      assert.are.equal(u3, acts[1].fn)
      st, acts = keys(st, "5u")
      assert.are.same({ u2, u1 }, { acts[1].fn, acts[2].fn })
      st, acts = keys(st, "u")
      assert.are.same({}, acts)
      assert.are.same({}, st.undo)
    end)
    it("keeps UNDO_DEPTH entries", function()
      local st = modal.start(kt)
      for _ = 1, modal.UNDO_DEPTH + 5 do st = modal.record(st, function() end) end
      assert.are.equal(modal.UNDO_DEPTH, #st.undo)
    end)
    it("carries over into the next run", function()
      local st = modal.record(modal.start(kt), g)
      local _, acts = keys(modal.start(kt, { undo = st.undo }), "u")
      assert.are.equal(g, acts[1].fn)
    end)
  end)

  describe("the timeout and Escape", function()
    it("is data: the innermost table's timeout, else the mode's", function()
      local kt = { g = { timeout = 1, g = f }, z = { z = f } }
      local st = modal.start(kt, { timeout = 5 })
      assert.are.equal(5, st.timeout)
      assert.are.equal(1, keys(st, "g").timeout)
      assert.are.equal(5, keys(st, "z").timeout)
      assert.is_nil(modal.start(kt).timeout)
    end)
    it("cancel drops the pending keys and count first, then exits", function()
      local st = keys(modal.start({ g = { g = f } }), "3g")
      local acts
      st, acts = modal.cancel(st)
      assert.are.same({}, acts)
      assert.are.equal("", modal.pending(st))
      assert.is_true(st.active)
      st, acts = modal.cancel(st)
      assert.are.same({ "exit" }, kinds(acts))
      assert.is_false(st.active)
      assert.has_error(function() modal.cancel(st) end, "modal: the mode has exited")
    end)
    it("Escape cancels like the timeout, even past a * fallback", function()
      local st, acts = keys(modal.start({ m = { ["*"] = f } }), { "m", "Escape" })
      assert.are.same({}, acts)
      assert.are.same({}, st.path)
      st, acts = keys(st, { "Escape" })
      assert.are.same({ "exit" }, kinds(acts))
    end)
    it("Escape bound in the current table runs instead", function()
      local _, acts = keys(modal.start({ Escape = f }), { "Escape" })
      assert.are.same({ "run" }, kinds(acts))
    end)
  end)

  describe("review fixes (#173)", function()
    it("a * fallback or a broad pattern doesn't swallow a bare modifier", function()
      local st, acts = keys(modal.start({ m = { ["*"] = f } }), { "m", "Shift_L" })
      assert.are.same({}, acts)
      assert.are.same({ "m" }, st.path)
      st, acts = keys(modal.start({ patterns = { { ".+", f } } }), { "Control_L" })
      assert.are.same({}, acts)
    end)
    it("a modifier bound exactly in the current table still runs", function()
      local _, acts = keys(modal.start({ Super_L = f }), { "Super_L" })
      assert.are.equal(f, acts[1].fn)
    end)
    it("a modifier pressed under another modifier keeps the count, the prefix and the mode", function()
      local st = keys(modal.start({ g = { g = f } }), "3g")
      local acts
      st, acts = modal.feed(st, { "Control" }, "Shift_L", "press")
      assert.are.same({}, acts)
      assert.are.equal("3g", modal.pending(st))
      st, acts = modal.feed(modal.start({ x = f }, { single_shot = true }), { "Control" }, "Shift_L", "press")
      assert.are.same({}, acts)
      assert.is_true(st.active)
    end)
    it("matches a release by the bare key when the modifier lifted first", function()
      local st = modal.feed(modal.start({ ["Control+x"] = { press = f, release = g } }), { "Control" }, "x", "press")
      local acts
      st, acts = modal.feed(st, {}, "x", "release")
      assert.are.equal(g, acts[1].fn)
      assert.are.same({}, st.held)
      st = modal.feed(modal.start({ G = { press = f, release = g } }), { "Shift" }, "G", "press")
      _, acts = modal.feed(st, {}, "g", "release")
      assert.are.equal(g, acts[1].fn)
    end)
    it("rejects a pattern with its own anchors, and a non-table item", function()
      assert.has_error(function() modal.start({ patterns = { { "^x", f } } }) end,
        "modal: root.patterns[1]: bad pattern ^x")
      assert.has_error(function() modal.start({ patterns = { { "x$", f } } }) end,
        "modal: root.patterns[1]: bad pattern x$")
      assert.has_no.errors(function() modal.start({ patterns = { { "%$", f } } }) end)
      assert.has_error(function() modal.start({ patterns = { "%d" } }) end,
        "modal: root.patterns[1]: expected { pattern, entry }")
    end)
    it("counts characters, not bytes, when dropping Shift", function()
      assert.are.equal("É", modal.keyname({ "Shift" }, "É"))
      assert.are.equal("Shift+ISO_Left_Tab", modal.keyname({ "Shift" }, "ISO_Left_Tab"))
    end)
    it("Shift+Escape cancels like Escape", function()
      local st, acts = modal.feed(modal.start({}), { "Shift" }, "Escape", "press")
      assert.are.same({ "exit" }, kinds(acts))
      assert.is_false(st.active)
    end)
    it("Escape in a sub-state clears it even when the root binds Escape", function()
      local st, acts = keys(modal.start({ Escape = f, g = { g = g } }), { "g", "Escape" })
      assert.are.same({}, acts)
      assert.are.same({}, st.path)
      _, acts = keys(st, { "Escape" })
      assert.are.equal(f, acts[1].fn)
    end)
    it("builds counts only at the root: d3d is not 3dd", function()
      local st, acts = keys(modal.start({ d = { d = f } }), "d3d")
      assert.are.same({}, acts)
      assert.are.same({ "d" }, st.path)
      assert.are.equal(3, st.count)
    end)
    it("keeps a pattern item's label on a spec or sub-table entry", function()
      local kt = { patterns = { { "%d", { f }, label = "tag n" }, { "m", { y = f }, label = "mark" } } }
      local _, acts = keys(modal.start(kt), "4")
      assert.are.equal("tag n", acts[1].ctx.label)
      assert.are.same({ { key = "%d", label = "tag n", sub = false }, { key = "m", label = "mark", sub = true } },
        modal.help(kt))
    end)
  end)

  describe("help", function()
    it("lists keys sorted with labels and sub-states, then patterns in order", function()
      local kt = {
        label = "normal", timeout = 2,
        x = { f, label = "close" },
        g = { label = "go", g = f },
        k = { press = { f, label = "hold" } },
        a = f,
        patterns = { { "%d", f, label = "tag n" }, { "m%a", { y = f, label = "mark" } } },
      }
      assert.are.same({
        { key = "a", sub = false },
        { key = "g", label = "go", sub = true },
        { key = "k", label = "hold", sub = false },
        { key = "x", label = "close", sub = false },
        { key = "%d", label = "tag n", sub = false },
        { key = "m%a", label = "mark", sub = true },
      }, modal.help(kt))
    end)

    it("leaves an entry's global out: vimado/mcp/modalstate adds the installed combo", function()
      local kt = { j = { f, label = "focus next", global = "mod+j", group = "client" }, k = f }
      assert.are.same({
        { key = "j", label = "focus next", sub = false },
        { key = "k", sub = false },
      }, modal.help(kt))
    end)
  end)

  describe("global-key fields (ADR 0014)", function()
    it("accepts global, group, description and client of the right types", function()
      assert.has_no.errors(function()
        modal.start({ c = { f, global = "mod+shift+c", group = "client", description = "close", client = true } })
      end)
    end)

    it("rejects a wrongly typed field, naming it", function()
      assert.has_error(function() modal.start({ j = { f, global = 1 } }) end,
        "modal: root.j: global must be a string")
      assert.has_error(function() modal.start({ g = { j = { f, client = "yes" } } }) end,
        "modal: root.g.j: client must be a boolean")
    end)
  end)
end)

describe("modal.display (#190)", function()
  it("shows chords as vim does, other keys as they are", function()
    assert.are.equal("^W", modal.display("Control+w"))
    assert.are.equal("M-x", modal.display("Mod1+x"))
    assert.are.equal("g", modal.display("g"))
    assert.are.equal("S-Return", modal.display("Shift+Return"))
  end)

  it("pending shows chords that way", function()
    local st = modal.start({ ["Control+w"] = { h = function() end } })
    st = modal.feed(st, { "Control" }, "w", "press")
    assert.are.equal("^W", modal.pending(st))
  end)
end)

-- run_once (#220, ADR 0016): a global feeds its key path; a once-run returns
-- to insert after one action unless the mode declares `after`
describe("modal once-runs", function()
  local function exits(acts)
    for _, a in ipairs(acts) do if a.kind == "exit" then return a end end
  end

  it("split is keyname's inverse", function()
    assert.are.same({ { "Control" }, "w" }, { modal.split("Control+w") })
    assert.are.same({ { "Shift" }, "space" }, { modal.split("Shift+space") })
    assert.are.same({ {}, "G" }, { modal.split("G") })
    assert.are.same({ {}, "+" }, { modal.split("+") })
    for _, n in ipairs({ "Control+w", "Shift+space", "G", "+", "Mod1+x", "Control+Shift+Return" }) do
      assert.are.equal(n, modal.keyname(modal.split(n)))
    end
  end)

  it("feed_keys feeds a key path and gathers the actions", function()
    local kt = { ["Control+w"] = { h = f }, G = g }
    local st, acts = modal.feed_keys(modal.start(kt), { "Control+w", "h" })
    assert.are.same({ "run" }, kinds(acts))
    assert.are.same({ "Control+w", "h" }, acts[1].ctx.keys)
    st, acts = modal.feed_keys(st, { "3", "G" })
    assert.are.equal(3, acts[1].ctx.count)
    assert.is_true(st.active)
  end)

  it("a completed action returns to insert by default", function()
    local st, acts = modal.feed_keys(modal.start({ t = { s = f } }, { once = true }), { "t" })
    assert.is_true(st.active)
    st, acts = keys(st, "s")
    assert.are.same({ "run", "exit" }, kinds(acts))
    assert.are.equal("insert", exits(acts).to)
    assert.is_false(st.active)
  end)

  it("Escape and an exit entry in a once-run go to insert, not the parent", function()
    local _, acts = keys(modal.start({ t = { s = f } }, { once = true }), { "t", "Escape", "Escape" })
    assert.are.equal("insert", exits(acts).to)
    _, acts = keys(modal.start({ x = { f, exit = true } }, { once = true }), "x")
    assert.are.equal("insert", exits(acts).to)
    -- outside a once-run an exit names no target: the driver's parent rule holds
    _, acts = keys(modal.start({ x = { f, exit = true } }), "x")
    assert.is_nil(exits(acts).to)
  end)

  it("after = normal turns the run into an ordinary session", function()
    local st, acts = keys(modal.start({ after = "normal", x = f }, { once = true }), "x")
    assert.are.same({ "run" }, kinds(acts))
    assert.is_true(st.active)
    assert.is_falsy(st.once)
    st, acts = keys(st, "x")
    assert.are.same({ "run" }, kinds(acts))
  end)

  it("after = insert stays, timing out to insert after after_timeout", function()
    local kt = { after = "insert", after_timeout = 1.5, timeout = 4, h = f, g = { x = f } }
    local st = modal.start(kt, { once = true })
    local acts
    st, acts = keys(st, "hh")
    assert.are.same({ "run", "run" }, kinds(acts))
    assert.is_true(st.active)
    assert.are.equal(1.5, st.timeout)
    -- with keys pending the table's own timeout holds
    st = keys(st, "g")
    assert.are.equal(4, st.timeout)
    st = modal.cancel(st)
    st, acts = modal.cancel(st)
    assert.are.equal("insert", exits(acts).to)
    -- outside a once-run after_timeout doesn't apply
    assert.is_nil(modal.start({ after = "insert", after_timeout = 1.5, h = f }).timeout)
  end)

  it("validates after and after_timeout", function()
    assert.has_error(function() modal.start({ after = "visual" }) end,
      "modal: root: after must be \"normal\" or \"insert\"")
    assert.has_error(function() modal.start({ after_timeout = 0 }) end,
      "modal: root: after_timeout must be a positive number")
  end)

  it("help leaves after and after_timeout out", function()
    local keys_ = {}
    for _, h in ipairs(modal.help({ after = "insert", after_timeout = 1, x = { f, label = "x" } })) do
      keys_[#keys_ + 1] = h.key
    end
    assert.are.same({ "x" }, keys_)
  end)
end)

-- review #241: the keyhint key is reserved in every mode, so it must not be a
-- key any keytable binds, at its root or in a sub-state
describe("modal.uses", function()
  local modal = require("vimado.modal")
  local f = function() end
  local kt = { label = "normal", j = f, ["Control+w"] = { label = "window", h = { f, label = "left" } },
               m = { label = "mark", patterns = { { "%a", { f } } } } }
  it("finds a key at the root or in a sub-state, not in fields or patterns", function()
    assert.is_true(modal.uses(kt, "j"))
    assert.is_true(modal.uses(kt, "Control+w"))
    assert.is_true(modal.uses(kt, "h"))
    assert.is_false(modal.uses(kt, "F1"))
    assert.is_false(modal.uses(kt, "label"))
    assert.is_false(modal.uses(kt, "a"))
  end)
end)

-- #281: a macro replay stops at a key nothing takes or an action that did nothing
describe("modal.miss and modal.FAIL", function()
  local f = function() end
  local kt = { j = f, g = { g = f } }

  it("marks a press nothing binds at the root, for that press only", function()
    local st = modal.start(kt)
    st = modal.feed(st, {}, "x", "press")
    assert.is_true(st.miss)
    st = modal.feed(st, {}, "j", "press")
    assert.is_nil(st.miss)
  end)

  it("marks an unbound key that drops out of a sub-state", function()
    local st = modal.feed(modal.start(kt), {}, "g", "press")
    assert.is_nil(st.miss)
    assert.is_true(modal.feed(st, {}, "x", "press").miss)
  end)

  it("doesn't mark counts, bare modifiers, Escape or a release", function()
    local st = modal.start(kt)
    for _, k in ipairs({ "3", "Shift_L", "Escape" }) do
      assert.is_nil(modal.feed(st, {}, k, "press").miss, k)
    end
    assert.is_nil(modal.feed(st, {}, "x", "release").miss)
  end)

  it("keeps FAIL off the undo stack", function()
    local st = modal.record(modal.start(kt), modal.FAIL)
    assert.are.same({}, st.undo)
    assert.are.equal("modal.FAIL", tostring(modal.FAIL))
  end)

  it("knows the bare modifier keysyms", function()
    assert.is_true(modal.modifier("Shift_L"))
    assert.is_true(modal.modifier("ISO_Level3_Shift"))
    assert.is_false(modal.modifier("q"))
  end)
end)

describe("modal doc / row (#272)", function()
  local function f() end

  it("help passes them on; feed and validate ignore them", function()
    local kt = { x = { f, label = "x", doc = "the x", row = "`x`" },
                 s = { label = "s", doc = "sub", row = "`s`", y = { f, label = "y" } },
                 patterns = { { "%d", f, label = "n", row = "`{n}`" } } }
    modal.start(kt) -- validates
    local h = modal.help(kt)
    assert.are.same({ "the x", "`x`" }, { h[2].doc, h[2].row })
    assert.are.same({ "sub", "`s`" }, { h[1].doc, h[1].row })
    assert.are.equal("`{n}`", h[3].row)
    local st, acts = modal.feed(modal.start(kt), {}, "s", "press")
    assert.are.same({ "s" }, st.path)
    assert.are.equal(0, #acts)
    st, acts = modal.feed(st, {}, "y", "press")
    assert.are.equal(1, #acts)
  end)

  it("rejects a doc that isn't a string", function()
    assert.has_error(function() modal.start({ x = { f, doc = 1 } }) end)
  end)
end)
