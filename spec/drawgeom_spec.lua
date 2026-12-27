local G = require("vimado.drawgeom")

describe("drawgeom.dot", function()
  it("fills to the box edge", function()
    assert.same({ 3, 3, 3 }, { G.dot(6, 6) })
  end)
  it("keeps a ring's stroke inside the box", function()
    assert.same({ 3, 3, 2.5 }, { G.dot(6, 6, 1) })
  end)
  it("uses the shorter side", function()
    assert.same({ 5, 2, 2 }, { G.dot(10, 4) })
  end)
end)

describe("drawgeom.valign", function()
  it("sets a text in its box as awesome's textbox does", function()
    assert.equal(0, G.valign("top", 17, 13))
    assert.equal(2, G.valign("center", 17, 13))
    assert.equal(4, G.valign("bottom", 17, 13))
  end)
end)

describe("drawgeom.rule_y", function()
  it("is the middle of the box (the palette's solid and dashed rules)", function()
    assert.equal(0.75, G.rule_y(1.5))
    assert.equal(3.5, G.rule_y(7))
  end)
end)

describe("drawgeom.unit_fit", function()
  it("scales a square drawing to a square box without a shift", function()
    assert.same({ 0, 0, 0.5 }, { G.unit_fit(14, 14, 28) })
  end)
  it("centres it on the longer side", function()
    assert.same({ 6, 0, 1 }, { G.unit_fit(36, 24, 24) })
  end)
end)

describe("drawgeom the launcher mark (#848)", function()
  it("has the design's manga ビ: a stroked body and two filled ticks", function()
    assert.equal(24, G.MARK_UNIT)
    -- M3.82 5.45V19.09H18.55 and M3.82 12.55H13.09
    assert.same({
      { { 3.82, 5.45 }, { 3.82, 19.09 }, { 18.55, 19.09 } },
      { { 3.82, 12.55 }, { 13.09, 12.55 } },
    }, G.MARK_BODY)
    -- M12.4 2.18H14.9L16.6 8.73H14.1Z and M17.3 2.18H19.8L21.5 8.73H19Z
    assert.same({
      { { 12.4, 2.18 }, { 14.9, 2.18 }, { 16.6, 8.73 }, { 14.1, 8.73 } },
      { { 17.3, 2.18 }, { 19.8, 2.18 }, { 21.5, 8.73 }, { 19, 8.73 } },
    }, G.MARK_TICKS)
  end)

  it("keeps the ticks two px apart and two px off the body at 22 px", function()
    local s = 22 / G.MARK_UNIT
    local left, right = G.MARK_TICKS[1], G.MARK_TICKS[2]
    assert.is_true((right[1][1] - left[2][1]) * s >= 2)
    local top = G.MARK_BODY[2][1][2] - G.mark_stroke(s) / s / 2 -- the middle bar's top edge
    assert.is_true((top - left[3][2]) * s >= 2)
  end)

  it("snaps the heavy 3.5u stroke to whole px, never below 2", function()
    -- the design's 22 / 28 / 36 px marks -> 3 / 4 / 5 px
    assert.equal(3, G.mark_stroke(22 / 24))
    assert.equal(4, G.mark_stroke(28 / 24))
    assert.equal(5, G.mark_stroke(36 / 24))
    assert.equal(2, G.mark_stroke(0.2))
  end)
end)

describe("drawgeom.spark_bars", function()
  it("puts the newest bar on the right, standing on the bottom", function()
    local bars = G.spark_bars({ 4, 12 }, 3, 2, 1, 12)
    assert.same({ { 3, 8, 2, 4 }, { 6, 0, 2, 12 } }, bars)
  end)
  it("draws nothing without samples", function()
    assert.same({}, G.spark_bars({}, 15, 2, 1, 12))
  end)
  it("sizes the box for n slots", function()
    assert.equal(44, G.spark_width(15, 2, 1))
  end)
end)

describe("drawgeom.center", function()
  it("centres a short title over the whole bar, not the gap between groups", function()
    -- 400 wide, nothing left, 72px of controls right: still centred at 200
    local x, w = G.center(400, 0, 72, 100, 6)
    assert.are.equal(100, w)
    assert.are.equal(150, x)
  end)

  it("cuts a long title to the room the wider group leaves on both sides", function()
    local x, w = G.center(400, 10, 72, 1000, 6)
    assert.are.equal(400 - 2 * 78, w)
    assert.are.equal(78, x)
  end)

  it("never goes negative on a bar narrower than its groups", function()
    local x, w = G.center(100, 0, 72, 50, 6)
    assert.are.equal(0, w)
    assert.are.equal(50, x)
  end)
end)

describe("drawgeom.tilted", function()
  local function near(want, ...)
    for i, v in ipairs({ ... }) do assert.near(want[i], v, 1e-9) end
  end
  it("keeps an unturned box", function()
    near({ -1, -2, 3, 4 }, G.tilted(-1, -2, 3, 4, 0))
  end)
  it("turns clockwise around the origin", function()
    near({ -2, 0, 0, 10 }, G.tilted(0, 0, 10, 2, math.pi / 2))
  end)
  it("lifts the tail on a negative angle", function()
    local s, c = math.sin(math.rad(15)), math.cos(math.rad(15))
    near({ -0, -100 * s, 100 * c + 10 * s, 10 * c }, G.tilted(0, 0, 100, 10, -math.rad(15)))
  end)
end)
