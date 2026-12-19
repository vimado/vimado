local grad = require("vimado.wibar_gradient")
local tokens = require("vimado.tokens")

describe("vimado.wibar_gradient (#158)", function()
  it("is flat in every theme but the vivid ones", function()
    for id, t in pairs(tokens.themes) do
      local vivid = id:match("^nahui%-vivid")
      assert.are.equal(vivid and "table" or "nil", type(grad.stops(t)), id)
    end
  end)

  it("runs wibar_edge, then wibar_bg from 20% to the bottom", function()
    local t = tokens.themes["nahui-vivid"]
    assert.are.same({
      { 0, t.wibar_edge }, { 0.12, t.wibar_edge }, { 0.20, t.wibar_bg }, { 1, t.wibar_bg },
    }, grad.stops(t))
  end)

  it("takes another role as the body, for the sidebar", function()
    local t = tokens.themes["nahui-vivid-light"]
    assert.are.equal(t.aux_bg, grad.stops(t, "aux_bg")[4][2])
    assert.is_nil(grad.stops(tokens.themes["manga-kami"], "aux_bg"))
  end)

  it("stays flat for a translucent bar (rgba tables)", function()
    assert.is_nil(grad.stops({ wibar_edge = { 20, 22, 25, 0.72 }, wibar_bg = { 20, 22, 25, 0.72 } }))
  end)

  -- #518: a mode's edge
  it("draws the edge in any colour, over any body", function()
    assert.are.same({ { 0, "#ff0000" }, { 0.12, "#ff0000" }, { 0.20, "#000000" }, { 1, "#000000" } },
      grad.edge("#ff0000", "#000000"))
    assert.is_nil(grad.edge("#ff0000", { 0, 0, 0, 0.5 }))
  end)

  it("draws a bottom rule of a fraction of the height", function()
    assert.are.same({ { 0, "#000000" }, { 0.75, "#000000" }, { 0.75, "#ff0000" }, { 1, "#ff0000" } },
      grad.rule("#ff0000", "#000000", 0.25))
    assert.is_nil(grad.rule("#ff0000", "#000000", 0))
    assert.is_nil(grad.rule("#ff0000", "#000000", 1))
    assert.is_nil(grad.rule(nil, "#000000", 0.1))
  end)
end)
