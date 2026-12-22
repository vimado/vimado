-- fresh module per test: apply() mutates the shared palette table
local function fresh()
  package.loaded["vimado.palette"] = nil
  return require("vimado.palette")
end

local IDS = { "manga-kami", "manga-yoru", "manga-yami", "manga-kuro", "manga-shiro", "manga-sakura",
              "nahui-midnight", "nahui-paper", "nahui-vivid", "nahui-vivid-light",
              "nahui-aero", "nahui-vaporwave" }

describe("palette themes", function()
  after_each(function() package.loaded["vimado.palette"] = nil end)

  it("defaults to manga-kami", function()
    local p = fresh()
    assert.are.equal("manga-kami", p.theme)
    assert.are.equal("manga", p.skin)
    assert.are.equal("#efe7d2", p.paper)
    assert.are.equal("#8c8778", p.role.tag_fg_empty)
  end)

  it("exposes exactly the ten design-system themes", function()
    local p = fresh()
    for _, id in ipairs(IDS) do assert.is_table(p.themes[id], id) end
    local n = 0
    for _ in pairs(p.themes) do n = n + 1 end
    assert.are.equal(#IDS, n)
  end)

  it("apply('manga-yoru') maps roles onto the surface + ANSI tokens", function()
    local p = fresh()
    p.apply("manga-yoru")
    assert.are.equal("manga-yoru", p.theme)
    assert.are.equal("#161e33", p.paper)       -- bg
    assert.are.equal("#1e2740", p.paper_2)     -- surface-1
    assert.are.equal("#2a3452", p.paper_edge)  -- surface-3
    assert.are.equal("#ece4d0", p.ink)         -- fg-1
    assert.are.equal("#69718c", p.ink_4)       -- fg-4
    assert.are.equal("#f27863", p.ansi.red)
    assert.are.equal("#565962", p.role.task_fg_normal)
  end)

  it("applies every theme", function()
    local p = fresh()
    for _, id in ipairs(IDS) do
      p.apply(id)
      assert.are.equal(p.themes[id].bg, p.paper)
      assert.are.equal(p.themes[id].ansi_red, p.ansi.red)
    end
  end)

  it("recomputes soft washes against the new paper", function()
    local p = fresh()
    local kami_soft = p.ansi_soft.red
    p.apply("manga-yoru")
    assert.are_not.equal(kami_soft, p.ansi_soft.red)
    assert.are.equal(p.blend("#f27863", "#161e33", 0.18), p.ansi_soft.red)
  end)

  it("apply('manga-kami') restores the defaults", function()
    local p = fresh()
    p.apply("manga-yoru")
    p.apply("manga-kami")
    assert.are.equal("#efe7d2", p.paper)
    assert.are.equal("#c43d2e", p.ansi.red)
  end)

  it("does not mutate the theme tables it copies from", function()
    local p = fresh()
    p.apply("manga-yoru")
    p.ansi.red = "#000000"
    p.role.bg = "#000000"
    assert.are.equal("#f27863", p.themes["manga-yoru"].ansi_red)
    assert.are.equal("#161e33", p.themes["manga-yoru"].bg)
  end)

  it("rejects an unknown theme", function()
    local p = fresh()
    assert.has_error(function() p.apply("sepia") end)
    assert.has_error(function() p.apply("nahui") end)
  end)

  it("apply('nahui-midnight') switches the skin and keeps the ANSI fields", function()
    local p = fresh()
    p.apply("nahui-midnight")
    assert.are.equal("nahui", p.skin)
    assert.are.equal(p.themes["nahui-midnight"].bg, p.paper)
    assert.are.equal(p.themes["nahui-midnight"].ansi_red, p.ansi.red)
    p.apply("manga-yoru")
    assert.are.equal("manga", p.skin)
  end)
end)
