local operators = require("vimado.operators")

-- lines of words: { { "a1", "a2" }, {}, { "b1" } } -> a document; ids are the strings
local function doc_of(lines)
  local doc = { lines = {} }
  for i, ws in ipairs(lines) do
    local words = {}
    for j, id in ipairs(ws) do words[j] = { id = id, class = id:sub(1, 1) } end
    doc.lines[i] = { words = words }
  end
  return doc
end

describe("operators.range", function()
  local doc = doc_of({ { "a1", "a2", "a3" }, {}, { "b1", "b2" }, { "c1" } })

  it("takes a motion from the cursor: dw exclusive, d$ inclusive, dj linewise", function()
    local cur = { line = 1, word = "a1" }
    assert.are.same({ "a1" }, operators.range(doc, cur, { motion = "w" }).words)
    assert.are.same({ "a1", "a2" }, operators.range(doc, cur, { motion = "w", count = 2 }).words)
    local r = operators.range(doc, { line = 1, word = "a2" }, { motion = "$" })
    assert.are.same({ "a2", "a3" }, r.words)
    assert.is_false(r.linewise)
    r = operators.range(doc, cur, { motion = "j" })
    assert.are.same({ "a1", "a2", "a3" }, r.words)
    assert.are.same({ 1, 2 }, r.lines)
    assert.is_true(r.linewise)
  end)

  it("marks jump motions (dG records a jump) and passes f's letter", function()
    local cur = { line = 1, word = "a1" }
    local r = operators.range(doc, cur, { motion = "G" })
    assert.is_true(r.jump)
    assert.are.same({ "a1", "a2", "a3", "b1", "b2", "c1" }, r.words)
    assert.are.same({ "a1", "a2", "a3" }, operators.range(doc, cur, { motion = "f", arg = "a", count = 2 }).words)
  end)

  it("dn takes up to the next match of the last / query (#193), a jump", function()
    local r = operators.range(doc, { line = 1, word = "a1" }, { motion = "n", arg = "b" })
    assert.are.same({ "a1", "a2", "a3" }, r.words)
    assert.is_true(r.jump)
  end)

  it("is nil when the motion can't move (the operator does nothing)", function()
    assert.is_nil(operators.range(doc, { line = 4, word = "c1" }, { motion = "j" }))
    assert.is_nil(operators.range(doc, { line = 1, word = "a1" }, { motion = "f", arg = "z" }))
  end)

  it("takes text objects; ip / ap are linewise", function()
    local cur = { line = 3, word = "b2" }
    for i, ink in ipairs({ "red", "red", "green", "green" }) do doc.lines[i].ink = ink end -- #229
    finally(function() for i = 1, 4 do doc.lines[i].ink = nil end end)
    assert.are.same({ "b2" }, operators.range(doc, cur, { object = "iw" }).words)
    local r = operators.range(doc, cur, { object = "ip" })
    assert.are.same({ "b1", "b2", "c1" }, r.words)
    assert.is_true(r.linewise)
    assert.is_nil(operators.range(doc, { line = 2 }, { object = "iw" }))
  end)

  it("takes n whole lines for dd, clamped to the last line", function()
    local r = operators.range(doc, { line = 3, word = "b2" }, { line = true, count = 5 })
    assert.are.same({ 3, 4 }, r.lines)
    assert.are.same({ "b1", "b2", "c1" }, r.words)
    assert.is_true(r.linewise)
    assert.are.same({}, operators.range(doc, { line = 2 }, { line = true }).words)
  end)

  it("takes a selection as it is (#160)", function()
    local r = operators.range(doc, { line = 1 }, { ids = { "a3", "b1" }, lines = { 1, 3 } })
    assert.are.same({ "a3", "b1" }, r.words)
    assert.is_false(r.linewise)
  end)

  it("rejects a target that names nothing", function()
    assert.has_error(function() operators.range(doc, { line = 1 }, {}) end)
    assert.has_error(function() operators.range(doc, { line = 1 }, { motion = "nope" }) end)
  end)
end)

