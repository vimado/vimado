local registry = require("vimado.mcp.registry")
local schema = require("vimado.mcp.schema")

local function tool(name)
  return { name = name, description = "d " .. name, inputSchema = schema.object({}),
           handler = function() return { ok = true, result = {} } end }
end

describe("mcp.registry", function()
  it("lists only allowed tools, in add order, without handlers", function()
    local r = registry.new()
    r:add(tool("list_windows")); r:add(tool("spawn")); r:add(tool("list_tags"))
    local list = r:list{ list_windows = true, list_tags = true }
    assert.are.same({ "list_windows", "list_tags" }, { list[1].name, list[2].name })
    assert.are.equal(2, #list)
    assert.is_nil(list[1].handler)
    assert.are.equal("d list_windows", list[1].description)
  end)

  it("looks a tool up by name", function()
    local r = registry.new()
    r:add(tool("list_tags"))
    assert.are.equal("list_tags", r:get("list_tags").name)
    assert.is_nil(r:get("nope"))
  end)

  it("refuses a tool with no tier, a duplicate, or a missing field", function()
    local r = registry.new()
    assert.has_error(function() r:add(tool("eval_lua")) end, "mcp: tool 'eval_lua' has no tier in vimado.mcp.policy")
    r:add(tool("list_tags"))
    assert.has_error(function() r:add(tool("list_tags")) end, "mcp: duplicate tool 'list_tags'")
    local bad = tool("list_windows"); bad.handler = nil
    assert.has_error(function() r:add(bad) end, "mcp: tool 'list_windows' needs a handler")
  end)

  it("keeps registries apart", function()
    local a, b = registry.new(), registry.new()
    a:add(tool("list_tags"))
    assert.is_nil(b:get("list_tags"))
  end)
end)
