local grad = require("vimado.wibar_gradient")
local tokens = require("vimado.tokens")

describe("vimado.wibar_gradient (#158)", function()
  it("is flat in every theme but the forest ones", function()
    for id, t in pairs(tokens.themes) do
      local forest = id:match("^nahui%-forest")
      assert.are.equal(forest and "table" or "nil", type(grad.stops(t)), id)
    end
  end)

  it("runs wibar_edge, then wibar_bg from 20% to the bottom", function()
    local t = tokens.themes["nahui-forest"]
    assert.are.same({
      { 0, t.wibar_edge }, { 0.12, t.wibar_edge }, { 0.20, t.wibar_bg }, { 1, t.wibar_bg },
    }, grad.stops(t))
  end)

  it("takes another role as the body, for the sidebar", function()
    local t = tokens.themes["nahui-forest-light"]
    assert.are.equal(t.aux_bg, grad.stops(t, "aux_bg")[4][2])
    assert.is_nil(grad.stops(tokens.themes["manga-kami"], "aux_bg"))
  end)

  it("stays flat for a translucent bar (rgba tables)", function()
    assert.is_nil(grad.stops({ wibar_edge = { 20, 22, 25, 0.72 }, wibar_bg = { 20, 22, 25, 0.72 } }))
  end)
end)
