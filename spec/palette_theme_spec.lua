-- fresh module per test: apply() mutates the shared palette table
local function fresh()
  package.loaded["vimado.palette"] = nil
  return require("vimado.palette")
end

describe("palette themes", function()
  after_each(function() package.loaded["vimado.palette"] = nil end)

  it("defaults to paper", function()
    local p = fresh()
    assert.are.equal("paper", p.theme)
    assert.are.equal("#efe7d2", p.paper)
  end)

  it("apply('night') swaps surface + ANSI tokens", function()
    local p = fresh()
    p.apply("night")
    assert.are.equal("night", p.theme)
    assert.are.equal("#002b36", p.paper)
    assert.are.equal("#93a1a1", p.ink)
    assert.are.equal("#586e75", p.ink_4)
    assert.are.equal("#dc322f", p.ansi.red)
  end)

  it("recomputes soft washes against the new paper", function()
    local p = fresh()
    local paper_soft = p.ansi_soft.red
    p.apply("night")
    assert.are_not.equal(paper_soft, p.ansi_soft.red)
    assert.are.equal(p.blend("#dc322f", "#002b36", 0.18), p.ansi_soft.red)
  end)

  it("apply('paper') restores the defaults", function()
    local p = fresh()
    p.apply("night")
    p.apply("paper")
    assert.are.equal("#efe7d2", p.paper)
    assert.are.equal("#c43d2e", p.ansi.red)
  end)

  it("does not mutate the theme tables it copies from", function()
    local p = fresh()
    p.apply("night")
    p.ansi.red = "#000000"
    assert.are.equal("#dc322f", p.themes.night.ansi.red)
  end)

  it("rejects an unknown theme", function()
    local p = fresh()
    assert.has_error(function() p.apply("sepia") end)
  end)
end)
