local notifyargs = require("vimado.mcp.notifyargs")

describe("mcp.notifyargs.build", function()
  it("labels it the agent's and escapes the markup", function()
    local n = assert(notifyargs.build({ title = "<b>hi</b>", text = "a & b" }))
    assert.are.same({ appname = "agent", preset = "normal", title = "&lt;b&gt;hi&lt;/b&gt;",
      text = "a &amp; b", actions = {} }, n)
  end)

  it("keeps the preset and the actions in order, clipped", function()
    local n = assert(notifyargs.build({ text = "x", preset = "critical",
      actions = { "retry", "open the long-winded thing" } }))
    assert.are.equal("critical", n.preset)
    assert.are.equal(notifyargs.CRITICAL_TIMEOUT, n.timeout)  -- not naughty's 0 (never)
    assert.is_nil(notifyargs.build({ text = "x", preset = "low" }).timeout)
    assert.are.same({ "retry", "open the long-winded thi…" }, n.actions)
  end)

  it("refuses too many or repeated actions", function()
    assert.are.equal("at most 3 actions", select(2, notifyargs.build({ text = "x", actions = { "a", "b", "c", "d" } })))
    assert.are.equal("action 'a' given twice", select(2, notifyargs.build({ text = "x", actions = { "a", "a" } })))
  end)

  it("takes an icon name, never a path", function()
    assert.are.equal("dialog-warning", notifyargs.build({ text = "x", icon = "dialog-warning" }).icon)
    for _, bad in ipairs({ "/etc/passwd", "../x", ".hidden", "a/b", "", "file:///x" }) do
      assert.matches("icon must be an icon name", select(2, notifyargs.build({ text = "x", icon = bad })), nil, true)
    end
  end)
end)
