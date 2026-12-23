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