describe("operators.join", function()
  local doc = doc_of({ { "a1" }, { "b1", "b2" }, {}, { "d1" } })

  it("J and 2J take the next line, 3J the next two", function()
    assert.are.same({ "b1", "b2" }, operators.join(doc, { line = 1 }).words)
    assert.are.same({ "b1", "b2" }, operators.join(doc, { line = 1 }, 2).words)
    assert.are.same({ 2, 3 }, operators.join(doc, { line = 1 }, 3).lines)
    assert.are.same({ "d1" }, operators.join(doc, { line = 2 }, 3).words)
  end)

  it("is nil on the last line", function()
    assert.is_nil(operators.join(doc, { line = 4 }))
  end)
end)

describe("operators.cursor_after", function()
  it("takes the word that moved into the cut one's place, else the one before", function()
    local line = { "a", "b", "c", "d" }
    assert.are.equal("c", operators.cursor_after(line, { "b" }, "b"))
    assert.are.equal("d", operators.cursor_after(line, { "b", "c" }, "b"))
    assert.are.equal("c", operators.cursor_after(line, { "d" }, "d"))
    assert.is_nil(operators.cursor_after(line, line, "a"))
    assert.are.equal("b", operators.cursor_after(line, { "a" }, nil))
  end)
end)

describe("operators.line_after (#375)", function()
  local doc = doc_of({ { "a1" }, { "b1", "b2" }, { "c1" }, {}, { "d1" } })

  it("dd lands on the line that moved up into the cut one's place", function()
    assert.are.equal("b1", operators.line_after(doc, { 1 }))
    assert.are.equal("c1", operators.line_after(doc, { 2 }))
  end)

  it("dd on the last line lands on the new last line", function()
    assert.are.equal("c1", operators.line_after(doc_of({ { "a1" }, { "b1" }, { "c1" }, { "d1" } }), { 4 }))
    assert.are.equal("c1", operators.line_after(doc, { 5 }))
  end)

  it("2dd / dj take the line after the whole range, or the last line before it", function()
    assert.are.equal("c1", operators.line_after(doc, { 1, 2 }))
    assert.are.equal("d1", operators.line_after(doc, { 2, 3 }))
    assert.are.equal("c1", operators.line_after(doc, { 4, 5 }))
  end)

  it("skips empty lines, and is nil when nothing is left", function()
    assert.are.equal("d1", operators.line_after(doc, { 3 }))
    assert.is_nil(operators.line_after(doc_of({ { "a1" }, { "b1" } }), { 1, 2 }))
  end)

  it("takes the line's last focused word, else its first", function()
    local d = doc_of({ { "a1" }, { "b1", "b2" } })
    assert.are.equal("b1", operators.line_after(d, { 1 }))
    d.lines[2].last = "b2"
    assert.are.equal("b2", operators.line_after(d, { 1 }))
  end)
end)

describe("operators.change_anchor", function()
  it("is the word before the cut, nil at the line's start", function()
    local line = { "a", "b", "c", "d" }
    assert.are.equal("a", operators.change_anchor(line, { "b", "c" }))
    assert.is_nil(operators.change_anchor(line, { "a" }))
    assert.is_nil(operators.change_anchor(line, line))
    assert.are.equal("d", operators.change_anchor(line, { "x" }))
  end)
end)

