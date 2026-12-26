require("spec.helpers.awesome_mock")
local api = require("vimado.api")
local guard = require("vimado.guard")

-- toasts and warnings land here instead of naughty / stderr
local toasts, warns
before_each(function()
  awesome._reset_signals()
  guard.reset()
  toasts, warns = {}, {}
  package.loaded["vimado.compat"] = { notify = function(n) toasts[#toasts + 1] = n end }
  naughty.config = { presets = { critical = { id = "critical" }, normal = { id = "normal" } } }
  gears.string = { xml_escape = function(s) return (s:gsub("&", "&amp;"):gsub("<", "&lt;")) end }
  gears.debug.print_warning = function(msg) warns[#warns + 1] = msg end
  gears.timer = { delayed_call = function(fn, ...) fn(...) end }
end)
after_each(function() package.loaded["vimado.compat"] = nil end)

describe("vimado.api", function()
  it("is version 1.0.0", function()
    assert.are.equal("1.0.0", api.version)
  end)

  describe("check_init", function()
    it("takes an empty list and a list of functions", function()
      assert.is_nil(api.check_init({}))
      assert.is_nil(api.check_init({ function() end, print }))
    end)
    it("refuses a non-list or a non-function", function()
      assert.matches("must be a list of functions", api.check_init(print))
      assert.matches("must be a list of functions", api.check_init({ a = print }))
      assert.matches("must be a list of functions", api.check_init({ [2] = print }))
      assert.are.equal("'init[2]' must be a function", api.check_init({ print, "x" }))
    end)
  end)

  describe("run_init", function()
    it("calls each with an empty ctx, in order", function()
      local got = {}
      api.run_init({ function(ctx) got[#got + 1] = ctx end, function() got[#got + 1] = "b" end })
      assert.are.same({ {}, "b" }, got)
    end)
    it("runs the rest after one raises, logs it and toasts once per site", function()
      local ran = false
      local bad = function() error("boom") end
      api.run_init({ bad, function() ran = true end })
      api.run_init({ bad })
      assert.is_true(ran)
      assert.are.equal(2, #warns)
      assert.matches("init%[1%] %(.-api_spec%.lua:%d+%)", warns[1])
      assert.are.equal(1, #toasts)
      assert.matches("boom", toasts[1].text)
    end)
  end)

  describe("on", function()
    it("refuses an internal or unknown signal", function()
      assert.has_error(function() api.on("vimado::config_changed", print) end)
      assert.has_error(function() api.on("manga::ink_changed", print) end)
      assert.has_error(function() api.on("vimado::zen", "x") end)
    end)
    it("passes the promised payload as one ctx and undoes", function()
      local got = {}
      local undo = api.on("vimado::zen", function(ctx) got[#got + 1] = ctx end)
      awesome.emit_signal("vimado::zen", "S", true)
      undo()
      undo()
      awesome.emit_signal("vimado::zen", "S", false)
      assert.are.same({ { screen = "S", on = true } }, got)
    end)
    it("keeps modal's info to the promised fields", function()
      local got
      api.on("vimado::modal", function(ctx) got = ctx end)
      awesome.emit_signal("vimado::modal", "enter", { mode = "client", mode_label = "client", label = "c",
        pending = false, count = 2, keys = { "g" }, once = false, table = {}, extra = 1 })
      assert.are.same({ event = "enter", mode = "client", mode_label = "client", label = "c", pending = false,
        count = 2, keys = { "g" }, once = false }, got)
      awesome.emit_signal("vimado::modal", "exit", nil)
      assert.are.same({ event = "exit" }, got)
    end)
    it("shapes the other public signals", function()
      assert.are.same({ screen = "S", at = 3, delta = -1 }, api.SIGNALS["vimado::lines"].shape("S", 3, -1))
      assert.are.same({ screen = "S", from = 1, to = 4 }, api.SIGNALS["vimado::line_moved"].shape("S", 1, 4))
      assert.are.same({ level = "low", pct = 12, charging = false },
        api.SIGNALS["vimado::battery"].shape({ level = "low", pct = 12, charging = false, raw = "x" }))
      assert.are.same({}, api.SIGNALS["vimado::registers"].shape())
    end)
    it("holds each signal's shape to its described fields", function()
      -- what docs/API.md's table promises (vimado/api.lua `fields`, gen-api.lua)
      local INPUT = {
        ["vimado::modal"] = { "state", { mode = "client", mode_label = "client", label = "c", pending = true,
          count = 2, keys = { "g" }, once = false, recording = "a", table = {}, extra = 1 } },
        ["vimado::lines"] = { "S", 3, -1 },
        ["vimado::line_moved"] = { "S", 1, 4 },
        ["vimado::zen"] = { "S", true },
        ["vimado::battery"] = { { level = "low", pct = 12, charging = false, raw = "x" } },
        ["vimado::registers"] = {},
      }
      for name, sig in pairs(api.SIGNALS) do
        local args = assert(INPUT[name], "no test input for " .. name)
        local ctx = sig.shape(args[1], args[2], args[3])
        local got = {}
        for k in pairs(ctx) do got[k] = true end
        for _, f in ipairs(sig.fields) do
          assert.is_true(got[f[1]], name .. " is missing " .. f[1])
          got[f[1]] = nil
        end
        assert.are.same({}, got, name .. " carries an undocumented field")
      end
    end)
    it("contains a raising handler; the other handlers still run", function()
      local ran = false
      api.on("vimado::registers", function() error("bad") end)
      api.on("vimado::registers", function() ran = true end)
      awesome.emit_signal("vimado::registers")
      awesome.emit_signal("vimado::registers")
      assert.is_true(ran)
      assert.are.equal(2, #warns)
      assert.are.equal(1, #toasts)
    end)
  end)

  describe("ink", function()
    it("hands out copies and undoes a subscription", function()
      local ink = require("vimado.ink")
      local cur = api.ink.current()
      cur.color = "#000000"
      assert.are_not.equal("#000000", ink.current().color)
      local got = {}
      local undo = api.ink.subscribe(function(ctx) got[#got + 1] = ctx.name end)
      local name = ink.current().name == "blue" and "green" or "blue"
      ink.set(name)
      undo()
      ink.set("red")
      assert.are.equal(1, #got)
    end)
  end)

  describe("toast", function()
    it("escapes text and title, picks the preset", function()
      api.toast("a & <b>", { title = "t&", critical = true })
      assert.are.same({ preset = naughty.config.presets.critical, title = "t&amp;", text = "a &amp; &lt;b>" }, toasts[1])
      api.toast(3)
      assert.are.equal(naughty.config.presets.normal, toasts[2].preset)
      assert.are.equal("3", toasts[2].text)
    end)
  end)

  describe("pick", function()
    local opened
    before_each(function()
      opened = nil
      package.loaded["vimado.cmdpalette"] = { open = function(o) opened = o end }
    end)
    after_each(function() package.loaded["vimado.cmdpalette"] = nil end)

    it("refuses bad rows or callback", function()
      assert.has_error(function() api.pick("x", print) end)
      assert.has_error(function() api.pick({ { hint = "h" } }, print) end)
      assert.has_error(function() api.pick({}, "x") end)
    end)
    it("shows label and hint, hands back the caller's row", function()
      local mine = { label = "lock", hint = 1, cmd = { "x" } }
      local got
      api.pick({ mine }, function(ctx) got = ctx end, { title = "session" })
      assert.are.same({ { label = "lock", hint = "1" } }, opened.rows)
      assert.are.equal("session", opened.title)
      opened.on_pick(opened.rows[1], "lo")
      assert.are.equal(mine, got.row)
      assert.are.equal("lo", got.query)
    end)
    it("toasts every error of a pick", function()
      api.pick({ { label = "a" } }, function() error("nope") end)
      opened.on_pick(opened.rows[1], "")
      opened.on_pick(opened.rows[1], "")
      assert.are.equal(2, #toasts)
      assert.matches("api%.pick %(.-%): .-nope", toasts[1].text)
    end)
  end)

  describe("spawn", function()
    local async, ran
    before_each(function()
      async, ran = nil, nil
      awful.spawn.easy_async = function(argv, cb) async = { argv = argv, cb = cb }; return 42 end
      package.loaded["vimado.spawn"] = { run = function(argv) ran = argv; return 7 end,
        failed = function(e) toasts[#toasts + 1] = { text = e } end }
    end)
    after_each(function() package.loaded["vimado.spawn"] = nil end)

    it("refuses anything but an argv", function()
      assert.has_error(function() api.spawn("ls -l") end)
      assert.has_error(function() api.spawn({}) end)
      assert.has_error(function() api.spawn({ "ls", 1 }) end)
      assert.has_error(function() api.spawn({ "ls" }, "x") end)
    end)
    it("launches without on_exit", function()
      assert.are.equal(7, api.spawn({ "firefox" }))
      assert.are.same({ "firefox" }, ran)
    end)
    it("calls on_exit with one ctx", function()
      local got
      assert.are.equal(42, api.spawn({ "true" }, function(ctx) got = ctx end))
      async.cb("out", "err", "exit", 0)
      assert.are.same({ stdout = "out", stderr = "err", reason = "exit", code = 0 }, got)
    end)
    it("returns nil and toasts when it can't start", function()
      awful.spawn.easy_async = function() return "Error: nope" end
      assert.is_nil(api.spawn({ "nope" }, function() end))
      assert.are.equal("Error: nope", toasts[1].text)
    end)
  end)

  describe("client.move", function()
    it("refuses a non-line number", function()
      assert.has_error(function() api.client.move(nil, 0) end)
      assert.has_error(function() api.client.move(nil, 1.5) end)
    end)
  end)

  it("draw exposes only the promised primitives", function()
    assert.is_nil(api.draw.box)
    assert.is_nil(api.draw.text)
  end)
end)
