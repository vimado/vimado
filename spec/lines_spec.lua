local lines = require("vimado.lines")

-- word counts per line -> a document ("!" ids are hidden)
local function doc_of(rows)
  local doc = { lines = {} }
  for i, ws in ipairs(rows) do
    local words = {}
    for j, id in ipairs(ws) do words[j] = { id = id, class = "x", hidden = id:sub(1, 1) == "!" } end
    doc.lines[i] = { words = words }
  end
  return doc
end

describe("lines.new_line", function()
  it("stays on an empty cursor line", function()
    assert.are.same({ line = 2, insert = false }, lines.new_line(doc_of({ { "a" }, {} }), { line = 2 }))
  end)
  it("counts a line of hidden clients as empty", function()
    assert.are.same({ line = 1, insert = false }, lines.new_line(doc_of({ { "!a" } }), { line = 1 }))
  end)
  it("goes to an empty next line", function()
    assert.are.same({ line = 2, insert = false }, lines.new_line(doc_of({ { "a" }, {} }), { line = 1 }))
  end)
  it("else inserts below", function()
    assert.are.same({ line = 2, insert = true }, lines.new_line(doc_of({ { "a" }, { "b" } }), { line = 1 }))
    assert.are.same({ line = 2, insert = true }, lines.new_line(doc_of({ { "a" } }), { line = 1 }))
  end)
end)

describe("lines.open / send", function()
  local doc = doc_of({ { "a" }, {}, { "b" } })
  it("o reuses an empty line below, else inserts below", function()
    assert.are.same({ line = 2, insert = false }, lines.open(doc, { line = 1 }, 1))
    assert.are.same({ line = 4, insert = true }, lines.open(doc, { line = 3 }, 1))
  end)
  it("O reuses an empty line above, else inserts at the cursor's index", function()
    assert.are.same({ line = 2, insert = false }, lines.open(doc, { line = 3 }, -1))
    assert.are.same({ line = 1, insert = true }, lines.open(doc, { line = 1 }, -1))
  end)
  it("send always inserts", function()
    assert.are.same({ line = 2, insert = true }, lines.send({ line = 1 }, 1))
    assert.are.same({ line = 1, insert = true }, lines.send({ line = 1 }, -1))
  end)
end)

describe("lines addressing", function()
  it("caps creation at max (default 20)", function()
    assert.is_true(lines.can_create(19))
    assert.is_false(lines.can_create(20))
    assert.is_false(lines.can_create(3, 3))
  end)
  it("a view past the end goes to the last line", function()
    assert.are.equal(2, lines.view(2, 3))
    assert.are.equal(3, lines.view(9, 3))
  end)
  it("a move past the end makes a new line at the end", function()
    assert.are.same({ line = 2, insert = false }, lines.move(2, 3))
    assert.are.same({ line = 4, insert = true }, lines.move(7, 3))
  end)
end)

describe("lines labels", function()
  it("names win over the master class; empty is the number", function()
    assert.are.equal("2 firefox", lines.label(2, nil, "firefox"))
    assert.are.equal("2 web", lines.label(2, "web", "firefox"))
    assert.are.equal("3", lines.label(3, nil, nil))
    assert.are.equal("3", lines.label(3, "", nil))
    assert.are.equal("firefox", lines.title("", "firefox"))
    assert.are.equal("", lines.title(nil, nil))
  end)
end)

describe("lines.shift", function()
  it("an insert pushes lines from `at` down", function()
    assert.are.equal(1, lines.shift(1, 2, 1))
    assert.are.equal(3, lines.shift(2, 2, 1))
  end)
  it("a delete pulls later lines up and drops deleted ones", function()
    assert.are.equal(1, lines.shift(1, 2, -2))
    assert.is_nil(lines.shift(2, 2, -2))
    assert.is_nil(lines.shift(3, 2, -2))
    assert.are.equal(2, lines.shift(4, 2, -2))
  end)
end)

describe("lines.sweep", function()
  it("deletes empty lines highest first", function()
    assert.are.same({ 4, 2 }, lines.sweep({ 1, 0, 2, 0 }))
  end)
  it("keeps the first line when all are empty", function()
    assert.are.same({ 3, 2 }, lines.sweep({ 0, 0, 0 }))
    assert.are.same({}, lines.sweep({ 0 }))
  end)
end)

describe("lines.fallback", function()
  it("is the line above, the second for the first, none for the last line", function()
    assert.are.equal(2, lines.fallback(3, 1))
    assert.are.equal(2, lines.fallback(3, 3))
    assert.is_nil(lines.fallback(1, 1))
  end)
end)

