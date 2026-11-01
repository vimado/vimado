local protocol = require("vimado.mcp.protocol")
local registry = require("vimado.mcp.registry")
local policy = require("vimado.mcp.policy")
local json = require("vimado.vendor.dkjson")

local function session(serve)
  local r = registry.new()
  r:add_resource{ uri = "vimado://docs/a.md", name = "a", description = "doc a", mimeType = "text/markdown",
    read = function() return "# a" end }
  r:add_resource{ uri = "vimado://gone", name = "gone", mimeType = "text/plain",
    read = function() return nil, "can't read gone" end }
  r:add_resource{ uri = "vimado://boom", name = "boom", mimeType = "text/plain",
    read = function() error("encode failed", 0) end }
  local p = protocol.new{ registry = r, allowed = {}, resources = serve }
  local out = {}
  local function req(id, method, params)
    p:handle(json.encode({ jsonrpc = "2.0", id = id, method = method, params = params }),
      function(s) out[#out + 1] = json.decode(s) end)
    return out[#out]
  end
  local init = req(1, "initialize", { protocolVersion = "2025-06-18" })
  p:handle('{"jsonrpc":"2.0","method":"notifications/initialized"}', function() end)
  return req, init
end

describe("mcp resources", function()
  it("are served only with the read tier itself, not a single read tool", function()
    assert.is_true(policy.allows_tier({ "read", "act" }, "read"))
    assert.is_false(policy.allows_tier({ "vimado_state" }, "read"))
  end)

  it("lists and reads them", function()
    local req, init = session(true)
    assert.are.equal("{}", json.encode(init.result.capabilities.resources))
    local list = req(2, "resources/list").result.resources
    assert.are.same({ uri = "vimado://docs/a.md", name = "a", description = "doc a", mimeType = "text/markdown" }, list[1])
    assert.are.equal(3, #list)
    assert.are.same({ { uri = "vimado://docs/a.md", mimeType = "text/markdown", text = "# a" } },
      req(3, "resources/read", { uri = "vimado://docs/a.md" }).result.contents)
    assert.are.same({}, req(4, "resources/templates/list").result.resourceTemplates)
  end)

  it("refuses unknown and unreadable ones", function()
    local req = session(true)
    local r = req(2, "resources/read", { uri = "file:///etc/passwd" })
    assert.are.same({ -32002, "unknown resource: file:///etc/passwd" }, { r.error.code, r.error.message })
    assert.are.equal("can't read gone", req(3, "resources/read", { uri = "vimado://gone" }).error.message)
    -- a read() that throws still gets an answer
    local boom = req(4, "resources/read", { uri = "vimado://boom" })
    assert.are.same({ 4, -32603, "encode failed" }, { boom.id, boom.error.code, boom.error.message })
  end)

  it("are not advertised or served without the read tier", function()
    local req, init = session(false)
    assert.is_nil(init.result.capabilities.resources)
    assert.are.equal(-32601, req(2, "resources/list").error.code)
  end)

  it("registry refuses duplicates and missing fields", function()
    local r = registry.new()
    local res = { uri = "vimado://x", name = "x", mimeType = "text/plain", read = function() return "" end }
    r:add_resource(res)
    assert.has_error(function() r:add_resource(res) end)
    assert.has_error(function() r:add_resource{ uri = "vimado://y", name = "y" } end)
  end)

  it("vimado's own: docs and tokens, readable from the checkout", function()
    local config = require("vimado.config")
    local settings = require("vimado.settings")
    settings.replace(config, settings.resolve({}, { root = "./" }))
    local r = registry.new()
    for _, res in ipairs(require("vimado.mcp.resources")) do r:add_resource(res) end
    local doc = assert(r:resource("vimado://docs/mcp.md").read())
    assert.matches("^# MCP", doc)
    assert.is_table(json.decode(r:resource("vimado://tokens").read()).themes["manga-kami"])
  end)
end)
