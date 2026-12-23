local dock = require("vimado.dock")

local function knob(t)
  local cfg = { size = 1 / 3, snap = false }
  for k, v in pairs(t or {}) do cfg[k] = v end
  return cfg
end

describe("dock.check", function()
  it("takes the default", function() assert.is_nil(dock.check({}, knob())) end)
  it("names an unknown key", function()
    assert.matches("unknown key 'dock.snp'", dock.check({ snp = true }, knob()))
  end)
  it("takes snap as a boolean (#653)", function()
    assert.is_nil(dock.check({ snap = true }, knob{ snap = true }))
    for _, v in ipairs({ "yes", 1, 8 }) do
      assert.matches("'dock.snap' must be true or false", dock.check({ snap = v }, knob{ snap = v }))
    end
  end)
  it("refuses a bad size", function()
    for _, n in ipairs({ 0, 1, -1, "0.3", 0 / 0 }) do
      assert.matches("'dock.size' must be a number", dock.check({}, knob{ size = n }))
    end
  end)
end)

-- the prototype's screen (ADR 0028): 1280x1024, gutter 40 px, top bar 28 px, border 2 px
local screen = { x = 0, y = 0, width = 1280, height = 1024 }
local area = { x = 40, y = 28, width = 1240, height = 996 }

describe("dock.geometry and dock.strut", function()
  it("docks left flush to the workarea, strut to the far edge incl. border", function()
    local g = dock.geometry("left", area, 404, 2)
    assert.same({ x = 40, y = 28, width = 400, height = 992 }, g)
    assert.equals(444, dock.strut("left", g, 2, screen))  -- 40 + 400 + 2 * 2
  end)
  it("docks right, top and bottom", function()
    local r = dock.geometry("right", area, 404, 2)
    assert.same({ x = 876, y = 28, width = 400, height = 992 }, r)
    assert.equals(1280 - 876, dock.strut("right", r, 2, screen))
    local t = dock.geometry("top", area, 204, 2)
    assert.same({ x = 40, y = 28, width = 1236, height = 200 }, t)
    assert.equals(28 + 200 + 4, dock.strut("top", t, 2, screen))
    local b = dock.geometry("bottom", area, 204, 2)
    assert.same({ x = 40, y = 820, width = 1236, height = 200 }, b)
    assert.equals(1024 - 820, dock.strut("bottom", b, 2, screen))
  end)
  it("measures struts from the screen edge on a screen off the origin", function()
    local sg = { x = 1280, y = 0, width = 800, height = 600 }
    local g = dock.geometry("left", { x = 1280, y = 0, width = 800, height = 600 }, 304, 2)
    assert.equals(304, dock.strut("left", g, 2, sg))
  end)
  it("docks right beside a right gutter, its strut past the gutter's (#706)", function()
    -- a 32px gutter on the right: the workarea ends at 1248, a left dock meets the screen edge
    local wa = { x = 0, y = 28, width = 1248, height = 996 }
    local r = dock.geometry("right", wa, 404, 2)
    assert.same({ x = 844, y = 28, width = 400, height = 992 }, r)
    assert.equals(1280 - 844, dock.strut("right", r, 2, screen))
    assert.equals(404, dock.strut("left", dock.geometry("left", wa, 404, 2), 2, screen))
  end)
  it("clamps the extent to the area", function()
    assert.equals(1240 - 4, dock.geometry("left", area, 5000, 2).width)
    assert.equals(1, dock.geometry("left", area, 0, 0).width)
  end)
  it("sets one strut", function()
    assert.same({ left = 444, right = 0, top = 0, bottom = 0 }, dock.struts("left", 444))
    assert.same({ left = 0, right = 0, top = 0, bottom = 0 }, dock.struts())
  end)
  it("refuses an unknown edge", function()
    assert.has_error(function() dock.geometry("middle", area, 100, 0) end)
  end)
end)

describe("dock.extent and dock.fraction", function()
  it("round-trips a size", function()
    local e = dock.extent({ width = 400, height = 900 }, "left", 2)
    assert.equals(404, e)
    local f = dock.fraction(e, "left", area)
    assert.equals(e, dock.extent_of(f, "left", area))
  end)
  it("takes a third of the axis", function()
    assert.equals(413, dock.extent_of(1 / 3, "left", area))
    assert.equals(332, dock.extent_of(1 / 3, "top", area))
  end)
end)

