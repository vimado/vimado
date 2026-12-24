local cell = require("vimado.layoutcell")

describe("layoutcell.key", function()
  local installed = {
    { id = "next layout", mode = "normal", keys = { "space" }, mods = { "Mod4" }, key = "space" },
    { id = "prev layout", mode = "normal", keys = { "Shift+space" }, mods = { "Mod4", "Shift" }, key = "space" },
  }
  it("spells the next-layout binding with mod first", function()
    assert.are.equal("mod+space", cell.key(installed, "Mod4"))
  end)
  it("follows a keys override", function()
    local moved = { { id = "next layout", mode = "normal", keys = { "space" }, mods = { "Mod4", "Control" }, key = "F2" } }
    assert.are.equal("mod+ctrl+F2", cell.key(moved, "Mod4"))
  end)
  it("is nil when unbound", function()
    assert.is_nil(cell.key({}, "Mod4"))
    assert.is_nil(cell.key(nil, "Mod4"))
  end)
end)

describe("layoutcell.tip", function()
  it("names the layout and its key", function()
    assert.are.equal("master · mod+space", cell.tip("master", "mod+space"))
    assert.are.equal("master", cell.tip("master", nil))
  end)
end)

describe("layoutcell.width", function()
  it("is the glyph and the pads", function() assert.are.equal(26, cell.width(13.4, 6, 20)) end)
  it("never falls under hit_min", function()
    assert.are.equal(33, cell.width(14, 6, 33))
    assert.are.equal(56, cell.width(20, 10, 56))
  end)
end)
