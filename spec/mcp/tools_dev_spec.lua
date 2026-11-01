local schema = require("vimado.mcp.schema")

local spawned, reply
before_each(function()
  spawned = nil
  package.loaded["awful"] = { spawn = { easy_async = function(argv, cb)
    spawned = argv
    if reply.spawn_error then return reply.spawn_error end
    cb("", reply.err, "exit", reply.code)
    return 4242
  end } }
  package.loaded["vimado.mcp.tools.dev"] = nil
end)
after_each(function() package.loaded["awful"] = nil end)

-- drive a handler the way vimado.mcp.protocol does: resume with what start() hands done()
local function run(args)
  local tool = require("vimado.mcp.tools.dev")[1]
  local co = coroutine.create(tool.handler)
  local ok, out = coroutine.resume(co, args)
  assert.is_true(ok, out)
  while coroutine.status(co) ~= "dead" do
    local value
    out(function(v) value = v end)
    ok, out = coroutine.resume(co, value)
    assert.is_true(ok, out)
  end
  return out
end

describe("set_screen_size", function()
  it("runs xrandr -s with the size, no shell", function()
    reply = { code = 0, err = "xrandr: Failed to get size of gamma for output default\n" }
    local r = run({ width = 1024, height = 768 })
    assert.are.same({ "xrandr", "-s", "1024x768" }, spawned)
    assert.are.same({ ok = true, result = { width = 1024, height = 768 } }, r)
  end)

  it("passes xrandr's error on, minus the gamma noise", function()
    reply = { code = 1, err = "xrandr: Failed to get size of gamma for output default\n"
      .. "Size 1000x700 not found in available modes\n" }
    local r = run({ width = 1000, height = 700 })
    assert.are.same({ ok = false,
      error = "xrandr -s 1000x700 failed: Size 1000x700 not found in available modes" }, r)
  end)

  it("answers when xrandr can't even start", function()
    reply = { spawn_error = "Failed to execute child process \"xrandr\" (No such file or directory)" }
    local r = run({ width = 1024, height = 768 })
    assert.are.same({ ok = false, error = "xrandr -s 1024x768 failed: Failed to execute child "
      .. "process \"xrandr\" (No such file or directory)" }, r)
  end)

  it("bounds the size", function()
    local s = require("vimado.mcp.tools.dev")[1].inputSchema
    assert.are.equal("'width' must be >= 160", schema.check(s, { width = 10, height = 600 }))
    assert.are.equal("missing required 'height'", schema.check(s, { width = 800 }))
  end)
end)