describe("dock.resize", function()
  local geo = { x = 40, y = 28, width = 400, height = 992 }
  it("widens and narrows a left dock at its fixed edge", function()
    assert.same({ x = 40, y = 28, width = 420, height = 992 }, dock.resize(geo, "left", "right", 1, 20, 60, 2))
    assert.same({ x = 40, y = 28, width = 340, height = 992 }, dock.resize(geo, "left", "left", 3, 20, 60, 2))
  end)
  it("keeps a right dock's far edge", function()
    local r = { x = 876, y = 28, width = 400, height = 992 }
    local w = dock.resize(r, "right", "right", 1, 20, 60, 2)
    assert.same({ x = 856, width = 420 }, { x = w.x, width = w.width })
    local n = dock.resize(r, "right", "left", 1, 20, 60, 2)
    assert.same({ x = 896, width = 380 }, { x = n.x, width = n.width })
  end)
  it("anchors a bottom dock at the bottom", function()
    local b = { x = 40, y = 820, width = 1236, height = 200 }
    local g = dock.resize(b, "bottom", "down", 1, 20, 60, 2)
    assert.same({ y = 800, height = 220 }, { y = g.y, height = g.height })
  end)
  it("never goes below the minimum, nor below an already smaller size", function()
    assert.equals(60, dock.resize(geo, "left", "left", 99, 20, 60, 2).width)
    assert.equals(40, dock.resize({ x = 40, y = 0, width = 40, height = 10 }, "left", "left", 1, 20, 60, 2).width)
  end)
  it("ignores the perpendicular keys", function()
    assert.same(geo, dock.resize(geo, "left", "up", 1, 20, 60, 2))
    assert.same(geo, dock.resize(geo, "top", "right", 1, 20, 60, 2))
  end)
end)

describe("dock state", function()
  it("round-trips", function()
    local st = dock.decode(dock.encode({ edge = "right", fraction = 1 / 3, seq = 4, extent = 379 }))
    assert.equals(379, st.extent)
    assert.equals("right", st.edge)
    assert.is_true(math.abs(st.fraction - 1 / 3) < 1e-4)
    assert.equals(4, st.seq)
  end)
  it("reads nothing from an empty or malformed value", function()
    for _, v in ipairs({ "", "left", "middle:0.3:1", "left:x:1:0", "left:0.3:1", 5 }) do assert.is_nil(dock.decode(v)) end
    assert.is_nil(dock.decode(nil))
  end)
  it("clamps a fraction a hand edit pushed out", function()
    assert.equals(0.95, dock.decode("left:7:1:0").fraction)
    assert.is_nil(dock.decode("left:0.3:1:0").extent)
  end)
  it("places the first dock first and numbers the next", function()
    local list = { { key = "b", st = { seq = 2 } }, { key = "a", st = { seq = 1 } } }
    assert.equals("a", dock.order(list)[1].key)
    assert.equals(3, dock.next_seq(list))
    assert.equals(1, dock.next_seq({}))
  end)
  it("leaves a fullscreen or maximized client alone", function()
    assert.is_true(dock.skips({ fullscreen = true }))
    assert.is_true(dock.skips({ maximized_vertical = true }))
    assert.is_false(dock.skips({}))
  end)
end)

