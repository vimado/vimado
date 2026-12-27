local density = require("vimado.density")
local palette = require("vimado.palette")
local settings = require("vimado.settings")
local defaults = require("vimado.defaults")

describe("density table", function()
  it("matches the design spec", function()
    local n, t, v = density.modes.normal, density.modes.touch, density.modes.tv
    assert.are.same({ 28, 40, 64 }, { n.wibar_height, t.wibar_height, v.wibar_height })
    assert.are.same({ 14, 14, 22 }, { n.bar_pad, t.bar_pad, v.bar_pad })
    assert.are.same({ 22, 44, 56 }, { n.hit_min, t.hit_min, v.hit_min })
    assert.are.same({ 200, 280, 360 }, { n.task_max, t.task_max, v.task_max })
    assert.are.same({ 11, 14, 18 }, { n.font_px, t.font_px, v.font_px })
    assert.are.same({ 2, 3, 4 }, { n.border_width, t.border_width, v.border_width })
    assert.are.same({ 8, 12, 20 }, { n.gap, t.gap, v.gap })
    assert.are.same({ 10, 12, 24 }, { n.gap_outer, t.gap_outer, v.gap_outer })
  end)

  it("keeps awesome's gap at half the visible gap, edge not below it", function()
    for _, name in ipairs(density.NAMES) do
      local m = density.modes[name]
      assert.are.equal(m.gap, m.useless_gap * 2, name)
      assert.is_true(m.gap_outer >= m.gap, name)
    end
  end)
end)

describe("density.apply", function()
  it("merges over the metrics table in place and keeps untouched keys", function()
    local m = { border_width = 2, other = "kept" }
    local ret = density.apply(m, "touch")
    assert.are.equal(m, ret)
    assert.are.equal(3, m.border_width)
    assert.are.equal(40, m.wibar_height)
    assert.are.equal("kept", m.other)
    assert.are.equal("touch", m.density)
  end)

  it("derives the scales from normal", function()
    local m = density.apply({}, "tv")
    assert.is_near(18 / 11, m.chrome_scale, 1e-9)
    assert.is_near(22 / 14, m.pad_scale, 1e-9)
    assert.are.equal(1, density.apply({}, "normal").chrome_scale)
  end)

  it("leaves px untouched at 96 dpi (the default)", function()
    local m = density.apply({}, "normal", 96)
    assert.are.equal(28, m.wibar_height)
    assert.are.equal(1, m.dpi_scale)
    assert.are.same(density.apply({}, "normal"), m)
  end)

  it("scales px metrics and px factors by dpi / 96, fonts by density only", function()
    local m = density.apply({}, "normal", 192)
    assert.are.equal(56, m.wibar_height)
    assert.are.equal(64, m.sidebar_width)
    assert.are.equal(4, m.border_width)
    assert.are.equal(m.gap / 2, m.useless_gap)
    assert.are.equal(11, m.font_px)          -- Pango already applies the DPI
    assert.are.equal(1, m.font_scale)
    assert.are.equal(2, m.chrome_scale)
    assert.are.equal(2, m.pad_scale)
    assert.are.equal(2, m.dpi_scale)
    assert.are.equal(192, m.dpi)
    local tv = density.apply({}, "tv", 144)
    assert.is_near(18 / 11, tv.font_scale, 1e-9)
    assert.is_near(18 / 11 * 1.5, tv.chrome_scale, 1e-9)
    assert.are.equal(96, tv.wibar_height)
  end)

  it("rejects an unknown density", function()
    assert.has_error(function() density.apply({}, "huge") end)
  end)

  it("palette.metrics starts out normal", function()
    assert.are.equal("normal", palette.metrics.density)
    assert.are.equal(28, palette.metrics.wibar_height)
  end)
end)

describe("fonts", function()
  it("scales the trailing Pango size, half-point rounded", function()
    assert.are.equal("Iosevka Charon,Yusei Magic Bold 9", density.scale_font("Iosevka Charon,Yusei Magic Bold 9", 1))
    assert.are.equal("Iosevka Charon,Yusei Magic Bold 14.5", density.scale_font("Iosevka Charon,Yusei Magic Bold 9", 18 / 11))
    assert.are.equal("Foo 6", density.scale_font("Foo 7.5", 0.8))
  end)

  it("whole_points leaves no fractional size (awesome can't load one without a font)", function()
    finally(function() density.whole_points = false; palette.scale_fonts(1) end)
    density.whole_points = true
    assert.are.equal("Foo 8", density.scale_font("Foo 7.5", 1))
    palette.scale_fonts(1)
    for role, f in pairs(palette.fonts) do assert.is_truthy(f:find(" %d+$"), role .. ": " .. f) end
  end)

  it("palette.scale_fonts is idempotent and leaves display fonts alone", function()
    local title = palette.fonts.title
    palette.scale_fonts(2)
    local once = palette.fonts.mono
    palette.scale_fonts(2)
    assert.are.equal(once, palette.fonts.mono)
    assert.are.equal(title, palette.fonts.title)
    assert.is_truthy(once:find("Bold 18$"))
    palette.scale_fonts(1)
    assert.is_truthy(palette.fonts.mono:find("Bold 9$"))
  end)
end)

describe("settings density", function()
  it("defaults to normal", function()
    assert.are.equal("normal", defaults.density)
  end)

  it("accepts each density", function()
    for _, name in ipairs(density.NAMES) do
      local cfg = settings.merge(defaults, { density = name })
      assert.is_nil(settings.validate({ density = name }, cfg))
    end
  end)

  it("rejects an unknown density, naming the choices", function()
    local cfg = settings.merge(defaults, { density = "huge" })
    local err = settings.validate({ density = "huge" }, cfg)
    assert.is_truthy(err:find("'density' must be one of: normal, touch, tv", 1, true))
  end)

  it("rejects a non-string density", function()
    local cfg = settings.merge(defaults, { density = 2 })
    assert.is_truthy(settings.validate({ density = 2 }, cfg):find("must be a string", 1, true))
  end)
end)
