local bsp = require("vimado.bsp")

local AREA = { x = 0, y = 0, width = 1000, height = 600 }

local function rect(x, y, w, h) return { x = x, y = y, width = w, height = h } end

-- grow a tree window by window, each new one focused (as awesome does)
local function grow(n, area, ratio)
  local tree, ids = nil, {}
  for i = 1, n do
    ids[i] = i
    tree = bsp.sync(tree, ids, i - 1, area or AREA, ratio)
  end
  return tree, ids
end

local function area_of(rs)
  local sum = 0
  for _, r in pairs(rs) do sum = sum + r.width * r.height end
  return sum
end

local function overlap(p, q)
  return p.x < q.x + q.width and q.x < p.x + p.width and p.y < q.y + q.height and q.y < p.y + p.height
end

describe("vimado.bsp", function()
  it("is empty without windows", function()
    assert.is_nil(bsp.sync(nil, {}, nil, AREA))
    assert.same({}, bsp.rects(nil, AREA))
  end)

  it("gives one window the whole area", function()
    local tree = bsp.sync(nil, { 7 }, nil, AREA)
    assert.same({ [7] = rect(0, 0, 1000, 600) }, bsp.rects(tree, AREA))
  end)

  it("splits the focused window along its longer side, new one second", function()
    local tree = grow(4)
    assert.same({
      [1] = rect(0, 0, 500, 600),
      [2] = rect(500, 0, 500, 300),
      [3] = rect(500, 300, 250, 300),
      [4] = rect(750, 300, 250, 300),
    }, bsp.rects(tree, AREA))
  end)

  it("stacks first on a portrait screen", function()
    local tall = { x = 0, y = 0, width = 600, height = 1000 }
    local tree = grow(2, tall)
    assert.same({ [1] = rect(0, 0, 600, 500), [2] = rect(0, 500, 600, 500) }, bsp.rects(tree, tall))
  end)

  it("splits the focused leaf, not the newest", function()
    local tree, ids = grow(3)
    ids[4] = 4
    tree = bsp.sync(tree, ids, 1, AREA)
    local rs = bsp.rects(tree, AREA)
    assert.same(rect(0, 0, 500, 300), rs[1])
    assert.same(rect(0, 300, 500, 300), rs[4])
  end)

  it("falls back to the last leaf when the focus isn't in the tree", function()
    local tree, ids = grow(2)
    ids[3] = 3
    tree = bsp.sync(tree, ids, 99, AREA)
    assert.same(rect(500, 300, 500, 300), bsp.rects(tree, AREA)[3])
  end)

  it("chains several new windows: each splits the one before", function()
    local tree = bsp.sync(nil, { 1, 2, 3 }, nil, AREA)
    assert.same(bsp.rects(grow(3), AREA), bsp.rects(tree, AREA))
  end)

  it("gives a closed window's space to its sibling", function()
    local tree = grow(4)
    tree = bsp.sync(tree, { 1, 2, 4 }, 4, AREA)
    local rs = bsp.rects(tree, AREA)
    assert.same(rect(500, 300, 500, 300), rs[4])
    assert.same(rect(500, 0, 500, 300), rs[2])
  end)

  it("promotes a whole subtree when a root child closes", function()
    local tree = grow(4)
    tree = bsp.sync(tree, { 2, 3, 4 }, 4, AREA)
    assert.same({
      [2] = rect(0, 0, 1000, 300),
      [3] = rect(0, 300, 500, 300),
      [4] = rect(500, 300, 500, 300),
    }, bsp.rects(tree, AREA))
  end)

  it("empties when the last window closes", function()
    assert.is_nil(bsp.sync(grow(1), {}, nil, AREA))
  end)

  it("swaps two leaves' places", function()
    local tree = grow(3)
    local before = bsp.rects(tree, AREA)
    bsp.swap(tree, 1, 3)
    local after = bsp.rects(tree, AREA)
    assert.same(before[1], after[3])
    assert.same(before[3], after[1])
    assert.same(before[2], after[2])
    bsp.swap(tree, 1, 42)
    assert.same(after, bsp.rects(tree, AREA))
  end)

  it("sizes the root split by the master width, clamped", function()
    local tree = grow(2)
    assert.same(rect(0, 0, 700, 600), bsp.rects(tree, AREA, 0.7)[1])
    assert.same(rect(0, 0, 950, 600), bsp.rects(tree, AREA, 2)[1])
  end)

  it("tiles the area exactly, on odd sizes too", function()
    local odd = { x = 3, y = 5, width = 1001, height = 607 }
    local tree = grow(7, odd, 0.37)
    local rs = bsp.rects(tree, odd, 0.37)
    assert.equal(odd.width * odd.height, area_of(rs))
    for i, p in pairs(rs) do
      assert.is_true(p.x >= odd.x and p.y >= odd.y)
      assert.is_true(p.x + p.width <= odd.x + odd.width and p.y + p.height <= odd.y + odd.height)
      for j, q in pairs(rs) do
        if i ~= j then assert.is_false(overlap(p, q), i .. "/" .. j) end
      end
    end
  end)

  it("knows its leaves", function()
    local tree = grow(3)
    assert.is_true(bsp.has(tree, 2))
    assert.is_false(bsp.has(tree, 4))
    assert.is_false(bsp.has(nil, 1))
  end)
end)
