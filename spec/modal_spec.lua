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
  end)
end)
