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
local function run(args, tool)
  tool = tool or require("vimado.mcp.tools.dev")[1]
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

  describe("on somewm (#402)", function()
    local compat = require("vimado.compat")
    before_each(function()
      compat.somewm = true
      _G.screen = { primary = { outputs = { { name = "HEADLESS-1", viewport_id = 1 } } } }
    end)
    after_each(function() compat.somewm, _G.screen = false, nil end)

    it("gives the primary screen's output a custom mode with wlr-randr", function()
      reply = { code = 0, err = "" }
      local r = run({ width = 800, height = 600 })
      assert.are.same({ "wlr-randr", "--output", "HEADLESS-1", "--custom-mode", "800x600" }, spawned)
      assert.are.same({ ok = true, result = { width = 800, height = 600 } }, r)
    end)

    it("passes wlr-randr's error on", function()
      reply = { code = 1, err = "failed to apply configuration\n" }
      assert.are.same({ ok = false, error = "wlr-randr --output HEADLESS-1 --custom-mode 800x600 failed: "
        .. "failed to apply configuration" }, run({ width = 800, height = 600 }))
    end)

    it("refuses a screen without an output", function()
      _G.screen.primary.outputs = {}
      assert.are.same({ ok = false, error = "the primary screen has no output" }, run({ width = 800, height = 600 }))
      assert.is_nil(spawned)
    end)
  end)

  it("bounds the size", function()
    local s = require("vimado.mcp.tools.dev")[1].inputSchema
    assert.are.equal("'width' must be >= 160", schema.check(s, { width = 10, height = 600 }))
    assert.are.equal("missing required 'height'", schema.check(s, { width = 800 }))
  end)
end)

describe("fake_screen", function()
  local calls, list
  local function tool()
    for _, t in ipairs(require("vimado.mcp.tools.dev")) do
      if t.name == "fake_screen" then return t end
    end
  end
  local function new(i)
    local s = { index = i }
    function s:fake_remove() calls[#calls + 1] = { "remove", self.index }; table.remove(list, self.index) end
    function s:fake_resize(...) calls[#calls + 1] = { "resize", self.index, ... } end
    return s
  end
  before_each(function()
    calls, list = {}, { new(1), new(2) }
    _G.screen = setmetatable({
      count = function() return #list end,
      fake_add = function(...)
        calls[#calls + 1] = { "add", ... }
        list[#list + 1] = new(#list + 1)
        return list[#list]
      end,
    }, { __index = function(_, k) return list[k] end })
  end)
  after_each(function() _G.screen = nil end)

  it("adds a screen and answers its index", function()
    local r = tool().handler({ action = "add", x = 0, y = 0, width = 400, height = 300 })
    assert.are.same({ { "add", 0, 0, 400, 300 } }, calls)
    assert.are.same({ ok = true, result = { screen = 3, count = 3 } }, r)
  end)

  it("removes and resizes by index", function()
    assert.are.same({ ok = true, result = { screen = 2, count = 2 } },
      tool().handler({ action = "resize", screen = 2, x = 1, y = 2, width = 300, height = 400 }))
    assert.are.same({ ok = true, result = { count = 1 } }, tool().handler({ action = "remove", screen = 2 }))
    assert.are.same({ { "resize", 2, 1, 2, 300, 400 }, { "remove", 2 } }, calls)
  end)

  it("refuses a missing screen, missing geometry and the last screen", function()
    local h = tool().handler
    assert.are.same({ ok = false, error = "no screen 5" }, h({ action = "remove", screen = 5 }))
    assert.are.same({ ok = false, error = "remove needs screen" }, h({ action = "remove" }))
    assert.are.same({ ok = false, error = "add needs x, y, width and height" }, h({ action = "add", x = 0 }))
    h({ action = "remove", screen = 2 })
    assert.are.same({ ok = false, error = "won't remove the last screen" }, h({ action = "remove", screen = 1 }))
    assert.are.equal("'action' must be one of: add, remove, resize",
      schema.check(tool().inputSchema, { action = "split" }))
  end)

  describe("on somewm: real headless outputs (#402)", function()
    local compat, outputs, saved = require("vimado.compat"), nil, nil
    before_each(function()
      saved = _G.awesome
      compat.somewm = true
      list[1].outputs, list[2].outputs = { { name = "HEADLESS-1" } }, { { name = "HEADLESS-2" } }
      outputs = {}
      local function get(name)
        outputs[name] = outputs[name] or { name = name, enabled = true, screen = list[#list] }
        return outputs[name]
      end
      get("HEADLESS-1").screen = { geometry = { x = 0, y = 0 } }
      -- for o in output: the outputs so far
      _G.output = setmetatable({ get_by_name = get }, { __call = function(_, _, prev)
        local names = { "HEADLESS-1", "HEADLESS-3" }
        for i, n in ipairs(names) do
          if (prev == nil and i == 1) or (prev and prev.name == names[i - 1]) then return outputs[n] end
        end
      end })
      _G.awesome = { _test_add_output = function(w, h)
        calls[#calls + 1] = { "output", w, h }
        list[#list + 1] = new(#list + 1)
        return "HEADLESS-3"
      end }
    end)
    after_each(function() compat.somewm, _G.output, _G.awesome = false, nil, saved end)

    it("adds a headless output at the position, never fake_add", function()
      local r = tool().handler({ action = "add", x = 1280, y = 0, width = 640, height = 480 })
      assert.are.same({ { "output", 640, 480 } }, calls)
      assert.are.same({ x = 1280, y = 0 }, outputs["HEADLESS-3"].position)
      assert.are.same({ x = 0, y = 0 }, outputs["HEADLESS-1"].position)  -- pinned where it was
      assert.are.same({ ok = true, result = { screen = 3, count = 3 } }, r)
    end)

    it("says why it can't add one", function()
      _G.awesome._test_add_output = function() error("Failed to add headless output", 0) end
      assert.are.same({ ok = false, error = "somewm can't add a headless output here: Failed to add headless output" },
        tool().handler({ action = "add", x = 0, y = 0, width = 640, height = 480 }))
    end)

    it("removes by turning the output off, never fake_remove", function()
      local r = tool().handler({ action = "remove", screen = 2 })
      assert.is_false(outputs["HEADLESS-2"].enabled)
      assert.are.same({}, calls)
      assert.is_true(r.ok)
    end)

    it("resizes with a wlr-randr custom mode and position", function()
      reply = { code = 0, err = "" }
      local r = run({ action = "resize", screen = 2, x = 1280, y = 0, width = 800, height = 600 }, tool())
      assert.are.same({ "wlr-randr", "--output", "HEADLESS-2", "--custom-mode", "800x600", "--pos", "1280,0" }, spawned)
      assert.are.same({ ok = true, result = { screen = 2, count = 2 } }, r)
      assert.are.same({}, calls)
    end)
  end)
end)
