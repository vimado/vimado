local gutter = require("vimado.gutter")
local palette = require("vimado.palette")

describe("gutter.fit (#721)", function()
  it("is the minimum with no rows", function()
    assert.are.equal(32, gutter.fit(32, {}))
    assert.are.equal(32, gutter.fit(32, nil))
  end)

  it("is the widest row past the minimum", function()
    assert.are.equal(116, gutter.fit(32, { a = 60, b = 116, c = 78 }))
  end)

  it("never goes under the minimum", function()
    assert.are.equal(32, gutter.fit(32, { a = 20, b = 31 }))
  end)

  it("skips what is not a width", function()
    assert.are.equal(32, gutter.fit(32, { a = "99", b = false }))
  end)
end)

describe("gutter.width (#721)", function()
  it("is the width the bar was laid out at", function()
    assert.are.equal(116, gutter.width({ vimado_gutter_w = 116 }))
  end)

  it("falls back to sidebar_width before the first layout", function()
    assert.are.equal(palette.metrics.sidebar_width, gutter.width({}))
    assert.are.equal(palette.metrics.sidebar_width, gutter.width(nil))
  end)
end)

describe("gutter = \"auto\" (#765)", function()
  it("checks the knob", function()
    assert.is_nil(gutter.check(true))
    assert.is_nil(gutter.check(false))
    assert.is_nil(gutter.check("auto"))
    assert.matches("'gutter' must be", gutter.check("on"))
    assert.matches("'gutter' must be", gutter.check(1))
  end)

  it("counts only lines that hold clients", function()
    assert.are.equal(0, gutter.held({}))
    assert.are.equal(1, gutter.held({ 3, 0, 0 }))
    assert.are.equal(2, gutter.held({ 1, 0, 2 }))
  end)

  it("shows with two or more held lines", function()
    assert.is_false(gutter.want("auto", nil, 0))
    assert.is_false(gutter.want("auto", nil, 1))
    assert.is_true(gutter.want("auto", nil, 2))
  end)

  it("a pin wins over the count", function()
    assert.is_true(gutter.want("auto", true, 1))
    assert.is_false(gutter.want("auto", false, 3))
  end)

  it("true / false ignore pin and count", function()
    assert.is_true(gutter.want(true, false, 0))
    assert.is_false(gutter.want(false, true, 5))
  end)

  it("Zb pins the flip", function()
    assert.is_true(gutter.zb(nil, false, 1))
    assert.is_false(gutter.zb(nil, true, 2))
  end)

  it("Zb drops a pin auto disagrees with", function()
    assert.is_nil(gutter.zb(false, false, 2)) -- back to auto: shown
    assert.is_nil(gutter.zb(true, true, 1))   -- back to auto: hidden
  end)

  it("Zb re-pins when auto already agrees, so it always flips", function()
    assert.is_false(gutter.zb(true, true, 2))
    assert.is_true(gutter.zb(false, false, 1))
  end)
end)