describe("lines.move_target", function()
  it("moves to line n, clamped to the document", function()
    assert.are.equal(1, lines.move_target(3, 5, "to", 1))
    assert.are.equal(5, lines.move_target(3, 5, "to", 9))
  end)
  it("moves n lines down / up, clamped", function()
    assert.are.equal(4, lines.move_target(3, 5, "down"))
    assert.are.equal(5, lines.move_target(3, 5, "down", 7))
    assert.are.equal(1, lines.move_target(3, 5, "up", 4))
  end)
  it("is nil when the line stays put", function()
    assert.is_nil(lines.move_target(3, 5, "to", 3))
    assert.is_nil(lines.move_target(1, 5, "up"))
    assert.is_nil(lines.move_target(5, 5, "down"))
  end)
  it("top / middle / bottom: line 1, ceil(count / 2), count (#230, vivid's zt / zz / zb)", function()
    assert.are.equal(1, lines.move_target(4, 5, "top"))
    assert.are.equal(3, lines.move_target(5, 5, "middle"))
    assert.are.equal(2, lines.move_target(4, 4, "middle"))
    assert.are.equal(5, lines.move_target(2, 5, "bottom"))
  end)
  it("top / middle / bottom stay put when the line is there already", function()
    assert.is_nil(lines.move_target(1, 5, "top"))
    assert.is_nil(lines.move_target(3, 5, "middle"))
    assert.is_nil(lines.move_target(5, 5, "bottom"))
    assert.is_nil(lines.move_target(1, 1, "middle"))
  end)
end)

describe("lines.parse_move", function()
  it("reads vim's :m addresses after m or move (#230)", function()
    assert.are.same({ abs = 0 }, lines.parse_move("m0"))
    assert.are.same({ abs = 3 }, lines.parse_move(" m 3 "))
    assert.are.same({ abs = 3 }, lines.parse_move("move 3"))
    assert.are.same({ rel = 1 }, lines.parse_move("m+1"))
    assert.are.same({ rel = -2 }, lines.parse_move("m-2"))
    assert.are.same({ rel = 1 }, lines.parse_move("m+"))
    assert.are.same({ rel = -1 }, lines.parse_move("m -"))
    assert.are.same({ last = true }, lines.parse_move("m$"))
    assert.are.same({ rel = 0 }, lines.parse_move("m."))
  end)
  it("leaves other queries alone", function()
    for _, q in ipairs({ "m", "m ", "move", "mpv", "mutt", "move3x", "m 3 4", "m+x", "", nil }) do
      assert.is_nil(lines.parse_move(q), tostring(q))
    end
  end)
end)

describe("lines.ex_move", function()
  local function ex(cur, count, q) return lines.ex_move(cur, count, lines.parse_move(q)) end
  it("puts the line below the address's line, read before the move (vim's :m)", function()
    assert.are.equal(1, ex(3, 5, "m0"))
    assert.are.equal(4, ex(3, 5, "m4"))
    assert.are.equal(2, ex(4, 5, "m1"))
    assert.are.equal(5, ex(2, 5, "m$"))
  end)
  it("+k / -k count from the cursor line: :m+1 one down, :m-2 one up", function()
    assert.are.equal(4, ex(3, 5, "m+1"))
    assert.are.equal(2, ex(3, 5, "m-2"))
    assert.are.equal(1, ex(3, 5, "m-3"))
  end)
  it("clamps past either end", function()
    assert.are.equal(5, ex(3, 5, "m9"))
    assert.are.equal(5, ex(3, 5, "m+7"))
    assert.are.equal(1, ex(3, 5, "m-9"))
  end)
  it("nil when the line stays: :m., :m-1, its own number, the one above", function()
    assert.is_nil(ex(3, 5, "m."))
    assert.is_nil(ex(3, 5, "m-1"))
    assert.is_nil(ex(3, 5, "m3"))
    assert.is_nil(ex(3, 5, "m2"))
    assert.is_nil(ex(1, 5, "m0"))
    assert.is_nil(ex(5, 5, "m$"))
  end)
end)

describe("lines.reorder", function()
  it("follows a top / middle move: positions held elsewhere keep their line (#230)", function()
    -- line numbers a jumplist or mark position held, by line content a..e
    local held = { 1, 2, 3, 4, 5 }
    local function after(from, to)
      local out = {}
      for i, l in ipairs(held) do out[i] = lines.reorder(l, from, to) end
      return out
    end
    -- t i t on line 4 of 5: d goes first, a b c close up below it
    assert.are.same({ 2, 3, 4, 1, 5 }, after(4, lines.move_target(4, 5, "top")))
    -- t i z on line 1 of 5: a to 3, b c come up
    assert.are.same({ 3, 1, 2, 4, 5 }, after(1, lines.move_target(1, 5, "middle")))
  end)
  it("the moved line goes to its target", function()
    assert.are.equal(4, lines.reorder(2, 2, 4))
    assert.are.equal(1, lines.reorder(4, 4, 1))
  end)
  it("a move down pulls the lines between up", function()
    assert.are.same({ 1, 4, 2, 3, 5 }, { lines.reorder(1, 2, 4), lines.reorder(2, 2, 4),
      lines.reorder(3, 2, 4), lines.reorder(4, 2, 4), lines.reorder(5, 2, 4) })
  end)
  it("a move up pushes the lines between down", function()
    assert.are.same({ 2, 3, 4, 1, 5 }, { lines.reorder(1, 4, 1), lines.reorder(2, 4, 1),
      lines.reorder(3, 4, 1), lines.reorder(4, 4, 1), lines.reorder(5, 4, 1) })
  end)
end)