-- mouse snap (#653): the prototype's screen and workarea, 8 px (awful's default distance)
describe("dock.snap_edge", function()
  local areas = { area, screen }
  local function edge(x, y, w, h) return dock.snap_edge({ x = x, y = y, width = w, height = h }, 2, areas, 8) end
  it("finds the workarea's edge a drop is within the distance of", function()
    assert.are.equal("left", edge(44, 300, 400, 300))      -- 4 px from the workarea's left (x 40)
    assert.are.equal("right", edge(872, 300, 400, 300))    -- outer right 1276: 4 px short of 1280
    assert.are.equal("top", edge(300, 30, 400, 300))
    assert.are.equal("bottom", edge(300, 716, 400, 300))
  end)
  it("takes the screen's edge too", function()
    assert.are.equal("left", edge(2, 300, 400, 300))       -- 2 px from the screen's x 0, 38 from the workarea's
    assert.are.equal("top", edge(300, 3, 400, 300))
  end)
  it("counts the border: the outer rect is what meets the edge", function()
    assert.are.equal("left", edge(48, 300, 400, 300))      -- exactly 8 px: within
    assert.is_nil(edge(49, 300, 400, 300))                 -- 9 px: not
  end)
  it("is nil away from every edge", function()
    assert.is_nil(edge(300, 300, 400, 300))
  end)
  it("does not take a client dragged far past an edge", function()
    assert.is_nil(dock.snap_edge({ x = -300, y = 300, width = 400, height = 300 }, 2, { screen }, 8))
    assert.are.equal("left", dock.snap_edge({ x = -5, y = 300, width = 400, height = 300 }, 2, { screen }, 8))
  end)
  it("picks the nearest edge, a tie left, right, top, bottom", function()
    assert.are.equal("top", edge(60, 29, 400, 300))        -- left 20 away, top 1
    assert.are.equal("left", edge(44, 32, 400, 300))       -- 4 and 4
  end)
  it("takes a nearer edge of the screen over a farther one of the workarea", function()
    assert.are.equal("left", dock.snap_edge({ x = 1, y = 300, width = 400, height = 300 }, 2, areas, 8))
  end)
end)

-- a mouse drop (#669): a left dock placed at x 40, 400 wide (outer right 444), 8 px distance
describe("dock.drop", function()
  local areas = { { x = 450, y = 28, width = 830, height = 772 }, screen }
  local placed = { x = 40, y = 28, width = 396, height = 764 }
  local function drop(own, x, y, snap)
    return dock.drop(own, { x = x, y = y, width = 396, height = 764 }, own and placed, 2, areas, 8, snap)
  end
  it("keeps a dock dropped near where it was placed, snap or not", function()
    assert.is_nil(drop("left", 48, 40, false))
    assert.is_nil(drop("left", 40, 28, true))
  end)
  it("undocks a dock dropped away from its edge, whatever snap says", function()
    assert.are.equal("undock", drop("left", 300, 300, false))
    assert.are.equal("undock", drop("left", 300, 300, true))
  end)
  it("measures the dock's own axis for each edge", function()
    local function at(edge, p, x, y)
      return dock.drop(edge, { x = x, y = y, width = p.width, height = p.height }, p, 2, areas, 8, false)
    end
    assert.is_nil(at("right", { x = 880, y = 28, width = 396, height = 764 }, 884, 100))
    assert.are.equal("undock", at("right", { x = 880, y = 28, width = 396, height = 764 }, 500, 100))
    assert.is_nil(at("top", { x = 40, y = 28, width = 1200, height = 300 }, 400, 30))
    assert.are.equal("undock", at("bottom", { x = 40, y = 400, width = 1200, height = 300 }, 40, 100))
  end)
  it("docks it to another edge it was dropped at when snapping", function()
    assert.are.equal("right", dock.drop("left", { x = 884, y = 100, width = 396, height = 764 }, placed, 2, areas, 8, true))
  end)
  it("leaves a client that is no dock to the snap knob", function()
    assert.are.equal("left", drop(nil, 4, 300, true))
    assert.is_nil(drop(nil, 4, 300, false))
    assert.is_nil(drop(nil, 300, 300, true))
  end)
end)

describe("dock.grow (#742)", function()
  local area = { x = 60, y = 28, width = 800, height = 600 }
  it("moves the edge out by n px, in for a negative n", function()
    assert.are.same({ x = 20, y = 28, width = 840, height = 600 }, dock.grow(area, "left", 40))
    assert.are.same({ x = 60, y = 28, width = 840, height = 600 }, dock.grow(area, "right", 40))
    assert.are.same({ x = 60, y = 8, width = 800, height = 620 }, dock.grow(area, "top", 20))
    assert.are.same({ x = 60, y = 28, width = 800, height = 500 }, dock.grow(area, "bottom", -100))
  end)
  it("leaves the area it is given as it was", function()
    dock.grow(area, "left", 40)
    assert.are.same({ x = 60, y = 28, width = 800, height = 600 }, area)
  end)
end)
