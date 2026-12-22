-- theme.lua builds theme.ai from the palette's ai role tokens
local function load_theme(id)
  for _, m in ipairs({ "vimado.palette", "vimado.config" }) do package.loaded[m] = nil end
  local p = require("vimado.palette")
  p.apply(id)
  return dofile("theme.lua"), p
end

describe("theme.ai", function()
  after_each(function() package.loaded["vimado.palette"] = nil end)

  it("paints in the skin's ai ink, not the accent", function()
    local t, p = load_theme("manga-kami")
    assert.are.equal(p.role.ai, t.ai.fg)
    assert.are_not.equal(p.role.tag_bg_focus, t.ai.fg)
    assert.are.equal(p.role.ai_soft, t.ai.soft)
    assert.are.equal(6, #t.ai.tag_colors)
  end)

  it("holds the thinking pulse still under manga", function()
    for _, id in ipairs({ "manga-kami", "manga-yoru", "manga-sakura" }) do
      assert.is_false(load_theme(id).ai.animate)
    end
  end)

  it("animates the thinking pulse under nahui", function()
    assert.is_true(load_theme("nahui-midnight").ai.animate)
  end)
end)

-- WCAG 2.x relative luminance contrast
local function lum(hex)
  local r, g, b = hex:match("^#(%x%x)(%x%x)(%x%x)$")
  local function ch(h)
    local c = tonumber(h, 16) / 255
    return c <= 0.03928 and c / 12.92 or ((c + 0.055) / 1.055) ^ 2.4
  end
  return 0.2126 * ch(r) + 0.7152 * ch(g) + 0.0722 * ch(b)
end
local function contrast(a, b)
  local la, lb = lum(a), lum(b)
  if la < lb then la, lb = lb, la end
  return (la + 0.05) / (lb + 0.05)
end

describe("AI bar pill label contrast", function()
  local themes = require("vimado.tokens").themes
  local n = 0
  for id, t in pairs(themes) do
    n = n + 1
    it(id .. ": label (wibar_fg) on wibar_bg >= 4.5", function()
      assert.is_true(contrast(t.wibar_fg, t.wibar_bg) >= 4.5)
    end)
  end
  it("covers all 12 themes", function() assert.are.equal(12, n) end)

  it("theme.ai hands the pill the bar's own ink", function()
    local t, p = load_theme("manga-kami")
    assert.are.equal(p.role.wibar_fg, t.ai.wibar_fg)
  end)
end)

describe("theme.ai chat card (#494)", function()
  after_each(function() package.loaded["vimado.palette"] = nil end)

  it("nahui: surface-2 window, surface-3 head, accent-soft user avatar, round chips", function()
    local t, p = load_theme("nahui-midnight")
    assert.are.equal(p.role.surface_2, t.ai.window)
    assert.are.equal(p.role.surface_3, t.ai.head_bg)
    assert.are.equal(p.role.accent_soft, t.ai.user_bg)
    assert.is_true(t.ai.chip_round)
  end)

  it("manga: an ink head, a solid user avatar, square chips", function()
    local t, p = load_theme("manga-kami")
    assert.are.equal(p.role.fg_1, t.ai.head_bg)
    assert.are.equal(p.role.bg, t.ai.head_fg)
    assert.are.equal(p.role.accent, t.ai.user_bg)
    assert.is_false(t.ai.chip_round)
  end)
end)
