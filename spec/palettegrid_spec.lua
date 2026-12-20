local grid = require("vimado.palettegrid")
local body = require("vimado.palettebody")

local function items(n)
  local out = {}
  for i = 1, n do out[i] = { label = "app" .. i } end
  return out
end

describe("palettegrid", function()
  local c = { w = 100, h = 80, gap = 4 }

  describe("knob", function()
    it("takes a view or a table by source", function()
      assert.is_nil(grid.check("grid"))
      assert.is_nil(grid.check("list"))
      assert.is_nil(grid.check({ launcher = "grid", dmenu = "list" }))
      assert.is_nil(grid.check({}))
    end)

    it("refuses other views, sources and types", function()
      assert.matches("must be one of: grid, list", grid.check("tiles"))
      assert.matches("unknown key 'palette.view.apps'", grid.check({ apps = "grid" }))
      assert.matches("'palette.view.media' must be one of", grid.check({ media = true }))
      assert.matches("string or a table", grid.check(3))
    end)

    it("picks the source's view; no source is a list", function()
      assert.is_true(grid.grid("grid", "dmenu"))
      assert.is_false(grid.grid("grid", nil))
      assert.is_false(grid.grid("list", "launcher"))
      assert.is_true(grid.grid({ launcher = "grid" }, "launcher"))
      assert.is_false(grid.grid({ launcher = "grid" }, "media"))
    end)
  end)

  it("sizes the cell by density and px", function()
    local double = function(n) return 2 * n end
    assert.are.same({ w = 256, h = 176, gap = 8 }, grid.cell("normal", double))
    assert.are.same({ w = 160, h = 112, gap = 6 }, grid.cell("touch", function(n) return n end))
    assert.are.same({ w = 128, h = 88, gap = 4 }, grid.cell("nope", function(n) return n end))
  end)

  describe("columns and width", function()
    it("fits cells and gaps, at least one", function()
      assert.are.equal(3, grid.columns(308, c))
      assert.are.equal(2, grid.columns(307, c))
      assert.are.equal(1, grid.columns(10, c))
    end)

    it("widens the card up to 8 columns, never under the list's width", function()
      -- 8 cells: 800 + 28 gaps + 2 * 16 pad
      assert.are.equal(860, grid.card_width(2000, 560, 16, c))
      -- 5 columns fit in 560 - 32
      assert.are.equal(560, grid.card_width(560, 560, 16, c))
      assert.are.equal(400, grid.card_width(400, 560, 16, c))
      assert.are.equal(756, grid.card_width(760, 560, 16, c))
    end)

    it("centres the columns in the inner width", function()
      local cols, x0 = grid.fit(560, 16, c)
      assert.are.equal(5, cols)
      assert.are.equal(math.floor((560 - 516) / 2), x0)
      cols = grid.fit(5000, 16, c)
      assert.are.equal(grid.MAX_COLS, cols)
    end)
  end)

  describe("lines", function()
    local groups = {
      { title = "apps", items = items(5) },
      { title = "more", items = items(2) },
    }

    it("fills rows of cols cells row-major; each group starts a row", function()
      local lines, sel_line, n = grid.lines(groups, 6, 3)
      assert.are.equal(7, n)
      assert.are.equal(groups[1], lines[1].group)
      assert.are.same({ 1, 2, 3 }, { lines[2].cells[1].index, lines[2].cells[2].index, lines[2].cells[3].index })
      assert.are.equal(2, #lines[3].cells)
      assert.are.equal("app5", lines[3].cells[2].it.label)
      assert.is_true(lines[4].sep)
      assert.are.equal(groups[2], lines[5].group)
      assert.are.equal(6, lines[6].cells[1].index)
      assert.are.equal(6, sel_line)
    end)

    it("scrolls and places with palettebody", function()
      local lines, sel_line = grid.lines({ { title = "apps", items = items(30) } }, 30, 4)
      local top = body.scroll(1, sel_line, 3)
      assert.are.equal(#lines - 2, top)
      local placed, h = body.place(lines, top, 3, function() return 84 end)
      assert.are.equal(3, #placed)
      assert.are.equal(252, h)
    end)
  end)

  describe("move", function()
    -- 1 2 3 / 4 5 | sep | title | 6 7
    local lines = grid.lines({ { title = "a", items = items(5) }, { title = "b", items = items(2) } }, 1, 3)

    it("steps left and right in rank order, across rows, clamped", function()
      assert.are.equal(4, grid.move(lines, 3, "right"))
      assert.are.equal(3, grid.move(lines, 4, "left"))
      assert.are.equal(1, grid.move(lines, 1, "left"))
      assert.are.equal(7, grid.move(lines, 7, "right"))
    end)

    it("keeps the column up and down, clamped to a short row, across groups", function()
      assert.are.equal(5, grid.move(lines, 2, "down"))
      assert.are.equal(5, grid.move(lines, 3, "down"))
      assert.are.equal(7, grid.move(lines, 5, "down"))
      assert.are.equal(4, grid.move(lines, 6, "up"))
      assert.are.equal(2, grid.move(lines, 2, "up"))
      assert.are.equal(7, grid.move(lines, 7, "down"))
    end)

    it("leaves an unknown selection alone", function()
      assert.are.equal(99, grid.move(lines, 99, "down"))
    end)
  end)

  describe("hit", function()
    local lines = grid.lines({ { title = "a", items = items(5) } }, 1, 3)
    local placed = body.place(lines, 1, 3, function(l) return l.group and 20 or 84 end)

    it("finds the cell under x in the row under y", function()
      local p = body.hit(placed, 30)
      assert.are.equal(1, grid.hit_x(p, 10, 10, c).index)
      assert.are.equal(2, grid.hit_x(p, 114, 10, c).index)
      assert.are.equal(4, grid.hit_x(body.hit(placed, 110), 20, 10, c).index)
      assert.are.equal(5, grid.hit_x(body.hit(placed, 110), 120, 10, c).index)
    end)

    it("misses gaps, margins, empty slots and titles", function()
      assert.is_nil(grid.hit_x(body.hit(placed, 30), 111, 10, c))
      assert.is_nil(grid.hit_x(body.hit(placed, 30), 5, 10, c))
      assert.is_nil(grid.hit_x(body.hit(placed, 110), 230, 10, c))
      assert.is_nil(grid.hit_x(body.hit(placed, 5), 20, 10, c))
      assert.is_nil(grid.hit_x(nil, 20, 10, c))
    end)

    it("places cells by column", function()
      assert.are.equal(10, grid.cell_x(1, 10, c))
      assert.are.equal(218, grid.cell_x(3, 10, c))
    end)
  end)
end)
