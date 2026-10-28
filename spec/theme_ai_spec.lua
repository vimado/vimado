-- theme.lua builds theme.ai from the palette's ai role tokens
local function load_theme(id, skin)
  for _, m in ipairs({ "vimado.palette", "vimado.config" }) do package.loaded[m] = nil end
  local p = require("vimado.palette")
  p.apply(id)
  if skin then p.theme = skin end  -- nahui has no theme id in the palette yet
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
    assert.is_true(load_theme("manga-kami", "nahui-yoru").ai.animate)
  end)
end)
