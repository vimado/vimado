local usercells = require("vimado.usercells")
local watchers = require("vimado.widgets.watchers")
local guard = require("vimado.guard")
local parse = require("vimado.widgets.parse")

local function fn() end
local RESERVED = { clock = true, sys = true, taglist = true }
local function check(cells) return usercells.check(cells, RESERVED) end

describe("usercells.check (#655)", function()
  it("takes none, a command cell and an fn cell", function()
    assert.is_nil(check({}))
    assert.is_nil(check({
      { name = "mpd", command = { "mpc", "current" }, interval = 5, parse = fn },
      { name = "mail-2", fn = fn },
    }))
  end)

  it("refuses a non-list, a bad name, a built-in name and repeats", function()
    assert.matches("'cells' must be a list", check({ mpd = {} }))
    assert.matches("'cells' must be a list", check(false))
    assert.matches("'cells%[1%]' must be a table", check({ "mpd" }))
    assert.matches("'cells%[1%]'.name must be a word", check({ { command = { "x" } } }))
    assert.matches("'cells%[1%]'.name must be a word", check({ { name = "a b", command = { "x" } } }))
    assert.matches("\"clock\" is a built%-in cell", check({ { name = "clock", command = { "date" } } }))
    assert.matches("'cells' names \"a\" twice", check({ { name = "a", fn = fn }, { name = "a", fn = fn } }))
  end)

  it("wants exactly one of command (argv, no shell) or fn", function()
    assert.matches("needs either command or fn", check({ { name = "a" } }))
    assert.matches("needs either command or fn", check({ { name = "a", fn = fn, command = { "x" } } }))
    assert.matches("command must be an argv list", check({ { name = "a", command = "mpc current" } }))
    assert.matches("command must be an argv list", check({ { name = "a", command = {} } }))
    assert.matches("command%[2%] must be a string", check({ { name = "a", command = { "mpc", 1 } } }))
    assert.matches("fn must be a function", check({ { name = "a", fn = "x" } }))
  end)

  it("checks parse, interval and unknown fields", function()
    assert.matches("parse must be a function", check({ { name = "a", fn = fn, parse = "x" } }))
    assert.matches("interval must be a number of seconds, 1 or more", check({ { name = "a", fn = fn, interval = 0 } }))
    assert.matches("interval must be", check({ { name = "a", fn = fn, interval = "5" } }))
    assert.matches("unknown field \"bar\"", check({ { name = "a", fn = fn, bar = "wibar" } }))
  end)

  it("names and finds the cells", function()
    local cells = { { name = "a", fn = fn }, { name = "b", fn = fn } }
    assert.are.same({ a = true, b = true }, usercells.names(cells))
    assert.are.equal(cells[2], usercells.find(cells, "b"))
    assert.is_nil(usercells.find(cells, "c"))
  end)
end)

describe("usercells.result (#655)", function()
  it("takes text, a number or a table, nil keeps the last value", function()
    assert.is_nil(usercells.result(nil))
    assert.are.same({ text = "song", alert = false }, usercells.result("song"))
    assert.are.same({ text = "42", alert = false }, usercells.result(42))
    assert.are.same({ text = "9", alert = true, level = 100 },
      usercells.result({ text = 9, alert = true, level = 140 }))
    assert.are.same({ text = "x", alert = false, level = 0 }, usercells.result({ text = "x", level = -3 }))
  end)

  it("raises on a shape it can't draw", function()
    assert.has_error(function() usercells.result(true) end, "parse must return text, a table or nil, got boolean")
    assert.has_error(function() usercells.result({ level = 3 }) end, "parse's table needs text (a string or number)")
    assert.has_error(function() usercells.result({ text = "a", level = "hi" }) end,
      "parse's level must be a number 0..100")
  end)

  it("defaults to the first non-blank line", function()
    assert.are.equal("Artist - Song", usercells.first_line("\n  Artist - Song  \nvolume: 80%\n"))
    assert.are.equal("--", usercells.first_line(""))
    assert.are.equal("--", usercells.first_line(nil))
  end)
end)

