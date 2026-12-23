-- normal mode's operator keys (#191) fed through vimado/modal with a fake cmd
local modal = require("vimado.modal")
local normal = require("vimado.modes.normal")
local part = require("vimado.modes.normal.operators")
local modehint = require("vimado.modehint")

describe("normal mode operators", function()
  local calls, undone, kt, st

  local function keys(...)
    for _, k in ipairs({ ... }) do
      local actions
      st, actions = modal.feed(st, {}, k, "press")
      for _, a in ipairs(actions) do
        if a.kind == "run" then st = modal.record(st, a.fn(a.ctx))
        elseif a.kind == "undo" then a.fn() end
      end
    end
  end

  before_each(function()
    calls, undone = {}, 0
    local cmd = setmetatable({
      operate = function(op, how, reg)
        calls[#calls + 1] = { op, how, reg }
        if op ~= "yank" then return function() undone = undone + 1 end end
      end,
    }, { __index = function() return function() end end })
    kt = normal.keytable(cmd)
    st = modal.start(kt, { name = "normal" })
  end)

  it("d / y / c take every motion, with the count and f's letter", function()
    keys("3", "d", "w", "y", "G", "c", "f", "k", "d", ";")
    assert.are.same({
      { "cut", { motion = "w", count = 3 } },
      { "yank", { motion = "G" } },
      { "change", { motion = "f", arg = "k" } },
      { "cut", { motion = "f", arg = "k" } },
    }, calls)
  end)

  it("dd / yy / cc take whole lines, d / y / c the text objects", function()
    keys("2", "d", "d", "y", "y", "c", "c", "d", "i", "w", "y", "a", "p", "c", "i", "c")
    assert.are.same({
      { "cut", { line = true, count = 2 } }, { "yank", { line = true } }, { "change", { line = true } },
      { "cut", { object = "iw" } }, { "yank", { object = "ap" } }, { "change", { object = "ic" } },
    }, calls)
  end)

  it("^W C{motion} / ^W CC close (#595), with counts, objects and the asking key", function()
    calls = {}
    local cmd = setmetatable({
      operate = function(op, how, reg, key)
        calls[#calls + 1] = { op, how, reg, key }
        return function() end
      end,
    }, { __index = function() return function() end end })
    kt = normal.keytable(cmd)
    st = modal.start(kt, { name = "normal" })
    keys("Control+w", "C", "i", "p", "Control+w", "C", "j", "3", "Control+w", "C", "C",
      "Control+w", "C", "G", "Control+w", "C", "a", "w")
    assert.are.same({
      { "close", { object = "ip" }, nil, "p" }, { "close", { motion = "j" }, nil, "j" },
      { "close", { line = true, count = 3 }, nil, "C" }, { "close", { motion = "G" }, nil, "G" },
      { "close", { object = "aw" }, nil, "w" },
    }, calls)
    -- an unbound key cancels it; ^W c still closes the focused client alone
    keys("Control+w", "C", "z")
    assert.are.equal(5, #calls)
  end)

  it("^W P{motion} / ^W PP pin, ^W U unpins, u undoes (#737)", function()
    calls = {}
    local cmd = setmetatable({
      operate = function(op, how, reg, key)
        calls[#calls + 1] = { op, how, reg, key }
        return function() undone = undone + 1 end
      end,
    }, { __index = function() return function() end end })
    kt = normal.keytable(cmd)
    st = modal.start(kt, { name = "normal" })
    keys("Control+w", "P", "i", "w", "2", "Control+w", "P", "P", "Control+w", "P", "j", "Control+w", "U")
    assert.are.same({
      { "pin", { object = "iw" }, nil, "w" }, { "pin", { line = true, count = 2 }, nil, "P" },
      { "pin", { motion = "j" }, nil, "j" }, { "unpin", {} },
    }, calls)
    keys("u", "u")
    assert.are.equal(2, undone)
    -- an unbound key cancels it
    keys("Control+w", "P", "z")
    assert.are.equal(4, #calls)
  end)

  it("x cuts n clients, p / P put, J joins", function()
    keys("2", "x", "p", "P", "3", "J")
    assert.are.same({
      { "cut", { object = "iw", count = 2 } }, { "put", { where = "after" } },
      { "put", { where = "before" } }, { "join", { count = 3 } },
    }, calls)
  end)

  it("\"{a-z} names the register for the next operator, A-Z too", function()
    keys('"', "a", "d", "d", '"', "A", "y", "w", '"', "b", "p", "p")
    assert.are.same({
      { "cut", { line = true }, "a" }, { "yank", { motion = "w" }, "A" },
      { "put", { where = "after" }, "b" }, { "put", { where = "after" } },
    }, calls)
  end)

  it("a key that isn't an operator cancels \"a or d, as in vim", function()
    keys('"', "a", "j", "x", "d", "p", "x")
    assert.are.same({ { "cut", { object = "iw" } }, { "cut", { object = "iw" } } }, calls)
    assert.are.equal(0, #st.path)
  end)

  it("d* / y# take the class search motions; the cancel comes after them", function()
    keys("d", "*", "y", "#")
    assert.are.same({ { "cut", { motion = "*" } }, { "yank", { motion = "#" } } }, calls)
  end)

  it("\"1 names a numbered register instead of starting a count", function()
    keys('"', "1", "p")
    assert.are.same({ { "put", { where = "after" }, "1" } }, calls)
  end)

  it(". repeats the last change through cmd.repeat_change, {n}. with a count", function()
    local got = {}
    local cmd = setmetatable({ repeat_change = function(n) got[#got + 1] = { n } end },
      { __index = function() return function() end end })
    local g = modal.start(normal.keytable(cmd))
    for _, k in ipairs({ ".", "3", "." }) do
      local actions
      g, actions = modal.feed(g, {}, k, "press")
      for _, a in ipairs(actions) do if a.kind == "run" then a.fn(a.ctx) end end
    end
    assert.are.same({ {}, { 3 } }, got)
  end)

  it("u undoes each change, yanks leave nothing to undo", function()
    keys("x", "y", "y", "d", "d", "u", "u")
    assert.are.equal(2, undone)
  end)

  it("labels the operator tables for the keyhint (d g g, \" a-z)", function()
    local got = {}
    for _, l in ipairs(modehint.leaves(kt)) do got[table.concat(l.keys, " ")] = l.label end
    assert.are.equal("first line (n: line n)", got["d g g"])
    assert.are.equal("cut line", got["d d"])
    assert.are.equal("client", got["y i w"])
    -- the register's operators show once the register is pending, not as
    -- a second copy of every operator in the palette
    assert.are.equal("register a-z (A-Z appends), 0-9", got['" a-z0-9'])
  end)
end)

describe("operators part", function()
  it("dn / dN repeat the last / query (#193) as a motion", function()
    local shared, got = { search = "kit" }, {}
    local cmd = { operate = function(op, how) got[#got + 1] = { op, how } end }
    local kt = normal.merge({}, part.keys(cmd, shared))
    local st = modal.start(kt)
    for _, k in ipairs({ "d", "n", "y", "N" }) do
      local actions
      st, actions = modal.feed(st, {}, k, "press")
      for _, a in ipairs(actions) do if a.kind == "run" then a.fn(a.ctx) end end
    end
    assert.are.same({ { "cut", { motion = "n", arg = "kit" } }, { "yank", { motion = "N", arg = "kit" } } }, got)
  end)

  it("reads the register from the keys", function()
    assert.are.equal("a", part.register({ '"', "a", "d", "w" }))
    assert.is_nil(part.register({ "d", "w" }))
    assert.is_nil(part.register(nil))
  end)
end)
