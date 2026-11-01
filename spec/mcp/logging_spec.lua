local protocol = require("vimado.mcp.protocol")
local registry = require("vimado.mcp.registry")
local logring = require("vimado.mcp.logring")
local json = require("vimado.vendor.dkjson")

local function session(allowed)
  local ring = logring.new(10)
  local p = protocol.new{ registry = registry.new(), allowed = allowed, ring = ring }
  local out = {}
  local function send(s) out[#out + 1] = json.decode(s) end
  local function req(id, method, params)
    p:handle(json.encode({ jsonrpc = "2.0", id = id, method = method, params = params }), send)
    return out[#out]
  end
  local init = req(1, "initialize", { protocolVersion = "2025-06-18" })
  p:handle('{"jsonrpc":"2.0","method":"notifications/initialized"}', send)
  return { p = p, ring = ring, out = out, req = req, init = init }
end

local function notes(s)
  local n = {}
  for _, m in ipairs(s.out) do
    if m.method == "notifications/message" then n[#n + 1] = m.params end
  end
  return n
end

describe("mcp logging notifications", function()
  it("push errors by default, once the client is ready", function()
    local s = session({ vimado_log = true })
    assert.are.equal("{}", json.encode(s.init.result.capabilities.logging))
    s.ring:push("info", "mcp", "call list_tags")
    s.ring:push("error", "awesome", "boom")
    assert.are.same({ { level = "error", logger = "awesome", data = "boom" } }, notes(s))
  end)

  it("follow logging/setLevel, mapping MCP's other levels", function()
    local s = session({ vimado_log = true })
    assert.are.same({}, s.req(2, "logging/setLevel", { level = "info" }).result)
    s.ring:push("info", "mcp", "call list_tags")
    assert.are.equal(1, #notes(s))
    s.req(3, "logging/setLevel", { level = "critical" })
    s.ring:push("warning", "vimado", "w")
    s.ring:push("error", "awesome", "e")
    assert.are.equal(2, #notes(s))
    assert.are.equal(-32602, s.req(4, "logging/setLevel", { level = "loud" }).error.code)
  end)

  it("stop when the session closes", function()
    local s = session({ vimado_log = true })
    s.p:close()
    s.ring:push("error", "awesome", "after")
    assert.are.same({}, notes(s))
  end)

  it("need vimado_log allowed: same data, same gate", function()
    local s = session({})
    assert.is_nil(s.init.result.capabilities.logging)
    s.ring:push("error", "awesome", "boom")
    assert.are.same({}, notes(s))
    assert.are.equal(-32601, s.req(2, "logging/setLevel", { level = "info" }).error.code)
  end)
end)
