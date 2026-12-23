local deck = require("vimado.deck")

local function tags(n, extra)
  local out = {}
  for i = 1, n do out[i] = (extra or {})[i] or {} end
  return out
end

-- the BarSpace card's 96-dpi px: 15px slivers (7px number + 8), 21 wide,
-- 1.5px steps, 13px pieces 2px apart, the viewed card 19 + 15 a piece
local T = { x0 = 4, right = 4, top = 4, h = 20, drop = 1.5, num = {}, num_min = 7, inner = 4.5,
  sliver = 8, pad = 6, mark = 7, gap = 2, piece = 13, piece_gap = 2, tail = 5.5, overlap = 3, para_gap = 0 }
local function with(t)
  local out = {}
  for k, v in pairs(T) do out[k] = v end
  for k, v in pairs(t or {}) do out[k] = v end
  return out
end

describe("deck.lines", function()
  it("numbers each line, the viewed one found", function()
    local d = deck.lines(tags(3), { "red", "red", "red" }, 2, "manga")
    assert.are.equal(3, #d.lines)
    assert.are.equal(2, d.view)
    assert.are.same({ "1", "2", "3" }, { d.lines[1].label, d.lines[2].label, d.lines[3].label })
    -- one paragraph: no ink edges, no breaks
    assert.is_nil(d.lines[1].ink)
    assert.is_nil(d.lines[1].last)
  end)

  it("gives each line its paragraph's ink and marks a paragraph's last line", function()
    local d = deck.lines(tags(4), { "red", "red", "blue", "blue" }, 2, "manga")
    assert.are.same({ "red", "red", "blue", "blue" },
      { d.lines[1].ink, d.lines[2].ink, d.lines[3].ink, d.lines[4].ink })
    assert.is_true(d.lines[2].last)
    assert.is_nil(d.lines[4].last) -- the document's last paragraph has no break
  end)

  it("draws a closed fold as its first line, numbered by its range", function()
    local t = tags(5, { [2] = { fold = 1, closed = true }, [3] = { fold = 1, closed = true, urgent = true, letter = "a" },
      [4] = { fold = 1, closed = true } })
    local d = deck.lines(t, { "red", "red", "red", "red", "red" }, 5, "manga")
    assert.are.equal(3, #d.lines)
    assert.are.equal("2›4", d.lines[2].label)
    assert.is_true(d.lines[2].fold)
    assert.are.equal(4, d.lines[2].last_index)
    assert.is_true(d.lines[2].urgent)
    assert.are.equal("a", d.lines[2].letter)
    assert.are.equal(3, d.view)
    assert.are.equal("2-4", deck.lines(t, { "red", "red", "red", "red", "red" }, 1, "nahui").lines[2].label)
  end)

  it("keeps an open fold's lines", function()
    local d = deck.lines(tags(3, { { fold = 1 }, { fold = 1 } }), { "red", "red", "red" }, 1, "manga")
    assert.are.equal(3, #d.lines)
    assert.is_nil(d.lines[1].fold)
  end)

  it("a viewed line inside a closed fold views its entry", function()
    local t = tags(3, { [2] = { fold = 1, closed = true }, [3] = { fold = 1, closed = true } })
    assert.are.equal(2, deck.lines(t, { "red", "red", "red" }, 3, "manga").view)
  end)
end)

describe("deck.layout", function()
  it("one line is one card", function()
    local p = deck.layout(deck.lines(tags(1), { "red" }, 1, "manga"), with{ cells = 3 })
    assert.are.equal(1, #p.cards)
    local c = p.cards[1]
    assert.is_true(c.top)
    assert.are.equal(4, c.x)
    assert.are.equal(4, c.y)
    -- 19 + 15 a piece, as the card draws it
    assert.are.equal(19 + 3 * 15, c.w)
    assert.are.equal(3, #c.pieces)
    assert.are.equal(4 + 4.5 + 7 + 2, c.pieces[1].x)
    assert.are.equal(c.pieces[1].x + 15, c.pieces[2].x)
    assert.are.equal(4 + (20 - 13) / 2, c.pieces[1].y)
    assert.are.equal(4 + c.w + 4, p.width)
  end)

  it("puts earlier lines left and later ones right, the viewed card painted last", function()
    -- the card's desk: four lines, line 2 viewed with four clients
    local p = deck.layout(deck.lines(tags(4), { "red", "red", "blue", "blue" }, 2, "manga"), with{ cells = 4 })
    local order = {}
    for i, c in ipairs(p.cards) do order[i] = c.line end
    -- before ones in order, after ones far first, the viewed one on top
    assert.are.same({ 1, 4, 3, 2 }, order)
    local by = {}
    for _, c in ipairs(p.cards) do by[c.line] = c end
    assert.are.equal(4, by[1].x)
    assert.are.equal(21, by[1].w)
    assert.are.equal(4 + 13, by[2].x)
    assert.are.equal(17 + 79 - 3, by[3].x)
    assert.are.equal(by[3].x + 17, by[4].x)
    -- each step away 1.5px lower, in whole px
    assert.are.equal(4, by[2].y)
    assert.are.equal(6, by[1].y)
    assert.are.equal(6, by[3].y)
    assert.are.equal(7, by[4].y)
    -- about 140px wide (the card's estimate)
    assert.is_true(p.width >= 130 and p.width <= 150)
  end)

  it("widens a marked sliver's step before the viewed card", function()
    local t = tags(2, { { letter = "a" } })
    local plain = deck.layout(deck.lines(tags(2), { "red", "red" }, 2, "manga"), with())
    local marked = deck.layout(deck.lines(t, { "red", "red" }, 2, "manga"), with())
    assert.are.equal(plain.cards[2].x + 7, marked.cards[2].x)
  end)

  it("widens a sliver to its label (a fold's range, two digits)", function()
    local p = deck.layout(deck.lines(tags(2), { "red", "red" }, 1, "manga"), with{ num = { ["2"] = 12 } })
    assert.are.equal(12 + 8 + 6, p.cards[1].w)
  end)

  it("leaves a gap between paragraphs when asked (nahui)", function()
    local inks = { "red", "blue", "blue" }
    local flat = deck.layout(deck.lines(tags(3), inks, 3, "nahui"), with())
    local gapped = deck.layout(deck.lines(tags(3), inks, 3, "nahui"), with{ para_gap = 3 })
    assert.are.equal(flat.cards[1].x, gapped.cards[1].x)
    assert.are.equal(flat.cards[2].x + 3, gapped.cards[2].x)
    assert.are.equal(flat.cards[3].x + 3, gapped.cards[3].x)
  end)

  it("adds the +n cell after the pieces", function()
    local p = deck.layout(deck.lines(tags(1), { "red" }, 1, "manga"), with{ cells = 2, more = 16 })
    local c = p.cards[1]
    assert.are.equal(c.pieces[2].x + 15, c.more.x)
    assert.are.equal(19 + 2 * 15 + 16 + 2, c.w)
  end)
end)

describe("deck.hit", function()
  local p = deck.layout(deck.lines(tags(3), { "red", "red", "red" }, 2, "manga"), with{ cells = 1 })
  local by = {}
  for _, c in ipairs(p.cards) do by[c.line] = c end

  it("takes the topmost card under the point", function()
    -- where sliver 1 tucks under the viewed card, the viewed card
    assert.are.equal(2, deck.hit(p, by[2].x + 1, 10).line)
    assert.are.equal(1, deck.hit(p, by[1].x + 1, 10).line)
    assert.are.equal(3, deck.hit(p, by[3].x + by[3].w - 1, 10).line)
  end)

  it("misses outside every card", function()
    assert.is_nil(deck.hit(p, 0, 10))
    assert.is_nil(deck.hit(p, 10, 1))
  end)
end)

describe("deck.badge", function()
  it("sits in the card's top-right corner, inside its border", function()
    assert.are.same({ x = 4 + 21 - 1 - 8, y = 5, w = 8, h = 9 }, deck.badge({ x = 4, y = 4, w = 21 }, 1, 8, 9))
  end)
end)

describe("deck.key", function()
  local row = { cells = {} }
  it("changes with the viewed line, a mark, the look", function()
    local a = deck.lines(tags(2), { "red", "red" }, 1, "manga")
    local b = deck.lines(tags(2), { "red", "red" }, 2, "manga")
    local c = deck.lines(tags(2, { {}, { letter = "a" } }), { "red", "red" }, 1, "manga")
    assert.are_not.equal(deck.key(a, row, { "#ff0000" }), deck.key(b, row, { "#ff0000" }))
    assert.are_not.equal(deck.key(a, row, { "#ff0000" }), deck.key(c, row, { "#ff0000" }))
    assert.are_not.equal(deck.key(a, row, { "#ff0000" }), deck.key(a, row, { "#00ff00" }))
    assert.are.equal(deck.key(a, row, { "#ff0000" }), deck.key(deck.lines(tags(2), { "red", "red" }, 1, "manga"), row, { "#ff0000" }))
  end)
end)

describe("deck.text", function()
  it("lists the labels, the viewed one with its cells", function()
    local d = deck.lines(tags(3, { { letter = "a" }, {}, { urgent = true } }), { "red", "red", "red" }, 2, "manga")
    local row = { cells = { { text = "nv", cursor = true }, { text = "k" } } }
    assert.are.equal("1'a [2: nv* k] 3!", deck.text(d, row))
    assert.are.equal("1'a [2] 3!", deck.text(d, { cells = {} }))
  end)
end)

describe("deck.extent", function()
  it("is the widest layout over every viewed line, so a switch keeps the width", function()
    local t = with{ cells = 4 }
    local ls = deck.lines(tags(4, { { letter = "a" } }), { "red", "red", "red", "red" }, 1, "manga")
    local w = deck.extent(ls, t)
    for v = 1, 4 do
      local p = deck.layout({ lines = ls.lines, view = v }, t)
      assert.is_true(p.width <= w)
    end
    assert.are.equal(w, math.max(deck.layout({ lines = ls.lines, view = 1 }, t).width,
      deck.layout({ lines = ls.lines, view = 4 }, t).width, deck.layout({ lines = ls.lines, view = 2 }, t).width,
      deck.layout({ lines = ls.lines, view = 3 }, t).width))
  end)
end)
