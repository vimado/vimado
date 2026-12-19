-- the close? mode's keytable (#595) fed through vimado/modal
local modal = require("vimado.modal")
local confirm = require("vimado.modes.confirm")

describe("modes.confirm (#595)", function()
  local ran, exited, st

  local function start(key)
    ran, exited = 0, false
    local kt = confirm.keytable("close 3 clients?", "close them", key, function() ran = ran + 1 end)
    st = modal.start(kt, { name = "close", single_shot = true })
    return kt
  end
  local function keys(...)
    for _, k in ipairs({ ... }) do
      local actions
      st, actions = modal.feed(st, {}, k, "press")
      for _, a in ipairs(actions) do
        if a.kind == "run" then a.fn(a.ctx) elseif a.kind == "exit" then exited = true end
      end
    end
  end

  it("asks with the count as its label", function()
    assert.are.equal("close 3 clients?", start("p").label)
  end)

  it("enter or the key that asked runs it once, then leaves", function()
    for _, k in ipairs({ "Return", "KP_Enter", "p" }) do
      start("p")
      keys(k)
      assert.are.equal(1, ran, k)
      assert.is_true(exited, k)
    end
  end)

  it("any other key or esc backs out without running it", function()
    for _, k in ipairs({ "j", "Escape" }) do
      start("p")
      keys(k)
      assert.are.equal(0, ran, k)
      assert.is_true(exited, k)
    end
  end)

  it("never binds Escape, and enter alone without a key", function()
    assert.is_nil(start("Escape").Escape)
    local kt = start(nil)
    assert.is_not_nil(kt.Return)
  end)
end)
