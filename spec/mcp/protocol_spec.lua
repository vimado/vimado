local protocol = require("vimado.mcp.protocol")
local registry = require("vimado.mcp.registry")
local schema = require("vimado.mcp.schema")
local json = require("vimado.vendor.dkjson")

local pending  -- the async continuation a handler yielded, for the test to fire

local function make(opts)
  local r = registry.new()
  r:add{ name = "list_tags", description = "tags", inputSchema = schema.object({}),
         handler = function() return { ok = true, result = { tags = { "dev" } } } end }
  r:add{ name = "view_tag", description = "view",
         inputSchema = schema.object({ index = { type = "integer", minimum = 1 } }, { "index" }),
         handler = function(a)
           if a.index == 9 then error("boom") end
           if a.index == 8 then return { ok = false, error = "no such tag: 8" } end
           return { ok = true, result = { index = a.index } }
         end }
  r:add{ name = "screenshot", description = "shot", inputSchema = schema.object({}),
         handler = function()
           local png = coroutine.yield(function(done) pending = done end)
           return { ok = true, content = { { type = "image", mimeType = "image/png", data = png } } }
         end }
  r:add{ name = "spawn", description = "spawn", inputSchema = schema.object({}),
         handler = function() return { ok = true, result = {} } end }
  opts = opts or {}
  opts.registry = r
  opts.allowed = opts.allowed or { list_tags = true, view_tag = true, screenshot = true }
  local p = protocol.new(opts)
  local out = {}
  local function send(s) out[#out + 1] = json.decode(s, 1, json.null) end
  local function req(id, method, params)
    p:handle(json.encode({ jsonrpc = "2.0", id = id, method = method, params = params }), send)
    return out[#out]
  end
  local function note(method)
    p:handle(json.encode({ jsonrpc = "2.0", method = method }), send)
  end
  return { p = p, out = out, send = send, req = req, note = note }
end

local function ready(opts)
  local s = make(opts)
  s.req(1, "initialize", { protocolVersion = "2025-06-18", capabilities = {}, clientInfo = { name = "t" } })
  s.note("notifications/initialized")
  return s
end

local function call(s, name, args) return s.req(7, "tools/call", { name = name, arguments = args }) end

describe("mcp.protocol lifecycle", function()
  it("answers initialize with the client's version when supported", function()
    local r = make().req(1, "initialize", { protocolVersion = "2025-06-18" })
    assert.are.equal("2025-06-18", r.result.protocolVersion)
    assert.are.equal("vimado", r.result.serverInfo.name)
    assert.are.equal(require("vimado.version"), r.result.serverInfo.version)
    assert.matches("untrusted", r.result.instructions)
    assert.are.equal("{}", json.encode(r.result.capabilities.tools))
  end)

  it("falls back to its latest version otherwise", function()
    local r = make().req(1, "initialize", { protocolVersion = "1999-01-01" })
    assert.are.equal(protocol.VERSIONS[1], r.result.protocolVersion)
  end)

  it("refuses tool requests before initialized", function()
    local s = make()
    s.req(1, "initialize", { protocolVersion = "2025-06-18" })
    assert.are.equal(-32002, s.req(2, "tools/list").error.code)
  end)

  it("accepts the legacy 'initialized' notification too", function()
    local s = make()
    s.req(1, "initialize", {})
    s.note("initialized")
    assert.is_table(s.req(2, "tools/list").result)
  end)

  it("answers ping in any state", function()
    assert.are.same({}, make().req(1, "ping").result)
  end)

  it("calls on_ready once, when the client sends initialized", function()
    local n = 0
    local s = make{ on_ready = function() n = n + 1 end }
    s.req(1, "initialize", {})
    assert.are.equal(0, n)  -- a health check that only initializes isn't an agent yet
    s.note("notifications/initialized")
    s.note("notifications/initialized")
    assert.are.equal(1, n)
  end)

  it("keeps state per session", function()
    local a, b = ready(), make()
    assert.is_table(a.req(2, "tools/list").result)
    assert.are.equal(-32002, b.req(2, "tools/list").error.code)
  end)
end)

describe("mcp.protocol errors", function()
  it("reports a parse error with a null id", function()
    local s = make()
    s.p:handle("{nope", s.send)
    assert.are.equal(-32700, s.out[1].error.code)
    assert.are.equal(json.null, s.out[1].id)
  end)

  it("rejects batches and non-2.0 requests", function()
    local s = make()
    s.p:handle('[{"jsonrpc":"2.0","id":1,"method":"ping"}]', s.send)
    s.p:handle('{"id":2,"method":"ping"}', s.send)
    assert.are.equal(-32600, s.out[1].error.code)
    assert.are.equal(-32600, s.out[2].error.code)
  end)

  it("says method not found for unknown requests, ignores unknown notifications", function()
    local s = ready()
    assert.are.equal(-32601, s.req(2, "resources/list").error.code)
    local n = #s.out
    s.note("notifications/cancelled")
    assert.are.equal(n, #s.out)
  end)
end)

describe("mcp.protocol tools", function()
  it("lists only allowed tools", function()
    local names = {}
    for _, t in ipairs(ready().req(2, "tools/list").result.tools) do names[#names + 1] = t.name end
    assert.are.same({ "list_tags", "view_tag", "screenshot" }, names)
  end)

  it("returns a handler result as JSON text", function()
    local r = call(ready(), "view_tag", { index = 3 })
    assert.is_false(r.result.isError)
    assert.are.same({ index = 3 }, json.decode(r.result.content[1].text))
  end)

  it("encodes an argument-less call's result", function()
    local r = call(ready(), "list_tags")
    assert.are.same({ tags = { "dev" } }, json.decode(r.result.content[1].text))
  end)

  it("maps ok=false and a throw to isError", function()
    local s = ready()
    local r = call(s, "view_tag", { index = 8 })
    assert.is_true(r.result.isError)
    assert.are.equal("no such tag: 8", r.result.content[1].text)
    r = call(s, "view_tag", { index = 9 })
    assert.is_true(r.result.isError)
    assert.matches("boom", r.result.content[1].text)
  end)

  it("rejects unknown and disallowed tools", function()
    local s = ready()
    local r = call(s, "nope")
    assert.are.equal(-32602, r.error.code)
    assert.are.equal("unknown tool: nope", r.error.message)
    r = call(s, "spawn")
    assert.are.equal(-32602, r.error.code)
    assert.are.equal("tool not allowed by mcp.allow: spawn", r.error.message)
  end)

  it("reports calls, denials and results to the agent hooks", function()
    local ev = {}
    local s = ready{
      on_call = function(n) ev[#ev + 1] = "call " .. n end,
      on_denied = function(n) ev[#ev + 1] = "denied " .. n end,
      on_result = function(n, out, args)
        ev[#ev + 1] = ("result %s %s %s"):format(n, tostring(out.ok), tostring(args.index))
      end }
    call(s, "view_tag", { index = 2 })
    call(s, "view_tag", { index = 9 })
    call(s, "spawn")
    call(s, "view_tag", { index = "x" })
    call(s, "screenshot")
    pending("iVBOR")
    assert.are.same({ "call view_tag", "result view_tag true 2", "call view_tag",
      "result view_tag false 9", "denied spawn", "call screenshot", "result screenshot true nil" }, ev)
  end)

  describe("with a throwing agent hook", function()
    local function boom() error("hook boom") end
    local function setup()
      local lines = {}
      local s = ready{ log = function(l) lines[#lines + 1] = l end,
        on_call = boom, on_denied = boom, on_result = boom }
      return s, lines
    end
    local function logged(lines, which)
      for _, l in ipairs(lines) do
        if l:match("^hook " .. which .. " failed: .*hook boom") then return true end
      end
    end

    it("still replies to a successful call", function()
      local s, lines = setup()
      local r = call(s, "view_tag", { index = 3 })
      assert.is_false(r.result.isError)
      assert.are.same({ index = 3 }, json.decode(r.result.content[1].text))
      assert.is_true(logged(lines, "on_call"))
      assert.is_true(logged(lines, "on_result"))
    end)

    it("still replies to a denial", function()
      local s, lines = setup()
      local r = call(s, "spawn")
      assert.are.equal("tool not allowed by mcp.allow: spawn", r.error.message)
      assert.is_true(logged(lines, "on_denied"))
    end)

    it("still replies to a handler error", function()
      local s, lines = setup()
      local r = call(s, "view_tag", { index = 9 })
      assert.is_true(r.result.isError)
      assert.matches("boom", r.result.content[1].text)
      assert.is_true(logged(lines, "on_result"))
    end)
  end)

  it("validates arguments before the handler runs", function()
    local r = call(ready(), "view_tag", { index = "3" })
    assert.are.equal(-32602, r.error.code)
    assert.are.equal("invalid arguments: 'index' must be an integer", r.error.message)
    r = call(ready(), "view_tag", { index = 1, extra = true })
    assert.are.equal("invalid arguments: unknown key 'extra'", r.error.message)
  end)

  it("resumes an async handler and passes raw content through", function()
    local s = ready()
    local n = #s.out
    call(s, "screenshot")
    assert.are.equal(n, #s.out)  -- nothing until the work finishes
    pending("iVBOR")
    local r = s.out[#s.out]
    assert.are.equal(7, r.id)
    assert.are.same({ type = "image", mimeType = "image/png", data = "iVBOR" }, r.result.content[1])
  end)

  it("logs each call by tool name and argument keys, never values", function()
    local lines = {}
    local s = ready{ log = function(l) lines[#lines + 1] = l end }
    call(s, "view_tag", { index = 3 })
    call(s, "spawn")
    assert.are.same({ "call view_tag index", "denied spawn" }, lines)
  end)
end)
