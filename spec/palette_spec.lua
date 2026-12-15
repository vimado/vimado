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

  it("resolves the font roles per skin (#477)", function()
    palette.apply("nahui-midnight")
    assert.is_truthy(palette.fonts.mono:find("JetBrains Mono", 1, true))
    assert.is_truthy(palette.fonts.ui:find("Inter Tight", 1, true))
    assert.is_truthy(palette.fonts.title:find("Inter Tight", 1, true))
    palette.apply("manga-kami")
    assert.is_truthy(palette.fonts.mono:find("Iosevka"))
    assert.are.equal(palette.fonts.mono, palette.fonts.ui)
    assert.are.equal("Darumadrop One 14", palette.fonts.title)
  end)

  it("keeps the density scale across a skin switch", function()
    palette.scale_fonts(2)
    palette.apply("nahui-paper")
    assert.are.equal("JetBrains Mono 18", palette.fonts.mono)
    palette.scale_fonts(1)
    palette.apply("manga-kami")
  end)

  it("derives awesome's gap from the spec's visible gap", function()
    local m = palette.metrics
    assert.are.equal(m.gap, m.useless_gap * 2)
    assert.is_true(m.gap_outer >= m.gap)
  end)
end)

describe("palette px helpers", function()
  local density = require("vimado.density")
  after_each(function() density.apply(palette.metrics, "normal") end)

  it("pass literals through at normal density and 96 dpi", function()
    assert.are.equal(7, palette.px(7))
    assert.are.equal(7, palette.pad(7))
    assert.are.equal(7, palette.dpx(7))
  end)

  it("scale by the factor each one names, read at call time", function()
    local m = density.apply(palette.metrics, "tv", 192)
    assert.are.equal(density.px(10, m.chrome_scale), palette.px(10))
    assert.are.equal(density.px(10, m.pad_scale), palette.pad(10))
    assert.are.equal(20, palette.dpx(10))
    assert.are.equal(math.floor(10 * 22 / 14 * 2 + 0.5), palette.pad(10))
  end)
end)