describe("operators.replay", function()
  it("runs dw again, a count replacing its own", function()
    local change = { op = "cut", how = { motion = "w" } }
    assert.are.same({ "cut", { motion = "w" } }, { operators.replay(change) })
    assert.are.same({ "cut", { motion = "w", count = 4 } }, { operators.replay(change, 4) })
    assert.is_nil(change.how.count) -- the recorded change stays as it was
  end)

  it("runs 3x again as 3x, or with the new count", function()
    local change = { op = "cut", how = { object = "iw", count = 3 } }
    assert.are.same({ "cut", { object = "iw", count = 3 } }, { operators.replay(change) })
    assert.are.same({ "cut", { object = "iw", count = 1 } }, { operators.replay(change, 1) })
  end)

  it("runs p again with its register, ignoring a count", function()
    local change = { op = "put", how = { where = "after" }, register = "a" }
    assert.are.same({ "put", { where = "after" }, "a" }, { operators.replay(change, 5) })
  end)

  it("places the same client again (#282), ignoring a count", function()
    local change = { op = "place", how = { kind = "o", id = 42, copy = true } }
    assert.are.same({ "place", { kind = "o", id = 42, copy = true } }, { operators.replay(change, 3) })
  end)

  it("keeps f's letter and J's count", function()
    assert.are.same({ "change", { motion = "f", arg = "k", count = 2 } },
      { operators.replay({ op = "change", how = { motion = "f", arg = "k" } }, 2) })
    assert.are.same({ "join", { count = 3 } }, { operators.replay({ op = "join", how = { count = 3 } }) })
  end)

  it("turns a selection (#160) into as many clients or lines from the cursor", function()
    assert.are.same({ "cut", { object = "iw", count = 2 } },
      { operators.replay({ op = "cut", how = { ids = { 7, 9 }, lines = { 2 } } }) })
    assert.are.same({ "cut", { line = true, count = 3 } },
      { operators.replay({ op = "cut", how = { ids = { 7 }, lines = { 2, 3, 4 }, linewise = true } }) })
  end)
end)

describe("operators.closes / asks (#595)", function()
  local doc = doc_of({ { "a1", "a2" }, { "a2", "b1" }, {}, { "c1" } })

  it("takes the ^W C targets' clients: lines, motions, objects, a count", function()
    local cur = { line = 1, word = "a1" }
    -- ^W CC: the cursor line; 2^W CC: a client on both lines closes once
    assert.are.same({ "a1", "a2" }, operators.closes(operators.range(doc, cur, { line = true })))
    assert.are.same({ "a1", "a2", "b1" }, operators.closes(operators.range(doc, cur, { line = true, count = 2 })))
    -- ^W C j, ^W C G, ^W C iw
    assert.are.same({ "a1", "a2", "b1" }, operators.closes(operators.range(doc, cur, { motion = "j" })))
    assert.are.same({ "a1", "a2", "b1", "c1" }, operators.closes(operators.range(doc, cur, { motion = "G" })))
    assert.are.same({ "a1" }, operators.closes(operators.range(doc, cur, { object = "iw" })))
  end)

  it("takes a selection (visual ^W c) as it is, each client once", function()
    assert.are.same({ "a2", "c1" }, operators.closes({ words = { "a2", "c1", "a2" } }))
  end)

  it("is empty for an empty line or no range", function()
    assert.are.same({}, operators.closes(operators.range(doc, { line = 3 }, { line = true })))
    assert.are.same({}, operators.closes(nil))
  end)

  it("asks first for more than one client only", function()
    assert.is_false(operators.asks(0))
    assert.is_false(operators.asks(1))
    assert.is_true(operators.asks(2))
  end)

  it("replays ^W C{motion} from the new cursor, and visual ^W c as many lines", function()
    assert.are.same({ "close", { object = "ip" } }, { operators.replay({ op = "close", how = { object = "ip" } }) })
    assert.are.same({ "close", { line = true, count = 3 } },
      { operators.replay({ op = "close", how = { line = true } }, 3) })
    assert.are.same({ "close", { line = true, count = 2 } },
      { operators.replay({ op = "close", how = { ids = { 7, 9 }, lines = { 2, 3 }, linewise = true } }) })
  end)
end)

describe("operators.order", function()
  local line = { "a", "b", "c" }

  it("puts after / before the anchor (p / P)", function()
    assert.are.same({ "a", "b", "x", "y", "c" }, operators.order({ "a", "b", "c", "x", "y" }, { "x", "y" }, "b", "after"))
    assert.are.same({ "a", "x", "b", "c" }, operators.order({ "a", "b", "c", "x" }, { "x" }, "b", "before"))
  end)

  it("xp swaps two neighbours: the cut word lands after the next", function()
    assert.are.same({ "b", "a", "c" }, operators.order(line, { "a" }, "b", "after"))
  end)

  it("puts at the start off the words, at the start / end for a linewise put", function()
    assert.are.same({ "x", "a", "b" }, operators.order({ "a", "b", "x" }, { "x" }, nil, "after"))
    assert.are.same({ "a", "b", "x" }, operators.order({ "x", "a", "b" }, { "x" }, "a", "end"))
    assert.are.same({ "x", "a", "b" }, operators.order({ "a", "x", "b" }, { "x" }, "b", "start"))
  end)

  it("is nil when the anchor is put itself", function()
    assert.is_nil(operators.order(line, { "b" }, "b", "after"))
  end)
end)

