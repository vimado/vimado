-- vimado/document.lua: motions, searches, ranges and text objects (#189)
local document = require("vimado.document")
local m = document.motions

-- doc from a compact layout: one string per line, each word "class:id"
-- ("x:1 x:2 f:3"); "" is an empty line. Prefixes: "!" hidden, "^" sticky.
-- inks: each line's ink letter (paragraphs, #229); none: one paragraph.
local function doc_of(rows, last, inks)
  local lines = {}
  for i, row in ipairs(rows) do
    local ws = {}
    for tok in row:gmatch("%S+") do
      local flag, class, id = tok:match("^([!^]?)(%a+):(%d+)$")
      ws[#ws + 1] = { id = tonumber(id), class = class, hidden = flag == "!", sticky = flag == "^" }
    end
    lines[i] = { words = ws, last = last and last[i], ink = inks and inks[i] }
  end
  return { lines = lines }
end

local function c(line, word) return { line = line, word = word } end

-- 1 x:1 x:2 f:3 | 2 - | 3 k:4 | 4 x:5 f:6 | 5 - | 6 - | 7 x:7
local doc = doc_of({ "x:1 x:2 f:3", "", "k:4", "x:5 f:6", "", "", "x:7" })

describe("document motions table", function()
  it("tells operators how to take each motion, and which ones jump", function()
    local kinds = {}
    for name, mo in pairs(m) do kinds[name] = mo.kind .. (mo.jump and "+jump" or "") end
    assert.are.same({
      j = "linewise", k = "linewise", G = "linewise+jump", gg = "linewise+jump",
      ["}"] = "linewise+jump", ["{"] = "linewise+jump",
      h = "exclusive", l = "exclusive", ["0"] = "exclusive", ["$"] = "inclusive",
      w = "exclusive", b = "exclusive", e = "inclusive", f = "inclusive", F = "exclusive",
      ["*"] = "exclusive+jump", ["#"] = "exclusive+jump",
      n = "exclusive+jump", N = "exclusive+jump",
    }, kinds)
  end)

  it("calls a motion as motions.x(doc, cur, n, arg) or through .fn", function()
    assert.are.same(c(1, 2), m.l(doc, c(1, 1)))
    assert.are.same(c(1, 2), m.l.fn(doc, c(1, 1)))
  end)
end)

describe("document lines", function()
  it("j / k step lines, counted, as far as the document goes", function()
    assert.are.same(c(2, nil), m.j(doc, c(1, 2)))
    assert.are.same(c(4, 5), m.j(doc, c(1, 2), 3))
    assert.are.same(c(7, 7), m.j(doc, c(1, 2), 99))
    assert.are.same(c(1, 1), m.k(doc, c(3, 4), 5))
  end)

  it("j / k fail (nil) when they can't move", function()
    assert.is_nil(m.j(doc, c(7, 7)))
    assert.is_nil(m.k(doc, c(1, 3)))
    assert.is_nil(m.j({ lines = {} }, c(1, nil)))
  end)

  it("arrive on the line's last focused word when it is still visible", function()
    local d = doc_of({ "x:1", "x:2 x:3 !x:4" }, { nil, 3 })
    assert.are.same(c(2, 3), m.j(d, c(1, 1)))
    d.lines[2].last = 4 -- hidden: the first word instead
    assert.are.same(c(2, 2), m.j(d, c(1, 1)))
  end)

  it("G / gg: the last / first line, a count is the line number", function()
    assert.are.same(c(7, 7), m.G(doc, c(1, 1)))
    assert.are.same(c(1, 1), m.gg(doc, c(7, 7)))
    assert.are.same(c(4, 5), m.G(doc, c(1, 1), 4))
    assert.are.same(c(3, 4), m.gg(doc, c(1, 1), 3))
    assert.are.same(c(7, 7), m.G(doc, c(1, 1), 42))
  end)

  it("G / gg onto the cursor's own line return the cursor itself", function()
    local cur = c(1, 3)
    assert.are.equal(cur, m.gg(doc, cur))
    assert.are.equal(cur, m.G(doc, cur, 1))
  end)

  -- paragraphs by ink (#229): 1-2 r | 3 g | 4-6 b (5 empty) | 7 r
  local inked = doc_of({ "x:1 x:2", "x:3", "x:4", "x:5", "", "x:6", "x:7" }, nil,
    { "r", "r", "g", "b", "b", "b", "r" })

  it("} goes to the paragraph's last line, from there the next one's", function()
    assert.are.same(c(2, 3), m["}"](inked, c(1, 1)))
    assert.are.same(c(3, 4), m["}"](inked, c(2, 3)))
    assert.are.same(c(6, 6), m["}"](inked, c(4, 5)))
    assert.are.same(c(6, 6), m["}"](inked, c(1, 1), 3))
    assert.are.same(c(7, 7), m["}"](inked, c(1, 1), 9))
  end)

  it("{ goes to the paragraph's first line, from there the previous one's", function()
    assert.are.same(c(4, 5), m["{"](inked, c(6, 6)))
    assert.are.same(c(3, 4), m["{"](inked, c(4, 5)))
    assert.are.same(c(1, 1), m["{"](inked, c(6, 6), 3))
  end)

  it("} / { don't stop at an empty line: it is in its paragraph", function()
    assert.are.same(c(6, 6), m["}"](inked, c(5, nil)))
    assert.are.same(c(4, 5), m["{"](inked, c(5, nil)))
  end)

  it("} / { fail at the document's ends", function()
    assert.is_nil(m["}"](inked, c(7, 7)))
    assert.is_nil(m["{"](inked, c(1, 1)))
    assert.is_nil(m["}"](doc, c(7, 7))) -- no inks: one paragraph
    assert.is_nil(m["}"](doc, c(9, nil)))
  end)

  it("d} takes the rest of the paragraph, linewise", function()
    local to = m["}"](inked, c(4, 5))
    assert.are.same({ lines = { 4, 5, 6 }, words = { 5, 6 } }, document.range(inked, c(4, 5), to, m["}"].kind))
  end)
end)

describe("document words on a line", function()
  it("h / l step, counted, and fail at the ends", function()
    assert.are.same(c(1, 2), m.l(doc, c(1, 1)))
    assert.are.same(c(1, 3), m.l(doc, c(1, 1), 5))
    assert.are.same(c(1, 1), m.h(doc, c(1, 3), 2))
    assert.is_nil(m.h(doc, c(1, 1)))
    assert.is_nil(m.l(doc, c(1, 3)))
  end)

  it("0 / $ go to the first / last word, the cursor itself when there", function()
    assert.are.same(c(1, 1), m["0"](doc, c(1, 3)))
    assert.are.same(c(1, 3), m["$"](doc, c(1, 1)))
    local cur = c(1, 3)
    assert.are.equal(cur, m["$"](doc, cur))
  end)

  it("fail on an empty line", function()
    for _, k in ipairs({ "h", "l", "0", "$" }) do assert.is_nil(m[k](doc, c(2, nil))) end
  end)

  it("skip hidden and sticky words", function()
    local d = doc_of({ "x:1 !x:2 ^s:3 x:4" })
    assert.are.same(c(1, 4), m.l(d, c(1, 1)))
    assert.are.same(c(1, 4), m["$"](d, c(1, 1)))
  end)

  it("treat a cursor off the words as before the first word", function()
    local d = doc_of({ "x:1 ^s:9 x:2" })
    local off = c(1, 9)
    assert.are.same(c(1, 1), m.l(d, off))
    assert.are.same(c(1, 1), m.w(d, off))
    assert.are.same(c(1, 1), m["0"](d, off))
    assert.are.same(c(1, 2), m["$"](d, off))
    assert.are.same(c(1, 2), m.e(d, off))
    assert.are.same(c(1, 1), m.f(d, off, 1, "x"))
    assert.is_nil(m.h(d, off))
    assert.is_nil(m.b(d, off))
    assert.is_nil(m.F(d, off, 1, "x"))
  end)
end)

describe("document words across lines", function()
  it("w crosses into the next non-empty line, counted", function()
    assert.are.same(c(1, 2), m.w(doc, c(1, 1)))
    assert.are.same(c(3, 4), m.w(doc, c(1, 3)))
    assert.are.same(c(4, 6), m.w(doc, c(1, 2), 4))
    assert.are.same(c(3, 4), m.w(doc, c(2, nil)))
    assert.are.same(c(7, 7), m.w(doc, c(4, 6), 9))
    assert.is_nil(m.w(doc, c(7, 7)))
  end)

  it("b crosses into the previous non-empty line", function()
    assert.are.same(c(1, 3), m.b(doc, c(3, 4)))
    assert.are.same(c(4, 6), m.b(doc, c(7, 7)))
    assert.are.same(c(1, 1), m.b(doc, c(1, 2), 9))
    assert.are.same(c(1, 3), m.b(doc, c(2, nil)))
    assert.is_nil(m.b(doc, c(1, 1)))
  end)

  it("e goes to the line's last word, then the next non-empty line's last", function()
    assert.are.same(c(1, 3), m.e(doc, c(1, 1)))
    assert.are.same(c(3, 4), m.e(doc, c(1, 3)))
    assert.are.same(c(4, 6), m.e(doc, c(1, 1), 3))
    assert.is_nil(m.e(doc, c(7, 7)))
  end)

  it("fail on an all-empty document, where } and { reach the ends", function()
    local d = doc_of({ "", "", "" })
    for _, k in ipairs({ "w", "b", "e", "h", "l" }) do assert.is_nil(m[k](d, c(2, nil))) end
    assert.are.same(c(3, nil), m["}"](d, c(1, nil)))
    assert.are.same(c(1, nil), m["{"](d, c(3, nil), 5))
  end)

  it("handle a one-line document", function()
    local d = doc_of({ "x:1 x:2" })
    assert.is_nil(m.j(d, c(1, 1)))
    assert.are.same(c(1, 2), m.w(d, c(1, 1), 3))
  end)
end)

describe("document f / F", function()
  local d = doc_of({ "x:1 f:2 k:3 F:4 x:5" })

  it("find the n-th word by class initial, any case", function()
    assert.are.same(c(1, 2), m.f(d, c(1, 1), 1, "f"))
    assert.are.same(c(1, 4), m.f(d, c(1, 1), 2, "f"))
    assert.are.same(c(1, 1), m.F(d, c(1, 5), 1, "x"))
    assert.are.same(c(1, 4), m.F(d, c(1, 5), 1, "F"))
  end)

  it("fail without an n-th match", function()
    assert.is_nil(m.f(d, c(1, 1), 1, "z"))
    assert.is_nil(m.f(d, c(1, 1), 3, "f"))
  end)
end)

describe("document * / # and search", function()
  it("find the n-th client of the cursor's class over all lines, wrapping", function()
    assert.are.same(c(1, 2), m["*"](doc, c(1, 1)))
    assert.are.same(c(4, 5), m["*"](doc, c(1, 2)))
    assert.are.same(c(7, 7), m["*"](doc, c(1, 1), 3))
    assert.are.same(c(1, 1), m["*"](doc, c(7, 7)))
    assert.are.same(c(7, 7), m["#"](doc, c(1, 1)))
    assert.are.same(c(1, 3), m["#"](doc, c(4, 6)))
  end)

  it("count round the matches (vim: 5* over 3)", function()
    assert.are.same(c(1, 3), m["*"](doc_of({ "x:1 x:2 x:3" }), c(1, 1), 5))
  end)

  it("tell a client on two lines apart by its line", function()
    local dup = doc_of({ "x:1 x:2", "", "x:1" })
    assert.are.same(c(1, 2), m["*"](dup, c(1, 1)))
    assert.are.same(c(1, 1), m["#"](dup, c(1, 2)))
    assert.are.same(c(1, 1), m["*"](dup, c(3, 1)))
  end)

  it("fail on a class of one or without a cursor word", function()
    assert.is_nil(m["*"](doc, c(3, 4)))
    assert.is_nil(m["*"](doc, c(2, nil)))
  end)

  it("search takes any predicate; a non-matching cursor starts between hits", function()
    local f = function(w) return w.class == "f" end
    assert.are.same(c(1, 3), document.search(doc, c(1, 1), f, 1))
    assert.are.same(c(4, 6), document.search(doc, c(1, 1), f, -1))
    assert.are.same(c(1, 3), document.search(doc, c(1, 1), f, 1, 3))
    assert.is_nil(document.search(doc, c(1, 1), function() return false end, 1))
  end)
end)

describe("document.range", function()
  it("linewise takes whole lines", function()
    assert.are.same({ lines = { 1, 2, 3, 4 }, words = { 1, 2, 3, 4, 5, 6 } },
      document.range(doc, c(4, 5), c(1, 2), "linewise"))
  end)

  it("exclusive stops before the later cursor, inclusive takes it", function()
    assert.are.same({ lines = { 1 }, words = { 1 } }, document.range(doc, c(1, 1), c(1, 2), "exclusive"))
    assert.are.same({ lines = { 1, 2, 3 }, words = { 2, 3 } }, document.range(doc, c(1, 2), c(3, 4), "exclusive"))
    assert.are.same({ lines = { 1 }, words = { 1, 2, 3 } }, document.range(doc, c(1, 1), c(1, 3), "inclusive"))
  end)

  it("orders the ends: db takes from the target up to the cursor", function()
    assert.are.same({ lines = { 1, 2, 3 }, words = { 3 } }, document.range(doc, c(3, 4), c(1, 3), "exclusive"))
  end)

  it("takes an empty-line end as the line's start", function()
    assert.are.same({ lines = { 1, 2 }, words = { 2, 3 } }, document.range(doc, c(1, 2), c(2, nil), "exclusive"))
    assert.are.same({ lines = { 2, 3, 4 }, words = { 4, 5 } }, document.range(doc, c(2, nil), c(4, 6), "exclusive"))
  end)

  it("lists a client on several lines once", function()
    local dup = doc_of({ "x:1 x:2", "", "x:1" })
    assert.are.same({ lines = { 1, 2, 3 }, words = { 1, 2 } }, document.range(dup, c(1, 1), c(3, 1), "linewise"))
  end)

  it("rejects an unknown kind", function()
    assert.has_error(function() document.range(doc, c(1, 1), c(1, 2), "blockwise") end,
      "document: unknown range kind blockwise")
  end)
end)

describe("document.object", function()
  it("iw / aw take n words from the cursor, up to the line's end", function()
    assert.are.same({ lines = { 1 }, words = { 2 } }, document.object(doc, c(1, 2), "iw"))
    assert.are.same({ lines = { 1 }, words = { 2, 3 } }, document.object(doc, c(1, 2), "aw", 5))
  end)

  it("ic takes the line's words of the cursor's class, ignoring a count", function()
    assert.are.same({ lines = { 1 }, words = { 1, 2 } }, document.object(doc, c(1, 2), "ic", 3))
  end)

  it("ip takes n paragraphs by ink, empty lines included (#229)", function()
    local d = doc_of({ "x:1", "x:2", "", "x:3", "x:4" }, nil, { "r", "r", "r", "g", "b" })
    assert.are.same({ lines = { 1, 2, 3 }, words = { 1, 2 } }, document.object(d, c(2, 2), "ip"))
    assert.are.same({ lines = { 1, 2, 3, 4 }, words = { 1, 2, 3 } }, document.object(d, c(1, 1), "ip", 2))
    assert.are.same({ lines = { 4, 5 }, words = { 3, 4 } }, document.object(d, c(4, 3), "ip", 9))
    assert.is_nil(document.object(d, c(2, 2), "ip").paragraph)
  end)

  it("ap takes the same lines, flagged so the register keeps their inks", function()
    local d = doc_of({ "x:1", "x:2", "x:3" }, nil, { "r", "g", "g" })
    assert.are.same({ lines = { 2, 3 }, words = { 2, 3 }, paragraph = true }, document.object(d, c(3, 3), "ap"))
  end)

  it("ip without inks is the whole document", function()
    assert.are.same({ 1, 2, 3, 4, 5, 6, 7 }, document.object(doc, c(3, 4), "ip").lines)
  end)

  it("is nil with nothing to take", function()
    assert.is_nil(document.object(doc, c(2, nil), "iw"))
    assert.is_nil(document.object(doc, c(2, nil), "ic"))
    assert.is_nil(document.object(doc, c(9, nil), "ip"))
  end)

  it("rejects an unknown object", function()
    assert.has_error(function() document.object(doc, c(1, 1), "i(") end,
      "document: unknown text object i(")
  end)
end)

describe("document n / N (#193)", function()
  local doc = { lines = {
    { words = { { id = 1, class = "xterm", name = "one" }, { id = 2, class = "kitty", name = "two" } } },
    { words = {} },
    { words = { { id = 3, class = "XTerm", name = "three" }, { id = 4, class = "vim", name = "xterm notes" } } },
  } }
  local function at(line, word) return { line = line, word = word } end

  it("n goes to the next match in document order, over empty lines", function()
    assert.are.same(at(3, 3), document.motions.n(doc, at(1, 1), 1, "term"))
    assert.are.same(at(3, 4), document.motions.n(doc, at(3, 3), 1, "term"))
  end)

  it("n wraps to the first match", function()
    assert.are.same(at(1, 1), document.motions.n(doc, at(3, 4), 1, "term"))
  end)

  it("N goes back and wraps to the last", function()
    assert.are.same(at(3, 3), document.motions.N(doc, at(3, 4), 1, "term"))
    assert.are.same(at(3, 4), document.motions.N(doc, at(1, 1), 1, "term"))
  end)

  it("matches class or name, case-insensitively, and counts", function()
    assert.are.same(at(1, 2), document.motions.n(doc, at(1, 1), 1, "TWO"))
    assert.are.same(at(1, 1), document.motions.n(doc, at(3, 3), 2, "term"))
  end)

  it("does nothing without a query or a second match", function()
    assert.is_nil(document.motions.n(doc, at(1, 1), 1, nil))
    assert.is_nil(document.motions.n(doc, at(1, 1), 1, "  "))
    assert.is_nil(document.motions.n(doc, at(1, 1), 1, "kitty-none"))
    assert.is_nil(document.motions.n(doc, at(1, 2), 1, "kitty"))
  end)

  it("is a jump motion", function()
    assert.is_true(document.motions.n.jump)
    assert.is_true(document.motions.N.jump)
  end)
end)

describe("document j / k over folds (#231)", function()
  local document = require("vimado.document")
  local function doc()
    local d = { lines = {} }
    for i = 1, 5 do d.lines[i] = { words = { { id = i, class = "x" } } } end
    for i = 2, 4 do d.lines[i].fold, d.lines[i].closed = 1, true end
    return d
  end
  it("steps over a closed fold as one line", function()
    assert.are.equal(2, document.motions.j(doc(), { line = 1, word = 1 }).line)
    assert.are.equal(5, document.motions.j(doc(), { line = 2, word = 2 }).line)
    assert.are.equal(2, document.motions.k(doc(), { line = 5, word = 5 }).line)
  end)
  it("walks an open fold line by line", function()
    local d = doc()
    for i = 2, 4 do d.lines[i].closed = nil end
    assert.are.equal(3, document.motions.j(d, { line = 2, word = 2 }).line)
  end)
end)
