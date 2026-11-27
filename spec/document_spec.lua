-- vimado/document.lua: motions, finds and text objects over a snapshot (#189)
local document = require("vimado.document")
local m = document.motions

-- doc from a compact layout: one string per line, each word "class:id"
-- ("x:1 x:2 f:3"); "" is an empty line. Modifiers: "!" hidden, "^" sticky.
local function doc_of(rows, last)
  local lines = {}
  for i, row in ipairs(rows) do
    local ws = {}
    for tok in row:gmatch("%S+") do
      local flag, class, id = tok:match("^([!^]?)(%a+):(%d+)$")
      ws[#ws + 1] = { id = tonumber(id), class = class, hidden = flag == "!", sticky = flag == "^" }
    end
    lines[i] = { words = ws, last = last and last[i] }
  end
  return { lines = lines }
end

local function c(line, word) return { line = line, word = word } end

-- lines: 1 x:1 x:2 f:3 | 2 empty | 3 k:4 | 4 x:5 f:6 | 5 empty | 6 empty | 7 x:7
local doc = doc_of({ "x:1 x:2 f:3", "", "k:4", "x:5 f:6", "", "", "x:7" })

describe("document lines", function()
  it("j / k step lines, counted, clamped to the document", function()
    assert.are.same(c(2, nil), m.j(doc, c(1, 2)))
    assert.are.same(c(4, 5), m.j(doc, c(1, 2), 3))
    assert.are.same(c(7, 7), m.j(doc, c(1, 2), 99))
    assert.are.same(c(1, 1), m.k(doc, c(3, 4), 5))
  end)

  it("arrive on the line's last focused word when it is still visible", function()
    local d = doc_of({ "x:1", "x:2 x:3 !x:4" }, { nil, 3 })
    assert.are.same(c(2, 3), m.j(d, c(1, 1)))
    d.lines[2].last = 4 -- hidden: fall back to the first word
    assert.are.same(c(2, 2), m.j(d, c(1, 1)))
  end)

  it("G / gg: last / first line, a count is the line number", function()
    assert.are.same(c(7, 7), m.G(doc, c(1, 1)))
    assert.are.same(c(1, 1), m.gg(doc, c(7, 7)))
    assert.are.same(c(4, 5), m.G(doc, c(1, 1), 4))
    assert.are.same(c(3, 4), m.gg(doc, c(1, 1), 3))
    assert.are.same(c(7, 7), m.G(doc, c(1, 1), 42))
  end)

  it("{ / } go to the previous / next empty line, then the document's ends", function()
    assert.are.same(c(2, nil), m["}"](doc, c(1, 1)))
    assert.are.same(c(5, nil), m["}"](doc, c(3, 4)))
    assert.are.same(c(7, 7), m["}"](doc, c(5, nil), 3))
    assert.are.same(c(2, nil), m["{"](doc, c(4, 5)))
    assert.are.same(c(1, 1), m["{"](doc, c(4, 5), 2))
  end)
end)

describe("document words on a line", function()
  it("h / l step and stop at the ends", function()
    assert.are.same(c(1, 2), m.l(doc, c(1, 1)))
    assert.are.same(c(1, 3), m.l(doc, c(1, 1), 5))
    assert.are.same(c(1, 1), m.h(doc, c(1, 3), 2))
    assert.are.same(c(1, 1), m.h(doc, c(1, 1)))
  end)

  it("0 / $ go to the first / last word", function()
    assert.are.same(c(1, 1), m["0"](doc, c(1, 3)))
    assert.are.same(c(1, 3), m["$"](doc, c(1, 1)))
  end)

  it("leaves the cursor on an empty line", function()
    for _, k in ipairs({ "h", "l", "0", "$" }) do
      assert.are.same(c(2, nil), m[k](doc, c(2, nil)))
    end
  end)

  it("skips hidden and sticky words", function()
    local d = doc_of({ "x:1 !x:2 ^s:3 x:4" })
    assert.are.same(c(1, 4), m.l(d, c(1, 1)))
    assert.are.same(c(1, 4), m["$"](d, c(1, 1)))
  end)

  it("steps from a cursor off the words (a sticky client focused)", function()
    local d = doc_of({ "x:1 ^s:9 x:2" })
    assert.are.same(c(1, 1), m.l(d, c(1, 9)))
    assert.are.same(c(1, 1), m.h(d, c(1, 9)))
  end)
end)

describe("document words across lines", function()
  it("w crosses into the next non-empty line, counted", function()
    assert.are.same(c(1, 2), m.w(doc, c(1, 1)))
    assert.are.same(c(3, 4), m.w(doc, c(1, 3)))
    assert.are.same(c(4, 6), m.w(doc, c(1, 2), 4))
    assert.are.same(c(3, 4), m.w(doc, c(2, nil)))
    assert.are.same(c(7, 7), m.w(doc, c(7, 7)))
  end)

  it("b crosses into the previous non-empty line", function()
    assert.are.same(c(1, 3), m.b(doc, c(3, 4)))
    assert.are.same(c(4, 6), m.b(doc, c(7, 7)))
    assert.are.same(c(1, 1), m.b(doc, c(1, 2), 9))
    assert.are.same(c(1, 3), m.b(doc, c(2, nil)))
  end)

  it("e goes to the line's last word, then the next non-empty line's last", function()
    assert.are.same(c(1, 3), m.e(doc, c(1, 1)))
    assert.are.same(c(3, 4), m.e(doc, c(1, 3)))
    assert.are.same(c(4, 6), m.e(doc, c(1, 1), 3))
    assert.are.same(c(7, 7), m.e(doc, c(7, 7)))
  end)

  it("stays put on an all-empty document", function()
    local d = doc_of({ "", "", "" })
    for _, k in ipairs({ "w", "b", "e", "h", "l" }) do
      assert.are.same(c(2, nil), m[k](d, c(2, nil)))
    end
    assert.are.same(c(2, nil), m["}"](d, c(1, nil)))
    assert.are.same(c(3, nil), m["}"](d, c(1, nil), 5))
  end)

  it("handles a one-line document", function()
    local d = doc_of({ "x:1 x:2" })
    assert.are.same(c(1, 1), m.j(d, c(1, 1)))
    assert.are.same(c(1, 2), m.w(d, c(1, 1), 3))
    assert.are.same(c(1, 1), m.gg(d, c(1, 2)))
  end)
end)

describe("document.find", function()
  local d = doc_of({ "x:1 f:2 k:3 F:4 x:5" })

  it("f / F find the n-th word by class initial, any case", function()
    assert.are.same(c(1, 2), document.find(d, c(1, 1), "f", 1))
    assert.are.same(c(1, 4), document.find(d, c(1, 1), "f", 1, 2))
    assert.are.same(c(1, 1), document.find(d, c(1, 5), "x", -1))
    assert.are.same(c(1, 4), document.find(d, c(1, 5), "F", -1))
  end)

  it("stays when there is no n-th match", function()
    assert.are.same(c(1, 1), document.find(d, c(1, 1), "z", 1))
    assert.are.same(c(1, 1), document.find(d, c(1, 1), "f", 1, 3))
  end)
end)

describe("document.same_class", function()
  it("* / # find the n-th client of the class over all lines, wrapping", function()
    assert.are.same(c(1, 2), document.same_class(doc, c(1, 1), 1))
    assert.are.same(c(4, 5), document.same_class(doc, c(1, 2), 1))
    assert.are.same(c(7, 7), document.same_class(doc, c(1, 1), 1, 3))
    assert.are.same(c(1, 1), document.same_class(doc, c(7, 7), 1))
    assert.are.same(c(7, 7), document.same_class(doc, c(1, 1), -1))
    assert.are.same(c(1, 3), document.same_class(doc, c(4, 6), -1))
  end)

  it("stays on a class of one, or with no cursor word", function()
    assert.are.same(c(3, 4), document.same_class(doc, c(3, 4), 1))
    assert.are.same(c(2, nil), document.same_class(doc, c(2, nil), 1))
  end)
end)

describe("document.object", function()
  it("iw / aw take n words from the cursor on its line", function()
    assert.are.same({ lines = { 1 }, words = { 2 } }, document.object(doc, c(1, 2), "iw"))
    assert.are.same({ lines = { 1 }, words = { 2, 3 } }, document.object(doc, c(1, 2), "aw", 5))
  end)

  it("ic takes the line's words of the cursor's class", function()
    assert.are.same({ lines = { 1 }, words = { 1, 2 } }, document.object(doc, c(1, 2), "ic"))
  end)

  it("ip takes the run of non-empty lines, n runs with a count", function()
    local d = doc_of({ "x:1", "x:2", "", "x:3", "", "x:4" })
    assert.are.same({ lines = { 1, 2 }, words = { 1, 2 } }, document.object(d, c(2, 2), "ip"))
    assert.are.same({ lines = { 1, 2, 3, 4 }, words = { 1, 2, 3 } }, document.object(d, c(1, 1), "ip", 2))
  end)

  it("ap adds the empty lines after, else the ones before", function()
    local d = doc_of({ "", "x:1", "x:2", "", "", "x:3" })
    assert.are.same({ lines = { 2, 3, 4, 5 }, words = { 1, 2 } }, document.object(d, c(2, 1), "ap"))
    assert.are.same({ lines = { 4, 5, 6 }, words = { 3 } }, document.object(d, c(6, 3), "ap"))
  end)

  it("is nil with nothing to take", function()
    assert.is_nil(document.object(doc, c(2, nil), "iw"))
    assert.is_nil(document.object(doc, c(2, nil), "ic"))
    assert.is_nil(document.object(doc, c(2, nil), "ip"))
  end)

  it("rejects an unknown object", function()
    assert.has_error(function() document.object(doc, c(1, 1), "i(") end,
      "document: unknown text object i(")
  end)
end)
