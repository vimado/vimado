local pictograms = require("vimado.pictograms")

-- the layout names the design system's LayoutSwitcher lists, as awesome names
local SPEC = { "tile", "tileleft", "tilebottom", "fairv", "fairh", "spiral",
               "dwindle", "max", "fullscreen", "floating" }

describe("vimado.pictograms", function()
  it("draws every spec layout", function()
    for _, name in ipairs(SPEC) do
      assert.is_table(pictograms.shapes[name], name)
      assert.is_true(#pictograms.shapes[name] > 0, name)
    end
  end)

  it("keeps every shape inside the 28 box", function()
    for name, ops in pairs(pictograms.shapes) do
      for _, op in ipairs(ops) do
        if op[1] == "rect" then
          assert.is_true(op[2] >= 0 and op[3] >= 0, name)
          assert.is_true(op[2] + op[4] <= pictograms.size and op[3] + op[5] <= pictograms.size, name)
        else
          assert.is_true(#op % 2 == 1, name)
          for i = 2, #op do assert.is_true(op[i] >= 0 and op[i] <= pictograms.size, name) end
        end
      end
    end
  end)

  it("labels fairv as the config name fair", function()
    assert.equal("fair", pictograms.label("fairv"))
    assert.equal("tile", pictograms.label("tile"))
  end)
end)
