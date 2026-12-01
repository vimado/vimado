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
    assert.are.equal(2, minimap.width_cells(r))
  end)

  it("an empty line is just its number", function()
    local r = minimap.row({}, nil)
    assert.are.same({}, r.cells)
    assert.are.equal(0, minimap.width_cells(r))
  end)

  it("shows CAP cells, or CAP - 1 and a +n cell", function()
    assert.is_nil(minimap.row(words("a", "b", "c"), nil).more)
    local r = minimap.row(words("a", "b", "c", "d", "e"), nil)
    assert.are.equal(2, #r.cells)
    assert.are.equal(3, r.more)
    assert.are.equal(3, minimap.width_cells(r))
  end)

  it("lights the +n cell when the cursor is past the shown ones", function()
    assert.is_true(minimap.row(words("a", "b", "c", "d"), 40).more_cursor)
    assert.is_nil(minimap.row(words("a", "b", "c", "d"), 10).more_cursor)
  end)
end)

describe("minimap.width", function()
  it("grows by one 15px cell step", function()
    assert.are.equal(21, minimap.width(0))
    assert.are.equal(36, minimap.width(1))
    assert.are.equal(66, minimap.width(3))
  end)
end)
