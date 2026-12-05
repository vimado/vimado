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
    assert.are.same({ { id = 10, text = "k", master = true, cursor = false },
                      { id = 20, text = "f", master = false, cursor = true } }, r.cells)
    assert.is_nil(r.more)
  end)

  it("an empty line is just its number", function()
    local r = minimap.row({}, nil)
    assert.are.same({}, r.cells)
  end)

  it("shows CAP cells, or CAP - 1 and a +n cell", function()
    assert.is_nil(minimap.row(words("a", "b", "c"), nil).more)
    local r = minimap.row(words("a", "b", "c", "d", "e"), nil)
    assert.are.equal(2, #r.cells)
    assert.are.equal(3, r.more)
  end)

  it("lights the +n cell when the cursor is past the shown ones", function()
    assert.is_true(minimap.row(words("a", "b", "c", "d"), 40).more_cursor)
    assert.is_nil(minimap.row(words("a", "b", "c", "d"), 10).more_cursor)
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
    local more = key(words("a", "b", "c", "d"), nil)
    assert.are_not.equal(more, key(words("a", "b", "c", "d", "e"), nil))
    assert.are_not.equal(more, key(words("a", "b", "c", "d"), 40))
  end)
end)

describe("minimap.rects", function()
  local t = { cell = 13, gap = 2, more = 18 }

  it("lays the cells left to right, a gap apart, the +n cell last and wider", function()
    local r = minimap.rects(minimap.row(words("a", "b", "c", "d"), nil), t)
    assert.are.same({ { x = 0, w = 13 }, { x = 15, w = 13 }, { x = 30, w = 18, more = true } }, { r[1], r[2], r[3] })
    assert.are.equal(48, r.width)
  end)

  it("is empty and zero wide for a line without words", function()
    local r = minimap.rects(minimap.row({}, nil), t)
    assert.are.equal(0, #r)
    assert.are.equal(0, r.width)
  end)
end)

describe("minimap.hit", function()
  local r = minimap.rects(minimap.row(words("a", "b", "c", "d"), nil), { cell = 13, gap = 2, more = 18 })

  it("maps a point to the cell under it", function()
    assert.are.equal(1, minimap.hit(r, 0))
    assert.are.equal(1, minimap.hit(r, 12.5))
    assert.are.equal(2, minimap.hit(r, 15))
    assert.are.equal(3, minimap.hit(r, 47))
  end)

  it("is nil in a gap and past the last cell", function()
    assert.is_nil(minimap.hit(r, 14))
    assert.is_nil(minimap.hit(r, 48))
    assert.is_nil(minimap.hit(r, -1))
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
  end)

  it("keys change with a label, a state or a freeze", function()
    local function key(w) w.id, w.class = 1, "firefox"; return minimap.key(minimap.row({ w }, nil)) end
    local k = key({})
    assert.are_not.equal(k, key({ label = "HA" }))
    assert.are_not.equal(key({ label = "HA" }), key({ label = "GH" }))
    assert.are_not.equal(k, key({ urgent = true }))
    assert.are_not.equal(k, key({ frozen = true }))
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
    assert.are.equal("HA/f k* +2", minimap.text(minimap.row(ws, 2)))
    assert.are.equal("", minimap.text(minimap.row({}, nil)))
  end)
end)
