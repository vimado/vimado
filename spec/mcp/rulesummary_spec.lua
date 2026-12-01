local rulesummary = require("vimado.mcp.rulesummary")

describe("mcp.rulesummary", function()
  local key = setmetatable({}, {})  -- a capi.key stand-in
  local rules = {
    { rule = {}, properties = { border_width = 2, raise = true, focus = function() end,
                                keys = { key }, placement = setmetatable({}, { __call = function() end }) } },
    { rule_any = { type = { "dialog" }, class = { "Pavucontrol" } }, properties = { floating = true } },
    { rule = { class = "Kitty" }, callback = function() end },
    { rule = { class = "Gone" }, callback = function() end },
  }
  local out = rulesummary.summary(rules)

  it("keeps matchers and scalar properties, names the rest by type", function()
    assert.are.equal(4, #out)
    local p = out[1].properties
    assert.are.same({ 2, true, "<function>", "<table>", "<table>" },
      { p.border_width, p.raise, p.focus, p.keys, p.placement })
    assert.are.same({ "dialog" }, out[2].rule_any.type)
    assert.is_true(out[2].properties.floating)
    assert.is_false(out[2].callback)
    assert.is_nil(out[2].rule)
  end)

  it("encodes an empty matcher as an object", function()
    assert.are.equal("object", getmetatable(out[1].rule).__jsontype)
  end)

  it("tells a callback rule (app_tags routing went with ADR 0015)", function()
    assert.are.same({ "Kitty", true }, { out[3].rule.class, out[3].callback })
    assert.is_nil(out[3].app_tag)
  end)
end)
