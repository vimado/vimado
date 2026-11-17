local schema = require("vimado.mcp.schema")
local json = require("vimado.vendor.dkjson")

describe("mcp.schema.check", function()
  local s = schema.object({
    name  = { type = "string" },
    index = { type = "integer", minimum = 1, maximum = 9 },
    mode  = { type = "string", enum = { "pattern", "panel", "full" } },
    argv  = { type = "array", items = { type = "string" } },
    on    = { type = "boolean" },
  }, { "name" })

  it("accepts a valid value", function()
    assert.is_nil(schema.check(s, { name = "dev", index = 3, mode = "panel", argv = { "a" }, on = true }))
  end)

  it("names the missing required key", function()
    assert.are.equal("missing required 'name'", schema.check(s, {}))
  end)

  it("rejects unknown keys (additionalProperties = false)", function()
    assert.are.equal("unknown key 'bogus'", schema.check(s, { name = "x", bogus = 1 }))
  end)

  it("checks types, with the path", function()
    assert.are.equal("'name' must be a string", schema.check(s, { name = 1 }))
    assert.are.equal("'index' must be an integer", schema.check(s, { name = "x", index = 1.5 }))
    assert.are.equal("'argv[2]' must be a string", schema.check(s, { name = "x", argv = { "a", 2 } }))
    assert.are.equal("value must be an object", schema.check(s, "x"))
  end)

  it("checks string length and list size", function()
    local t = schema.object({ name = { type = "string", minLength = 1, maxLength = 3 },
      list = { type = "array", maxItems = 2 } })
    assert.are.equal("'name' must have at least 1 characters", schema.check(t, { name = "" }))
    assert.are.equal("'name' must have at most 3 characters", schema.check(t, { name = "four" }))
    assert.are.equal("'list' must have at most 2 items", schema.check(t, { list = { 1, 2, 3 } }))
    assert.is_nil(schema.check(t, { name = "abc", list = { 1, 2 } }))
    assert.is_nil(schema.check(t, { name = "タグ" }))  -- 3 characters, 6 bytes
  end)

  it("checks enum and range", function()
    assert.are.equal("'mode' must be one of: pattern, panel, full", schema.check(s, { name = "x", mode = "tiled" }))
    assert.are.equal("'index' must be >= 1", schema.check(s, { name = "x", index = 0 }))
    assert.are.equal("'index' must be <= 9", schema.check(s, { name = "x", index = 10 }))
  end)

  it("tells JSON arrays from objects after decoding", function()
    assert.are.equal("'argv' must be an array", schema.check(s, json.decode('{"name":"x","argv":{"a":1}}')))
    assert.are.equal("value must be an object", schema.check(s, json.decode('[1]')))
    assert.is_nil(schema.check(s, json.decode('{"name":"x","argv":[]}')))
  end)

  it("accepts any value for an empty property schema", function()
    local any = schema.object({ value = schema.any() })
    assert.is_nil(schema.check(any, { value = { 1 } }))
    assert.is_nil(schema.check(any, { value = "s" }))
  end)
end)

describe("mcp.schema.object", function()
  it("encodes empty maps as JSON objects, never []", function()
    local enc = json.encode(schema.object({}))
    assert.matches('"properties":{}', enc, 1, true)
    assert.matches('"additionalProperties":false', enc, 1, true)
    assert.matches('"value":{}', json.encode(schema.object({ value = schema.any() })), 1, true)
  end)
end)
