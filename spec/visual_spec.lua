local visual = require("vimado.visual")

-- lines of words: "a b c" = three clients on a line; "" an empty line
local function doc_of(lines)
  local doc, id = { lines = {} }, 0
  for i, s in ipairs(lines) do
    local words = {}
    for name in s:gmatch("%S+") do
      id = id + 1
      words[#words + 1] = { id = id, class = name }
    end
    doc.lines[i] = { words = words }
  end
  return doc
end

local function at(line, word) return { line = line, word = word } end

describe("visual selection (#160)", function()
  -- ids: line 1 = 1 2 3, line 2 empty, line 3 = 4 5, line 4 = 6
  local doc = doc_of({ "a b c", "", "d e", "f" })

  it("v takes the words from the anchor to the cursor, inclusive", function()
    local st = visual.new("v", at(1, 2))
    local s = visual.selection(st, doc, at(1, 3))
    assert.are.same({ 2, 3 }, s.ids)
    assert.are.same({ 1 }, s.lines)
    assert.is_false(s.linewise)
  end)

  it("v is just the cursor's word before any motion", function()
    local s = visual.selection(visual.new("v", at(1, 2)), doc, at(1, 2))
    assert.are.same({ 2 }, s.ids)
  end)

  it("v extends backwards past the anchor", function()
    local s = visual.selection(visual.new("v", at(1, 3)), doc, at(1, 1))
    assert.are.same({ 1, 2, 3 }, s.ids)
  end)

  it("v spans lines in document order, over an empty one", function()
    local s = visual.selection(visual.new("v", at(1, 2)), doc, at(3, 5))
    assert.are.same({ 2, 3, 4, 5 }, s.ids)
    assert.are.same({ 1, 2, 3 }, s.lines)
  end)

  it("V takes every word of the lines between", function()
    local s = visual.selection(visual.new("V", at(3, 4)), doc, at(1, 1))
    assert.are.same({ 1, 2, 3, 4, 5 }, s.ids)
    assert.are.same({ 1, 2, 3 }, s.lines)
    assert.is_true(s.linewise)
  end)

  it("V on an empty line selects the line without words", function()
    local s = visual.selection(visual.new("V", at(2)), doc, at(2))
    assert.are.same({}, s.ids)
    assert.are.same({ 2 }, s.lines)
  end)

  it("toggle drops a client of the range and adds one outside it", function()
    local st = visual.new("v", at(1, 1))
    visual.toggle(st, 2) -- not in the range of just word 1: added
    local s = visual.selection(st, doc, at(1, 1))
    assert.are.same({ 1, 2 }, s.ids)
    local s2 = visual.selection(st, doc, at(1, 3)) -- now inside the range: dropped
    assert.are.same({ 1, 3 }, s2.ids)
    visual.toggle(st, 2) -- toggled back
    assert.are.same({ 1, 2, 3 }, visual.selection(st, doc, at(1, 3)).ids)
  end)

  it("a toggled client from another line adds its line", function()
    local st = visual.new("v", at(1, 1))
    visual.toggle(st, 6)
    local s = visual.selection(st, doc, at(1, 1))
    assert.are.same({ 1, 6 }, s.ids)
    assert.are.same({ 1, 4 }, s.lines)
  end)

  it("switch changes kind, and the same key again leaves", function()
    local st = visual.new("v", at(1, 1))
    assert.are.equal("V", visual.switch(st, "V").kind)
    assert.is_nil(visual.switch(st, "V"))
  end)
end)

describe("visual objects (#160)", function()
  local doc = doc_of({ "a b c", "", "d e" })

  it("iw selects the cursor word", function()
    local a, c, kind = visual.object(doc, at(1, 2), "iw", 1)
    assert.are.same({ at(1, 2), at(1, 2), "v" }, { a, c, kind })
  end)

  it("a counted aw spans words", function()
    local a, c, kind = visual.object(doc, at(1, 1), "aw", 2)
    assert.are.same({ at(1, 1), at(1, 2), "v" }, { a, c, kind })
  end)

  it("ip selects its lines as V", function()
    doc.lines[3].ink = "green" -- its own paragraph (#229)
    finally(function() doc.lines[3].ink = nil end)
    local a, c, kind = visual.object(doc, at(3, 4), "ip", 1)
    assert.are.same({ { line = 3 }, { line = 3 }, "V" }, { a, c, kind })
  end)

  it("is nil on an empty line's iw", function()
    assert.is_nil(visual.object(doc, at(2), "iw", 1))
  end)

  it("ic drops the clients of other classes between the first and last match", function()
    local d = doc_of({ "x y x z x" }) -- ids 1..5, classes x y x z x
    local a, c, kind, drop = visual.object(d, at(1, 1), "ic", 1)
    assert.are.same({ at(1, 1), at(1, 5), "v" }, { a, c, kind })
    assert.are.same({ 2, 4 }, drop)
    -- the selection the caller builds from it: exactly the three x clients
    local st = visual.new(kind, a)
    for _, id in ipairs(drop) do visual.toggle(st, id) end
    assert.are.same({ 1, 3, 5 }, visual.selection(st, d, c).ids)
  end)

  it("other objects drop nothing", function()
    local _, _, _, drop = visual.object(doc, at(1, 1), "aw", 2)
    assert.are.same({}, drop)
  end)
end)
