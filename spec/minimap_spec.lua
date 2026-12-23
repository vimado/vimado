local minimap = require("vimado.minimap")

local function words(...)
  local out = {}
  for i, class in ipairs({ ... }) do out[i] = { id = i * 10, class = class } end
  return out
end

describe("minimap.initial", function()
  it("is the class's first character, lower case", function()
    assert.are.equal("f", minimap.initial("Firefox"))
    assert.are.equal("é", minimap.initial("é-app"))
    assert.are.equal("?", minimap.initial(nil))
    assert.are.equal("?", minimap.initial(""))
  end)
end)

describe("minimap.row", function()
  it("gives one cell per word, master first, the cursor lit", function()
    local r = minimap.row(words("kitty", "Firefox"), 20)
    assert.are.same({ { id = 10, text = "k", big = true, master = true, cursor = false },
                      { id = 20, text = "f", big = true, master = false, cursor = true } }, r.cells)
    assert.is_nil(r.more)
  end)

  it("an empty line is just its number", function()
    local r = minimap.row({}, nil)
    assert.are.same({}, r.cells)
  end)

  it("fills 2 rows of 3 (#325), then shows five cells and a +n cell", function()
    assert.are.equal(6, minimap.COLS * minimap.ROWS)
    local six = minimap.row(words("a", "b", "c", "d", "e", "f"), nil)
    assert.are.equal(6, #six.cells)
    assert.is_nil(six.more)
    local r = minimap.row(words("a", "b", "c", "d", "e", "f", "g", "h", "i"), nil)
    assert.are.equal(5, #r.cells)
    assert.are.equal(4, r.more)
  end)

  it("takes the slots as cap: one row of 3 is the old CAP", function()
    assert.is_nil(minimap.row(words("a", "b", "c"), nil, 3).more)
    local r = minimap.row(words("a", "b", "c", "d", "e"), nil, 3)
    assert.are.equal(2, #r.cells)
    assert.are.equal(3, r.more)
  end)

  it("lights the +n cell when the cursor is past the shown ones", function()
    local nine = words("a", "b", "c", "d", "e", "f", "g", "h", "i")
    assert.is_true(minimap.row(nine, 60).more_cursor)
    assert.is_true(minimap.row(nine, 90).more_cursor)
    assert.is_nil(minimap.row(nine, 50).more_cursor)
  end)

  it("sets one-column texts big: a lone initial or label, not two columns", function()
    local r = minimap.row({ { id = 1, class = "kitty" }, { id = 2, class = "x", label = "n" },
      { id = 3, class = "firefox", label = "HA" }, { id = 4, class = "mpv", label = "将" } }, nil)
    assert.is_true(r.cells[1].big)
    assert.is_true(r.cells[2].big)
    assert.is_false(r.cells[3].big)
    assert.is_false(r.cells[4].big)
  end)

  it("carries a client's mark letter onto its cell", function()
    local r = minimap.row({ { id = 1, class = "kitty", letter = "a" }, { id = 2, class = "x" } }, nil)
    assert.are.equal("a", r.cells[1].letter)
    assert.is_nil(r.cells[2].letter)
  end)
end)

describe("minimap.width", function()
  local base = { pad_l = 6, num = 10, gap = 2, cell_gap = 2, pad_r = 3, edge = 2 }
  local function with(cells, num)
    local t = {}
    for k, v in pairs(base) do t[k] = v end
    t.cells, t.num = cells, num or base.num
    return t
  end

  it("sums the row's own terms: pads, number, gaps, cells, edge", function()
    assert.are.equal(23, minimap.width(with({})))
    assert.are.equal(36, minimap.width(with({ 13 })))
    assert.are.equal(66, minimap.width(with({ 13, 13, 13 })))
  end)

  it("counts a two-digit number and a wide +n cell", function()
    assert.are.equal(73, minimap.width(with({ 13, 13, 18 }, 12)))
  end)

  it("adds rounded terms, not a rounded total (1.25x: 7.5 -> 8 each)", function()
    local r = function(n) return math.floor(n * 1.25 + 0.5) end
    local t = { pad_l = r(6), num = r(10), gap = r(2), cell_gap = r(2), pad_r = r(3), edge = 2,
      cells = { r(13), r(13), r(13) } }
    assert.are.equal(8 + 13 + 3 + 4 + 2 + 16 * 3 + 3 * 2, minimap.width(t))
  end)
end)

describe("minimap.key", function()
  local function key(ws, cursor) return minimap.key(minimap.row(ws, cursor)) end

  it("is equal for rows that draw the same", function()
    assert.are.equal(key(words("kitty", "Firefox"), 20), key(words("kitty", "Firefox"), 20))
    assert.are.equal(key({}, nil), key({}, 99))
  end)

  it("changes when the cursor, a class, a client or the +n cell changes", function()
    local k = key(words("kitty", "Firefox"), 20)
    assert.are_not.equal(k, key(words("kitty", "Firefox"), 10))
    assert.are_not.equal(k, key(words("kitty", "Thunar"), 20))
    local swapped = words("kitty", "Firefox")
    swapped[2].id = 30 -- same look, another client: its click target differs
    assert.are_not.equal(k, minimap.key(minimap.row(swapped, 20)))
    local more = key(words("a", "b", "c", "d", "e", "f", "g"), nil)
    assert.are_not.equal(more, key(words("a", "b", "c", "d", "e", "f", "g", "h"), nil))
    assert.are_not.equal(more, key(words("a", "b", "c", "d", "e", "f", "g"), 70))
  end)
end)

describe("minimap.rects", function()
  local t = { cell = 17, gap = 2, more = 21 }

  it("lays one row left to right, a gap apart", function()
    local r = minimap.rects(minimap.row(words("a", "b", "c"), nil), t)
    assert.are.same({ { x = 0, y = 0, w = 17, h = 17 }, { x = 19, y = 0, w = 17, h = 17 },
                      { x = 38, y = 0, w = 17, h = 17 } }, { r[1], r[2], r[3] })
    assert.are.equal(55, r.width)
    assert.are.equal(17, r.height)
  end)

  it("wraps after COLS cells to a second row a gap below (#325)", function()
    local r = minimap.rects(minimap.row(words("a", "b", "c", "d"), nil), t)
    assert.are.same({ x = 0, y = 19, w = 17, h = 17 }, r[4])
    assert.are.equal(55, r.width)
    assert.are.equal(36, r.height)
  end)

  it("puts the +n cell in the last slot, as wide as its text", function()
    local r = minimap.rects(minimap.row(words("a", "b", "c", "d", "e", "f", "g", "h", "i"), nil), t)
    assert.are.equal(6, #r)
    assert.are.same({ x = 38, y = 19, w = 21, h = 17, more = true }, r[6])
    assert.are.equal(59, r.width)
    assert.are.equal(36, r.height)
  end)

  it("keeps one row with cols = cap (the portrait bar)", function()
    local r = minimap.rects(minimap.row(words("a", "b", "c", "d"), nil, 3), { cell = 13, gap = 2, more = 18, cols = 3 })
    assert.are.same({ { x = 0, y = 0, w = 13, h = 13 }, { x = 15, y = 0, w = 13, h = 13 },
                      { x = 30, y = 0, w = 18, h = 13, more = true } }, { r[1], r[2], r[3] })
    assert.are.equal(48, r.width)
    assert.are.equal(13, r.height)
  end)

  it("is empty and zero sized for a line without words", function()
    local r = minimap.rects(minimap.row({}, nil), t)
    assert.are.equal(0, #r)
    assert.are.equal(0, r.width)
    assert.are.equal(0, r.height)
  end)
end)

describe("minimap cols (#704)", function()
  local seven = words("a", "b", "c", "d", "e", "f", "g")

  it("caps at cols * rows, then a +n cell", function()
    local r = minimap.row(seven, nil, 5 * 2)
    assert.are.equal(7, #r.cells)
    assert.is_nil(r.more)
    r = minimap.row(seven, nil, 2 * 2)
    assert.are.equal(3, #r.cells)
    assert.are.equal(4, r.more)
  end)

  it("lays the rects out in cols a row and sizes the width from it", function()
    local t = { cell = 17, gap = 2, more = 21, cols = 2 }
    local r = minimap.rects(minimap.row(seven, nil, 4), t)
    assert.are.equal(21 + 19, r.width) -- the +n cell sits in the second column
    assert.are.equal(0, r[3].x)
    assert.are.equal(19, r[3].y)
    t.cols = 5
    r = minimap.rects(minimap.row(seven, nil, 10), t)
    assert.are.equal(5 * 17 + 4 * 2, r.width)
    assert.are.equal(0, r[6].x)
    assert.are.equal(19, r[6].y)
    assert.are.equal(6, minimap.hit(r, 5, 25))
  end)
end)

describe("minimap.hit", function()
  local r = minimap.rects(minimap.row(words("a", "b", "c", "d", "e", "f", "g"), nil),
    { cell = 17, gap = 2, more = 21 })

  it("maps a point to the cell under it, on either row", function()
    assert.are.equal(1, minimap.hit(r, 0, 0))
    assert.are.equal(1, minimap.hit(r, 16.5, 16.5))
    assert.are.equal(2, minimap.hit(r, 19, 5))
    assert.are.equal(3, minimap.hit(r, 54, 0))
    assert.are.equal(4, minimap.hit(r, 0, 19))
    assert.are.equal(5, minimap.hit(r, 20, 30))
    assert.are.equal(6, minimap.hit(r, 58, 35))
  end)

  it("is nil in a gap, between the rows and past the cells", function()
    assert.is_nil(minimap.hit(r, 17.5, 5))
    assert.is_nil(minimap.hit(r, 5, 18))
    assert.is_nil(minimap.hit(r, 59, 20))
    assert.is_nil(minimap.hit(r, 5, 36))
    assert.is_nil(minimap.hit(r, -1, 0))
  end)
end)

describe("minimap.label (#275)", function()
  local rules = {
    { class = "firefox", name = "Home Assistant", label = "HA" },
    { class = "firefox", name = "GitHub", label = "GH" },
    { class = "Firefox", label = "ff" },
    { class = "mpv", label = "将" },
  }

  it("is the first matching rule's label, the class case-insensitive", function()
    assert.are.equal("HA", minimap.label(rules, "Firefox", "Overview - Home Assistant"))
    assert.are.equal("GH", minimap.label(rules, "firefox", "GitHub - vimado"))
    assert.are.equal("ff", minimap.label(rules, "firefox", "Home"))
    assert.are.equal("将", minimap.label(rules, "mpv", nil))
  end)

  it("matches name as a Lua pattern", function()
    local r = { { class = "kitty", name = "^vim ", label = "v" } }
    assert.are.equal("v", minimap.label(r, "kitty", "vim notes.md"))
    assert.is_nil(minimap.label(r, "kitty", "zsh: vim"))
  end)

  it("is nil without a match, a class, or a name the rule needs", function()
    assert.is_nil(minimap.label(rules, "kitty", "zsh"))
    assert.is_nil(minimap.label(rules, nil, "Home Assistant"))
    assert.is_nil(minimap.label({ { class = "x", name = "a", label = "A" } }, "x", nil))
    assert.is_nil(minimap.label({}, "firefox", "Home Assistant"))
    assert.is_nil(minimap.label(nil, "firefox", "Home Assistant"))
  end)
end)

describe("minimap.columns", function()
  it("counts display columns: wide CJK 2, combining marks 0", function()
    assert.are.equal(2, minimap.columns("HA"))
    assert.are.equal(2, minimap.columns("将"))
    assert.are.equal(4, minimap.columns("将棋"))
    assert.are.equal(1, minimap.columns("e\204\129")) -- e + combining acute
    assert.are.equal(0, minimap.columns(""))
  end)

  it("is nil for invalid UTF-8", function()
    assert.is_nil(minimap.columns("\255"))
  end)
end)

describe("minimap.row labels and states (#275)", function()
  it("a labelled cell shows its label with the class initial as its mark", function()
    local r = minimap.row({ { id = 1, class = "firefox", label = "HA" }, { id = 2, class = "kitty" } }, nil)
    assert.are.equal("HA", r.cells[1].text)
    assert.are.equal("HA", r.cells[1].label)
    assert.are.equal("f", r.cells[1].mark)
    assert.are.equal("k", r.cells[2].text)
    assert.is_nil(r.cells[2].mark)
  end)

  it("promotes agent over urgent over marked; frozen is apart", function()
    local function state(w) w.id, w.class = 1, "a"; return minimap.row({ w }, nil).cells[1] end
    assert.are.equal("agent", state({ agent = true, urgent = true, marked = true }).state)
    assert.are.equal("urgent", state({ urgent = true, marked = true }).state)
    assert.are.equal("marked", state({ marked = true }).state)
    assert.is_nil(state({}).state)
    local f = state({ frozen = true, marked = true })
    assert.is_true(f.frozen)
    assert.are.equal("marked", f.state)
    local d = state({ docked = true, urgent = true })
    assert.is_true(d.docked)
    assert.are.equal("urgent", d.state)
    assert.is_nil(state({}).docked)
    assert.is_true(state({ inset = true }).inset)
    assert.is_nil(state({}).inset)
  end)

  it("a row's key tells an inset's cell from a terminal's (#712)", function()
    local a = minimap.row({ { id = 1, class = "firefox", inset = true } }, nil)
    local b = minimap.row({ { id = 1, class = "firefox" } }, nil)
    assert.are_not.equal(minimap.key(a), minimap.key(b))
  end)

  it("a line's key holds the accent only where the cursor draws it (#527)", function()
    local ws = {}
    for i = 1, 7 do ws[i] = { id = i, class = "kitty" } end
    local function key(cursor, o)
      local look = { label = "1", num_w = 10, fg = "#000000", accent = "#ff0000" }
      for k, v in pairs(o or {}) do look[k] = v end
      return minimap.line_key(minimap.row(ws, cursor), look)
    end
    local blue = { accent = "#0000ff" }
    assert.are.equal(key(nil), key(nil, blue))
    assert.are_not.equal(key(1), key(1, blue))
    assert.are_not.equal(key(7), key(7, blue)) -- folded into the +n cell
    for _, o in ipairs({ { label = "2" }, { num_w = 20 }, { fg = "#111111" }, { fill = "#222222" },
        { stripe = "#222222" }, { last = true }, { fold = true }, { name = "web" }, { tip = "2 web" } }) do
      assert.are_not.equal(key(nil), key(nil, o))
    end
    assert.are_not.equal(key(nil, { fill = "#222222" }), key(nil, { stripe = "#222222" }))
  end)

  it("cuts a line's name to 3 display columns with no ellipsis (#638)", function()
    assert.are.equal("mus", minimap.cut("music", 3))
    assert.are.equal("ab", minimap.cut("ab", 3))
    assert.are.equal("漫", minimap.cut("漫画", 3))     -- 2 + 2 > 3: the wide one is dropped
    assert.are.equal("a漫", minimap.cut("a漫画", 3))
    assert.are.equal("é", minimap.cut("é", 1))         -- a combining mark has no width
    assert.are.equal("", minimap.cut("", 3))
    assert.is_nil(minimap.cut("\255", 3))
  end)

  it("shows a name only for a named line with line_names = named (#638)", function()
    assert.are.equal("web", minimap.line_name("named", "web"))
    assert.are.equal("mus", minimap.line_name("named", "music"))
    assert.is_nil(minimap.line_name("off", "web"))
    assert.is_nil(minimap.line_name("named", nil))   -- a class title is no name
    assert.is_nil(minimap.line_name("named", ""))
    assert.is_nil(minimap.line_name("named", 5))
  end)

  it("cuts a name to the columns that fit the gutter's width (#704)", function()
    assert.are.equal(3, minimap.name_cols(0, 6))      -- cols = 3: unchanged
    assert.are.equal(3, minimap.name_cols(-19, 6))    -- narrower: no shrink
    assert.are.equal(3 + 6, minimap.name_cols(38, 6)) -- cols = 5: two cells of 19px
    assert.are.equal(3, minimap.name_cols(38, 0))
    assert.are.equal("mus", minimap.line_name("named", "music", minimap.name_cols(0, 6)))
    assert.are.equal("music", minimap.line_name("named", "music", minimap.name_cols(38, 6)))
    assert.are.equal("漫画", minimap.line_name("named", "漫画", 4))  -- wide = 2 each
    assert.are.equal("漫", minimap.line_name("named", "漫画", 3))
  end)

  it("lists one label a row in the hover tip, none for a bare line (#638)", function()
    assert.are.equal("2 web", minimap.tip({ { label = "2 web", title = "web" } }))
    assert.are.equal("3 a\n4 b", minimap.tip({ { label = "3 a", title = "a" }, { label = "4 b", title = "b" } }))
    assert.are.equal("4 b", minimap.tip({ { label = "3", title = "" }, { label = "4 b", title = "b" } }))
    assert.is_nil(minimap.tip({ { label = "5", title = "" } }))
    assert.is_nil(minimap.tip({}))
  end)

  it("takes the widest term for the number column (#638)", function()
    assert.are.equal(10, minimap.num_width{ min = 10, digits = 8 })
    assert.are.equal(15, minimap.num_width{ min = 10, digits = 8, name = 15 })
    assert.are.equal(20, minimap.num_width{ min = 10, digits = 8, fold = 20, name = 15 })
  end)

  it("keys change with a label, a state or a freeze", function()
    local function key(w) w.id, w.class = 1, "firefox"; return minimap.key(minimap.row({ w }, nil)) end
    local k = key({})
    assert.are_not.equal(k, key({ label = "HA" }))
    assert.are_not.equal(key({ label = "HA" }), key({ label = "GH" }))
    assert.are_not.equal(k, key({ urgent = true }))
    assert.are_not.equal(k, key({ frozen = true }))
    assert.are_not.equal(k, key({ docked = true }))
    assert.are_not.equal(k, key({ letter = "a" }))
    assert.are.equal(k, key({}))
  end)
end)

describe("minimap.text", function()
  it("reads labels, marks and +n, never titles", function()
    local ws = {
      { id = 1, class = "firefox", name = "secret", label = "HA" },
      { id = 2, class = "kitty", name = "secret" },
      { id = 3, class = "a" }, { id = 4, class = "b" },
    }
    assert.are.equal("HA/f k* +2", minimap.text(minimap.row(ws, 2, 3)))
    ws[2].letter = "a"
    assert.are.equal("HA/f k'a* a b", minimap.text(minimap.row(ws, 2)))
    assert.are.equal("", minimap.text(minimap.row({}, nil)))
  end)
end)

describe("minimap.paragraph_marks (#361)", function()
  it("marks nothing while the document is one paragraph", function()
    assert.same({ {}, {}, {} }, minimap.paragraph_marks({ "red", "red", "red" }))
    assert.same({}, minimap.paragraph_marks({}))
  end)

  it("gives each line its paragraph's ink and ends every paragraph but the last", function()
    assert.same({
      { ink = "red" }, { ink = "red", last = true },
      { ink = "blue", last = true },
      { ink = "red" }, { ink = "red" },
    }, minimap.paragraph_marks({ "red", "red", "blue", "red", "red" }))
  end)
end)

describe("minimap.fold_row (#371)", function()
  local marks = minimap.paragraph_marks({ "red", "blue", "blue", "blue", "red" })

  it("numbers manga's fold by its range", function()
    local r = minimap.fold_row("manga", 3, 6, {})
    assert.equal("3›6", r.label)
    assert.is_nil(r.chevron)
  end)

  it("puts nahui's chevron before a dashed range", function()
    local r = minimap.fold_row("nahui", 3, 6, {})
    assert.equal("3-6", r.label)
    assert.equal("›", r.chevron)
  end)

  it("takes the first line's ink and the last line's break", function()
    assert.same({ ink = "blue", last = true }, minimap.fold_row("manga", 2, 4, marks).para)
    -- the break after line 1 falls inside the fold: hidden
    assert.same({ ink = "red" }, minimap.fold_row("nahui", 1, 3, marks).para)
  end)

  it("marks nothing in a one-paragraph document", function()
    assert.same({}, minimap.fold_row("manga", 1, 2, minimap.paragraph_marks({ "red", "red" })).para)
  end)
end)

describe("minimap viewport mark (#610)", function()
  it("marks the cells on screen of a line with hidden words, never +n", function()
    local r = minimap.row(words("a", "b", "c", "d", "e", "f", "g"), 20, 6, { [20] = true, [30] = true, [70] = true })
    assert.is_true(r.view)
    assert.is_nil(r.cells[1].view)
    assert.is_true(r.cells[2].view)
    assert.is_true(r.cells[3].view)
    assert.are.equal(2, r.more)
    assert.are.equal("a b*_ c_ d e +2", minimap.text(r))
  end)
  it("leaves a line without a view alone", function()
    local r = minimap.row(words("a", "b"), 10, 6)
    assert.is_nil(r.view)
    assert.is_nil(r.cells[1].view)
    assert.are.equal("a* b", minimap.text(r))
  end)
  it("keys the mark, so a scroll repaints the row", function()
    local w = words("a", "b", "c")
    local k1 = minimap.key(minimap.row(w, 10, 6, { [10] = true }))
    local k2 = minimap.key(minimap.row(w, 10, 6, { [10] = true, [20] = true }))
    assert.are_not.equal(k1, k2)
    assert.are_not.equal(minimap.key(minimap.row(w, 10, 6)), k1)
  end)
end)

describe("minimap.label functions (#652)", function()
  local guard = require("vimado.guard")
  local rules = { { class = "firefox", label = "ff" } }

  it("asks a function with ctx before and after the rules, nil moving on", function()
    local seen
    local fn = function(ctx) seen = ctx.client; if ctx.client == "mpv-c" then return "MV" end end
    local list = { fn, rules[1] }
    assert.are.equal("MV", minimap.label(list, "mpv", "x", { client = "mpv-c" }))
    assert.are.equal("mpv-c", seen)
    assert.are.equal("ff", minimap.label(list, "firefox", "x", { client = "ff-c" }))
    assert.is_nil(minimap.label(list, "kitty", "x", { client = "k" }))
  end)

  it("runs a function for a client without a class", function()
    assert.are.equal("n", minimap.label({ function() return "n" end }, nil, nil, {}))
  end)

  it("cuts a returned label to 2 columns and ignores non-strings", function()
    assert.are.equal("ab", minimap.label({ function() return "abc" end }, "a", "", {}))
    assert.are.equal("漫", minimap.label({ function() return "漫画" end }, "a", "", {}))
    assert.is_nil(minimap.label({ function() return 3 end }, "a", "", {}))
    assert.is_nil(minimap.label({ function() return "" end }, "a", "", {}))
  end)

  it("falls back to vimado's label when a guarded function raises, toasting once", function()
    guard.reset()
    local toasts, warns = 0, 0
    local opts = { toast = function() toasts = toasts + 1 end, warn = function() warns = warns + 1 end }
    local bad = guard.wrap(function() error("boom") end, "minimap.labels[1]", opts)
    local list = { bad, rules[1] }
    assert.are.equal("ff", minimap.label(list, "firefox", "", {}))
    assert.is_nil(minimap.label(list, "kitty", "", {}))
    assert.are.equal(1, toasts)
    assert.are.equal(2, warns)
  end)
end)

describe("minimap.letter (#652)", function()
  local guard = require("vimado.guard")

  it("keeps vimado's letter for true and none for false", function()
    assert.are.equal("a", minimap.letter(true, {}, "a"))
    assert.is_nil(minimap.letter(true, {}, nil))
    assert.is_nil(minimap.letter(false, {}, "a"))
  end)

  it("takes a function's first character, false for none, nil for vimado's", function()
    assert.are.equal("x", minimap.letter(function() return "xy" end, {}, "a"))
    assert.are.equal("将", minimap.letter(function() return "将棋" end, {}, nil))
    assert.is_nil(minimap.letter(function() return false end, {}, "a"))
    assert.are.equal("a", minimap.letter(function() end, {}, "a"))
    assert.are.equal("b", minimap.letter(function(ctx) return ctx.mark:upper() == "B" and "b" end, { mark = "b" }, "b"))
  end)

  it("falls back to vimado's letter when the guarded function raises", function()
    guard.reset()
    local fn = guard.wrap(function() error("x") end, "minimap.marks", { toast = function() end, warn = function() end })
    assert.are.equal("a", minimap.letter(fn, {}, "a"))
  end)
end)

describe("minimap.badge (#705)", function()
  local t = { text_w = 5, w = 200, min_w = 11, h = 12, pad = 2, dx = 4, dy = 3 }
  local function with(over)
    local o = {}
    for k, v in pairs(t) do o[k] = v end
    for k, v in pairs(over) do o[k] = v end
    return o
  end

  it("sits 4px right of and 3px over the cell's top-right corner", function()
    assert.are.same({ x = 33, y = 17, w = 11, h = 12 }, minimap.badge({ x = 20, y = 20, w = 20, h = 20 }, t))
  end)

  it("widens for a wide glyph, a pad each side", function()
    local b = minimap.badge({ x = 20, y = 20, w = 20, h = 20 }, with({ text_w = 10 }))
    assert.are.equal(14, b.w)
    assert.are.equal(44 - 14, b.x)
  end)

  it("stays inside the widget's right edge and top", function()
    assert.are.same({ x = 39, y = 0, w = 11, h = 12 }, minimap.badge({ x = 30, y = 0, w = 20, h = 20 }, with({ w = 50 })))
  end)

  it("never starts left of the widget", function()
    assert.are.equal(0, minimap.badge({ x = 0, y = 5, w = 4, h = 4 }, with({ w = 6 })).x)
  end)

  it("scales with the density's px", function()
    local k = 14 / 11 -- touch
    local function px(n) return math.floor(n * k + 0.5) end
    local b = minimap.badge({ x = 0, y = 20, w = 25, h = 25 },
      { text_w = 6, w = 300, min_w = px(11), h = px(12), pad = px(2), dx = px(4), dy = px(3) })
    assert.are.same({ x = 25 + px(4) - px(11), y = 20 - px(3), w = px(11), h = px(12) }, b)
  end)
end)

describe("minimap ghost cells (#738)", function()
  local function ghosts()
    return { { id = 1, class = "mpv", ghost = true }, { id = 2, class = "kitty" }, { id = 3, class = "Firefox", ghost = true } }
  end

  it("keeps a minimized client's cell at its place, hollow", function()
    local r = minimap.row(ghosts(), 2)
    assert.are.equal(3, #r.cells)
    assert.is_true(r.cells[1].ghost)
    assert.is_nil(r.cells[2].ghost)
    assert.is_true(r.cells[3].ghost)
  end)

  it("makes the first word that is no ghost the master", function()
    local r = minimap.row(ghosts(), nil)
    assert.is_false(r.cells[1].master)
    assert.is_true(r.cells[2].master)
    assert.is_false(r.cells[3].master)
  end)

  it("never lights a ghost as the cursor", function()
    assert.is_false(minimap.row(ghosts(), 1).cells[1].cursor)
  end)

  it("a line of ghosts only has no master", function()
    local r = minimap.row({ { id = 1, class = "a", ghost = true }, { id = 2, class = "b", ghost = true } }, nil)
    assert.is_false(r.cells[1].master)
    assert.is_false(r.cells[2].master)
  end)

  it("counts ghosts in the slots: they fold into +n as any word", function()
    local w = {}
    for i = 1, 7 do w[i] = { id = i, class = "c", ghost = i == 7 or nil } end
    local r = minimap.row(w, nil)
    assert.are.equal(5, #r.cells)
    assert.are.equal(2, r.more)
  end)

  it("marks ghosts with ~ in the text and changes the key", function()
    local r = minimap.row(ghosts(), 2)
    assert.are.equal("~m k* ~f", minimap.text(r))
    local plain = minimap.row({ { id = 1, class = "mpv" }, { id = 2, class = "kitty" }, { id = 3, class = "Firefox" } }, 2)
    assert.are_not.equal(minimap.key(plain), minimap.key(r))
  end)
end)

describe("minimap pin board (#734)", function()
  it("takes sticky clients, never a cut one or a scratchpad", function()
    assert.is_true(minimap.on_board({ sticky = true }))
    assert.is_true(minimap.on_board({ sticky = true, minimized = true }))
    assert.is_false(minimap.on_board({ sticky = false }))
    assert.is_false(minimap.on_board({ sticky = true, hidden = true }))
    assert.is_false(minimap.on_board({ sticky = true, vimado_scratch = "term" }))
  end)

  it("shows no row when empty", function()
    assert.is_nil(minimap.board({}, nil, 6))
  end)

  it("is a row without a master, the focused sticky client lit", function()
    local r = minimap.board(words("mpv", "kitty"), 20, 6)
    assert.is_true(r.board)
    assert.is_false(r.cells[1].master)
    assert.is_false(r.cells[2].master)
    assert.is_true(r.cells[2].cursor)
    assert.are.equal("m k*", minimap.text(r))
  end)

  it("wraps and folds as a line does", function()
    local r = minimap.board(words("a", "b", "c", "d", "e", "f", "g"), 70, 6)
    assert.are.equal(5, #r.cells)
    assert.are.equal(2, r.more)
    assert.is_true(r.more_cursor)
    local rects = minimap.rects(r, { cell = 17, gap = 2, more = 17, cols = 3 })
    assert.are.equal(6, #rects)
    assert.are.equal(1, minimap.hit(rects, 0, 0))
    assert.are.equal(4, minimap.hit(rects, 0, 19))
    assert.is_nil(minimap.hit(rects, 17, 0)) -- the gap
  end)

  it("keys on the sticky set and the look, the accent only when lit", function()
    local look = { fg = "#000000", accent = "#ff0000", pin = "#111111" }
    local other = { fg = "#000000", accent = "#00ff00", pin = "#111111" }
    local r = minimap.board(words("mpv", "kitty"), nil, 6)
    assert.are.equal(minimap.board_key(r, look), minimap.board_key(r, other))
    local lit = minimap.board(words("mpv", "kitty"), 10, 6)
    assert.are_not.equal(minimap.board_key(lit, look), minimap.board_key(lit, other))
    assert.are_not.equal(minimap.board_key(r, look), minimap.board_key(minimap.board(words("mpv"), nil, 6), look))
    assert.are_not.equal(minimap.board_key(r, look), minimap.board_key(r, { fg = "#000000", accent = "#ff0000", pin = "#222222" }))
  end)

  it("folds the dog-ear into the box's top-right corner", function()
    local d = minimap.dogear(10, 4, 17, 5)
    assert.are.same({ 22, 4, 27, 4, 27, 9 }, d.cut)
    assert.are.same({ 22, 4, 27, 9, 22, 9 }, d.flap)
  end)

  it("finds the line a cell is dropped on", function()
    local t = { index = 3 }
    assert.are.equal(t, minimap.drop_line({ { widget = {} }, { widget = { vimado_line = t } }, { widget = {} } }))
    assert.is_nil(minimap.drop_line({ { widget = {} } }))
    assert.is_nil(minimap.drop_line(nil))
  end)
end)

describe("minimap raised cells (#735)", function()
  local function words()
    return { { id = 1, class = "kitty" }, { id = 2, class = "mpv", raised = true }, { id = 3, class = "Firefox", raised = true, ghost = true } }
  end

  it("raises a floating client's cell at its mod+j place", function()
    local r = minimap.row(words(), 2)
    assert.is_nil(r.cells[1].raised)
    assert.is_true(r.cells[2].raised)
    assert.are.equal(2, r.cells[2].id)
  end)

  it("never raises a ghost: a minimized client is off the page", function()
    assert.is_nil(minimap.row(words(), nil).cells[3].raised)
  end)

  it("marks raised cells with ^ in the text and changes the key", function()
    local r = minimap.row(words(), 2)
    assert.are.equal("k ^m* ~f", minimap.text(r))
    local flat = minimap.row({ { id = 1, class = "kitty" }, { id = 2, class = "mpv" }, { id = 3, class = "Firefox", ghost = true } }, 2)
    assert.are_not.equal(minimap.key(flat), minimap.key(r))
  end)

  it("lifts by an ink offset in manga, a hairline echo in nahui", function()
    local m, n = minimap.raise("manga"), minimap.raise("nahui")
    assert.are.equal("solid", m.kind)
    assert.are.equal(2, m.off)
    assert.are.equal("echo", n.kind)
    assert.are.equal(2, n.off)
    assert.are.equal(1, n.line)
    assert.is_nil(n.fg) -- the cell's ink
  end)

  it("keeps the piece and its offset copy inside the cell's box", function()
    local b = minimap.raised({ x = 10, y = 20, w = 17 }, 2)
    assert.are.same({ x = 10, y = 20, w = 15 }, b.piece)
    assert.are.same({ x = 12, y = 22, w = 15 }, b.copy)
    assert.are.equal(27, b.copy.x + b.copy.w)
  end)
end)