describe("lines.explode", function()
  local words = {
    { id = 1, class = "kitty", name = "vim" },
    { id = 2, class = "firefox", name = "docs" },
    { id = 3, class = "kitty", name = "btop" },
    { id = 4, class = "kitty", name = "vim" },
    { id = 5, class = "kitty", name = "min", hidden = true },
    { id = 6, class = "conky", name = "c", sticky = true },
  }
  it("by class, in first-word order", function()
    assert.are.same({ { 1, 3, 4 }, { 2 } }, lines.explode(words, "class"))
  end)
  it("by client name", function()
    assert.are.same({ { 1, 4 }, { 2 }, { 3 } }, lines.explode(words, "name"))
  end)
  it("one group per client", function()
    assert.are.same({ { 1 }, { 2 }, { 3 }, { 4 } }, lines.explode(words, "client"))
  end)
  it("an empty line makes no group", function()
    assert.are.same({}, lines.explode({}, "class"))
  end)
end)

describe("lines.move_back", function()
  it("goes right after its old line above, wherever that is now", function()
    assert.are.equal(2, lines.move_back(1, 2, nil, 2, 4)) -- prev at 2 drops to 1: t right after
    assert.are.equal(2, lines.move_back(4, 1, 2, 2, 4))
  end)
  it("else right before its old line below", function()
    assert.are.equal(2, lines.move_back(1, nil, 3, 2, 3))
    assert.are.equal(1, lines.move_back(3, nil, 1, 1, 3))
  end)
  it("else its old index, clamped", function()
    assert.are.equal(2, lines.move_back(1, nil, nil, 5, 2))
  end)
end)

describe("lines paragraphs (#229)", function()
  local R, G, B = "red", "green", "blue"

  it("resolve / stored: nil is the global ink, the global ink is kept as nil", function()
    assert.are.equal(R, lines.resolve(nil, R))
    assert.are.equal(B, lines.resolve(B, R))
    assert.is_nil(lines.stored(R, R))
    assert.are.equal(B, lines.stored(B, R))
  end)

  it("paragraph: the run of lines in the line's ink", function()
    local inks = { R, R, G, G, G, R }
    assert.are.same({ 1, 2 }, { lines.paragraph(inks, 2) })
    assert.are.same({ 3, 5 }, { lines.paragraph(inks, 4) })
    assert.are.same({ 6, 6 }, { lines.paragraph(inks, 6) })
    assert.is_nil(lines.paragraph(inks, 7))
  end)

  it("paragraphs: every run in order; same ink apart is two paragraphs", function()
    assert.are.same({ { first = 1, last = 2, ink = R }, { first = 3, last = 3, ink = G }, { first = 4, last = 4, ink = R } },
      lines.paragraphs({ R, R, G, R }))
    assert.are.same({}, lines.paragraphs({}))
  end)

  it("fresh_ink: the first unused ink, else one unlike both neighbours", function()
    assert.are.equal(G, lines.fresh_ink({ R, R }, 2, 2))
    assert.are.equal("yellow", lines.fresh_ink({ R, G, G }, 3, 3))
    local all = { "red", "green", "yellow", "blue", "magenta", "cyan", "red" }
    assert.are.equal("red", lines.fresh_ink(all, 7, 7)) -- above cyan, nothing below
    -- all used: lines 3..3 sit between red and green
    assert.are.equal("yellow", lines.fresh_ink({ "blue", "red", "red", "green", "magenta", "cyan", "yellow" }, 3, 3))
  end)

  it("toggle splits the rest of the paragraph off in a fresh ink", function()
    assert.are.same({ from = 2, to = 3, ink = G }, lines.toggle({ R, R, R }, 2))
    assert.are.same({ from = 3, to = 3, ink = "yellow" }, lines.toggle({ R, G, G, R }, 3))
  end)

  it("toggle on a paragraph's first line joins it to the one above", function()
    assert.are.same({ from = 2, to = 3, ink = R }, lines.toggle({ R, G, G, B }, 2))
  end)

  it("toggle is nil on the first line and past the end", function()
    assert.is_nil(lines.toggle({ R, G }, 1))
    assert.is_nil(lines.toggle({ R, G }, 3))
  end)

  it("recolor inks the whole paragraph; nil when unchanged or past the end", function()
    assert.are.same({ from = 2, to = 3, ink = B }, lines.recolor({ R, G, G, R }, 3, B))
    assert.are.same({ from = 2, to = 3, ink = R }, lines.recolor({ R, G, G }, 2, R)) -- merges with line 1
    assert.is_nil(lines.recolor({ R, G }, 2, G))
    assert.is_nil(lines.recolor({ R }, 2, B))
  end)

  it("insert_ink joins the paragraph above, else the one pushed down", function()
    assert.are.equal(R, lines.insert_ink({ R, G }, 2))
    assert.are.equal(G, lines.insert_ink({ R, G }, 3))
    assert.are.equal(R, lines.insert_ink({ R, G }, 1))
    assert.is_nil(lines.insert_ink({}, 1))
  end)
end)
