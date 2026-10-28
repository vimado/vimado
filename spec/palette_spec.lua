local palette = require("vimado.palette")

describe("palette", function()
  it("exposes paper + ink tokens", function()
    assert.are.equal("#efe7d2", palette.paper)
    assert.are.equal("#14110b", palette.ink)
    assert.are.equal("#968a76", palette.ink_4)
  end)

  it("has the 8 ANSI inks", function()
    assert.are.equal("#c43d2e", palette.ansi.red)
    assert.are.equal("#2f5f97", palette.ansi.blue)
    for _, k in ipairs({"black","red","green","yellow","blue","magenta","cyan","white"}) do
      assert.is_string(palette.ansi[k])
    end
  end)

  it("computes a soft (paper-blended) variant per ink", function()
    local soft = palette.ansi_soft.red
    assert.is_string(soft)
    -- soft red sits between paper and red, so it is not equal to either
    assert.are_not.equal(palette.ansi.red, soft)
    assert.are_not.equal(palette.paper, soft)
  end)

  it("blend(red, paper, 0) == paper and blend(red, paper, 1) == red", function()
    assert.are.equal("#efe7d2", palette.blend(palette.ansi.red, palette.paper, 0))
    assert.are.equal("#c43d2e", palette.blend(palette.ansi.red, palette.paper, 1))
  end)

  it("exposes font + metric tables", function()
    assert.is_truthy(palette.fonts.mono:find("Iosevka"))
    assert.are.equal(2, palette.metrics.border_width)
  end)

  it("derives awesome's gap from the spec's visible gap", function()
    local m = palette.metrics
    assert.are.equal(m.gap, m.useless_gap * 2)
    assert.is_true(m.gap_outer >= m.gap)
  end)
end)
