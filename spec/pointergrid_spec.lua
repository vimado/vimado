package.path = "./?.lua;./?/init.lua;" .. package.path
local grid = require("vimado.pointergrid")

describe("vimado.pointergrid (#166)", function()
  local screen = { x = 0, y = 0, w = 1200, h = 900 }

  it("tiles an odd-sized rect exactly, centres floor", function()
    local odd = { x = 7, y = 3, w = 101, h = 50 }
    local s = grid.start(odd)
    local area = 0
    for _, c in ipairs(grid.cells(s)) do
      area = area + c.w * c.h
      assert.equal(math.floor(c.x), c.x)
      assert.equal(math.floor(c.w), c.w)
    end
    assert.equal(101 * 50, area)
    local cx, cy = grid.center(odd)
    assert.are.same({ 57, 28 }, { cx, cy })
  end)

  it("maps the nine keys to a 3x3 grid", function()
    local s = grid.start(screen)
    local want = { u = { 200, 150 }, i = { 600, 150 }, o = { 1000, 150 },
                   j = { 200, 450 }, k = { 600, 450 }, l = { 1000, 450 },
                   m = { 200, 750 }, [","] = { 600, 750 }, ["."] = { 1000, 750 } }
    for key, xy in pairs(want) do
      local _, x, y = grid.narrow(s, key)
      assert.are.same(xy, { x, y }, key)
    end
  end)

  it("narrows into the picked cell, recursively", function()
    local s = grid.start(screen)
    s = grid.narrow(s, "o")   -- top right: x 800..1200, y 0..300
    assert.are.same({ x = 800, y = 0, w = 400, h = 300 }, s.rect)
    local s2, x, y = grid.narrow(s, "m")  -- its bottom left
    assert.are.same({ x = 800, y = 200, w = 133, h = 100 }, s2.rect)
    assert.are.same({ 866, 250 }, { x, y })
    assert.are.equal(2, s2.depth)
  end)

  it("offsets by the screen origin (a second head)", function()
    local s = grid.start({ x = 1920, y = 100, w = 1200, h = 900 })
    local _, x, y = grid.narrow(s, "k")
    assert.are.same({ 2520, 550 }, { x, y })
  end)

  it("tiles the rect exactly, odd sizes included", function()
    local s = grid.start({ x = 5, y = 7, w = 100, h = 101 })
    local area = 0
    for _, c in ipairs(grid.cells(s)) do area = area + c.w * c.h end
    assert.are.equal(100 * 101, area)
  end)

  it("accepts punctuation keys by keysym name", function()
    assert.are.same({ grid.narrow(grid.start(screen), ",") }, { grid.narrow(grid.start(screen), "comma") })
    assert.is_true(grid.is_key("period"))
    assert.is_false(grid.is_key("q"))
    assert.is_nil(grid.narrow(grid.start(screen), "q"))
  end)

  it("stops narrowing at the minimum cell size but still moves the pick", function()
    local s = grid.start({ x = 0, y = 0, w = 60, h = 60 })
    local n, x, y = grid.narrow(s, "u", 25)  -- cells are 20px: below the minimum
    assert.is_true(n.at_min)
    assert.are.same(s.rect, n.rect)
    assert.are.same({ 10, 10 }, { x, y })
    local n2 = grid.narrow(s, "u", 20)
    assert.is_false(n2.at_min)
    assert.are.equal(20, n2.rect.w)
  end)

  it("lists the grid strokes", function()
    local l = grid.lines(grid.start({ x = 50, y = 50, w = 300, h = 300 }), 2, 1)
    assert.are.equal(8, #l)
    assert.are.same({ x = 0, y = 0, w = 300, h = 2 }, l[1])
    assert.are.same({ x = 100, y = 0, w = 1, h = 300 }, l[5])  -- idiv(300, 3) - idiv(1, 2)
  end)
end)

describe("vimado.pointer keytable (#166)", function()
  local kt = require("vimado.pointer").keytable()

  it("binds the nine cell keys, also by keysym name", function()
    for _, row in ipairs(grid.ROWS) do
      for _, key in ipairs(row) do assert.is_table(kt[key], key) end
    end
    assert.equal(kt[","], kt.comma)
    assert.equal(kt["."], kt.period)
    assert.equal(kt["/"], kt.slash)
  end)

  it("clicks on space, Enter and r, and each click leaves the mode", function()
    for _, key in ipairs({ "space", "Return", "r" }) do assert.is_true(kt[key].exit, key) end
    assert.is_nil(kt.k.exit)
  end)
end)
