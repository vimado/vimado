local master = require("vimado.master")

describe("master.pick", function()
  local float = { name = "float", floating = true }
  local a, b = { name = "a" }, { name = "b" }

  it("returns the first tiled client", function() assert.equals(a, master.pick({ a, b })) end)
  it("skips a floating first client", function() assert.equals(a, master.pick({ float, a, b })) end)
  it("skips maximized and fullscreen clients", function()
    assert.equals(b, master.pick({ { maximized = true }, { fullscreen = true }, b }))
  end)
  it("is nil without a tiled client", function()
    assert.is_nil(master.pick({ float }))
    assert.is_nil(master.pick({}))
    assert.is_nil(master.pick(nil))
  end)
end)