describe("usercells.runner and its watcher (#655)", function()
  local toasts, warns, shown
  before_each(function()
    watchers._reset()
    guard.reset()
    toasts, warns, shown = {}, {}, {}
  end)

  -- the runtime's deps with a fake spawn: calls holds each argv and its callback
  local function deps(spec, calls)
    local h = watchers.add{ name = spec.name, bar = "wibar", screen = 1,
      command = usercells.what(spec, "cells." .. spec.name .. ".fn"), interval = spec.interval or 5, private = true }
    return {
      watcher = h,
      spawn = function(argv, cb)
        calls[#calls + 1] = { argv = argv, cb = cb }
        return calls.fail or 4242
      end,
      guard = function(f, field)
        return guard.wrap(f, nil, { site = "cells." .. spec.name .. "." .. field,
          warn = function(m) warns[#warns + 1] = m end,
          toast = function(_, t) toasts[#toasts + 1] = t end })
      end,
      show = function(res, ring) shown[#shown + 1] = { res = res, ring = ring } end,
      push = function(ring, level) parse.spark_push(ring, level, usercells.SPARK_N) end,
    }
  end

  it("spawns the argv, reports the run to watchers and paints the parse", function()
    local calls = {}
    local spec = { name = "mpd", command = { "mpc", "current" }, interval = 5,
      parse = function(ctx) return { text = ctx.output:upper(), level = 30 } end }
    local r = usercells.runner(spec, deps(spec, calls))
    r.tick()
    assert.are.same({ "mpc", "current" }, calls[1].argv)
    local list = watchers.list()
    assert.are.equal("mpd", list[1].name)
    assert.are.equal("mpc current", list[1].command)
    assert.are.equal(0, list[1].runs)
    calls[1].cb("song\n", "", "exit", 0)
    list = watchers.list()
    assert.are.equal(1, list[1].runs)
    assert.are.equal("song\n", list[1].output)
    assert.is_nil(list[1].error)
    assert.are.equal("SONG\n", shown[1].res.text)
    assert.are.same({ 30 }, shown[1].ring)
  end)

  it("holds names, never functions, in watchers' state", function()
    local spec = { name = "mail", fn = function(ctx) ctx.report("3") end }
    usercells.runner(spec, deps(spec, {}))
    for k, v in pairs(watchers.list()[1]) do
      assert.are_not.equal("function", type(v), k)
    end
    assert.are.equal("cells.mail.fn", watchers.list()[1].command)
  end)

  it("skips a beat while a run is in flight and reports a failed spawn", function()
    local calls = {}
    local spec = { name = "slow", command = { "sleep", "9" } }
    local r = usercells.runner(spec, deps(spec, calls))
    r.tick(); r.tick()
    assert.are.equal(1, #calls)
    calls[1].cb("", "", "exit", 1)
    assert.are.equal("exit 1", watchers.list()[1].error)
    assert.are.equal("--", shown[1].res.text) -- no parse: the first line, none here
    calls.fail = "No such file"
    r.tick()
    assert.are.equal("spawn: No such file", watchers.list()[1].error)
    r.tick()
    assert.are.equal(3, #calls) -- a failed spawn isn't in flight
  end)

  it("runs fn with ctx.report, sync or later", function()
    local later
    local spec = { name = "mail", fn = function(ctx) later = ctx.report end,
      parse = function(ctx) return ctx.name .. ":" .. ctx.output end }
    local r = usercells.runner(spec, deps(spec, {}))
    r.tick()
    assert.are.equal(0, #shown)
    later(3)
    assert.are.equal("mail:3", shown[1].res.text)
    assert.are.equal(1, watchers.list()[1].runs)
    assert.are.equal("3", watchers.list()[1].output)
  end)

  it("keeps the last value on a raising parse or fn: logged each time, toasted once", function()
    local calls, boom = {}, false
    local spec = { name = "mpd", command = { "mpc" },
      parse = function(ctx) if boom then error("bad output") end return ctx.output end }
    local r = usercells.runner(spec, deps(spec, calls))
    r.tick(); calls[1].cb("one", "", "exit", 0)
    boom = true
    r.tick(); calls[2].cb("two", "", "exit", 0)
    r.tick(); calls[3].cb("three", "", "exit", 0)
    assert.are.equal(1, #shown)
    assert.are.equal("one", r.last.text)
    assert.are.equal(2, #warns)
    assert.are.equal(1, #toasts)
    assert.matches("cells.mpd.parse: .*bad output", toasts[1])
    assert.are.equal(3, watchers.list()[1].runs) -- the run itself still reported

    local fspec = { name = "f", fn = function() error("nope") end }
    local fr = usercells.runner(fspec, deps(fspec, {}))
    fr.tick(); fr.tick()
    assert.are.equal(2, #toasts) -- one more, for the new site
    assert.matches("cells.f.fn: .*nope", toasts[2])
  end)

  it("a parse returning a bad shape is a raise too", function()
    local calls = {}
    local spec = { name = "x", command = { "x" }, parse = function() return { level = 1 } end }
    local r = usercells.runner(spec, deps(spec, calls))
    r.tick(); calls[1].cb("a", "", "exit", 0)
    assert.are.equal(0, #shown)
    assert.matches("needs text", toasts[1])
  end)

  it("stops: removes its watcher, ignores late runs and reports", function()
    local calls, report = {}, nil
    local spec = { name = "mpd", command = { "mpc" } }
    local r = usercells.runner(spec, deps(spec, calls))
    r.tick()
    r.stop()
    assert.are.same({}, watchers.list())
    calls[1].cb("late", "", "exit", 0)
    r.tick()
    assert.are.equal(1, #calls)
    assert.are.equal(0, #shown)
    local fspec = { name = "f", fn = function(ctx) report = ctx.report end }
    local fr = usercells.runner(fspec, deps(fspec, {}))
    fr.tick(); fr.stop(); report("late")
    assert.are.equal(0, #shown)
  end)
end)