describe("operators.swaps", function()
  -- apply the swaps to a copy of list
  local function apply(list, swaps)
    local out = { table.unpack(list) }
    for _, s in ipairs(swaps) do
      local i, j
      for k, v in ipairs(out) do
        if v == s[1] then i = k elseif v == s[2] then j = k end
      end
      out[i], out[j] = out[j], out[i]
    end
    return out
  end

  it("reorders the wanted ids in their slots, leaving the others", function()
    local list = { "a", "o1", "b", "o2", "c" }
    local swaps = operators.swaps(list, { "c", "a", "b" })
    assert.are.same({ "c", "o1", "a", "o2", "b" }, apply(list, swaps))
  end)

  it("does nothing when already in order", function()
    assert.are.same({}, operators.swaps({ "a", "x", "b" }, { "a", "b" }))
  end)
end)

describe("operators.groups / put_at (#222)", function()
  local doc = doc_of({ { "a1", "a2" }, {}, { "b1" } })
  doc.lines[3].name = "web"
  it("gives one group per non-empty line of a linewise range, with its name", function()
    local r = operators.range(doc, { line = 1, word = "a1" }, { line = true, count = 3 })
    assert.are.same({ { ids = { "a1", "a2" } }, { ids = { "b1" }, name = "web" } }, operators.groups(doc, r))
  end)
  it("keeps a line's pin (#219)", function()
    local d = doc_of({ { "a1" } })
    d.lines[1].pinned = true
    local r = operators.range(d, { line = 1, word = "a1" }, { line = true })
    assert.are.same({ { ids = { "a1" }, pinned = true } }, operators.groups(d, r))
  end)
  it("keeps the lines' inks for ap only (#229)", function()
    local d = doc_of({ { "a1" }, { "b1" } })
    d.lines[1].ink, d.lines[2].ink = "red", "red"
    local cur = { line = 1, word = "a1" }
    assert.are.same({ { ids = { "a1" }, ink = "red" }, { ids = { "b1" }, ink = "red" } },
      operators.groups(d, operators.range(d, cur, { object = "ap" })))
    assert.are.same({ { ids = { "a1" } }, { ids = { "b1" } } },
      operators.groups(d, operators.range(d, cur, { object = "ip" })))
  end)
  it("an empty line gives no group", function()
    local r = operators.range(doc, { line = 2 }, { line = true })
    assert.are.same({}, operators.groups(doc, r))
  end)
  it("p puts below the cursor line, P at its index", function()
    assert.are.equal(3, operators.put_at({ line = 2 }, "after"))
    assert.are.equal(2, operators.put_at({ line = 2 }, "before"))
  end)
end)

describe("operators.range over a closed fold (#231)", function()
  local function doc()
    local d = { lines = {} }
    for i = 1, 5 do d.lines[i] = { words = { { id = "w" .. i, class = "x" } } } end
    for i = 2, 4 do d.lines[i].fold, d.lines[i].closed = 1, true end
    return d
  end
  it("dd takes the whole fold", function()
    assert.are.same({ 2, 3, 4 }, operators.range(doc(), { line = 2 }, { line = true }).lines)
  end)
  it("counts it as one line", function()
    assert.are.same({ 1, 2, 3, 4 }, operators.range(doc(), { line = 1 }, { line = true, count = 2 }).lines)
    assert.are.same({ 2, 3, 4, 5 }, operators.range(doc(), { line = 2 }, { line = true, count = 2 }).lines)
  end)
  it("takes one line of an open fold", function()
    local d = doc()
    for i = 2, 4 do d.lines[i].closed = nil end
    assert.are.same({ 3 }, operators.range(d, { line = 3 }, { line = true }).lines)
  end)
end)
