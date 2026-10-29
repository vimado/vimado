local lock = require("vimado.lock")
local tokens = require("vimado.tokens")

describe("lock", function()
  it("gives every theme an i3lock colour: surface-0 without the #", function()
    for id, th in pairs(tokens.themes) do
      local c = lock.color(id)
      assert.is_truthy(c:match("^%x%x%x%x%x%x$"), id .. ": " .. c)
      assert.are.equal(th.surface_0:sub(2), c)
    end
  end)

  it("rejects an unknown theme", function()
    assert.has_error(function() lock.color("nope") end, "lock: unknown theme 'nope'")
  end)
end)
