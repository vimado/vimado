local barslots = require("vimado.barslots")
local defaults = require("vimado.defaults")
local settings = require("vimado.settings")

local function fn() end
local function ids(es)
  local out = {}
  for _, e in ipairs(es) do out[#out + 1] = e.id or e.fn end
  return out
end
local function with(over)
  local w = settings.merge(defaults, { wibar = over }).wibar
  return w
end

describe("barslots.check (#650)", function()
  it("takes the defaults", function()
    assert.is_nil(barslots.check(defaults.wibar))
  end)

  it("takes ids and functions in any order, on any side", function()
    assert.is_nil(barslots.check(with{ left = { fn, "clock", "taglist" }, center = {}, right = { "launcher", fn } }))
  end)

  it("refuses unknown ids, repeats across sides, other values and non-lists", function()
    assert.matches("'wibar.right%[2%]': unknown cell \"cpu\"", barslots.check(with{ right = { "clock", "cpu" } }))
    assert.matches("lists \"clock\" twice %(wibar.left and wibar.right%)",
      barslots.check(with{ left = { "clock" } }))
    assert.matches("'wibar.left%[1%]' must be a cell id or a function, got number", barslots.check(with{ left = { 1 } }))
    assert.matches("'wibar.center' must be a list", barslots.check(with{ center = { a = fn } }))
    assert.matches("'wibar.left' must be a list", barslots.check(with{ left = false }))
  end)

  it("takes a 'cells' name as an id (#655)", function()
    assert.is_nil(barslots.check(with{ right = { "mpd", "clock" } }, { mpd = true }))
    assert.matches("unknown cell \"mpd\" %(one of: .*, or a 'cells' name%)", barslots.check(with{ right = { "mpd" } }))
    assert.matches("lists \"mpd\" twice", barslots.check(with{ left = { "mpd" }, right = { "mpd" } }, { mpd = true }))
  end)

  it("keeps tasks in the center", function()
    assert.matches("'wibar.left%[1%]': \"tasks\" fills the bar's middle",
      barslots.check(with{ left = { "tasks" }, center = { "ctls" } }))
  end)
end)

describe("barslots.plan (#650)", function()
  it("lays the defaults out as today's bars", function()
    local p = barslots.plan(defaults.wibar)
    assert.are.same({ "launcher", "aux", "taglist", "layout", "mode", "reg" }, ids(p.left))
    assert.are.same({ "hint" }, ids(p.center.first))
    assert.are.same({ "tasks" }, ids(p.center.middle))
    assert.are.same({ "ctls" }, ids(p.center.third))
    assert.are.same({ "sys", "tray", "palette", "osk", "kbd", "agent", "ai", "clock" }, ids(p.right))
  end)

  it("carries the side and knob index, never calling a function", function()
    local called = false
    local mine = function() called = true end
    local p = barslots.plan(with{ right = { "clock", mine } })
    assert.are.same({ fn = mine, side = "right", i = 2 }, p.right[2])
    assert.are.same({ id = "clock", side = "right", i = 1 }, p.right[1])
    assert.is_false(called)
  end)

  it("splits the center around tasks, or makes it all the middle without", function()
    local p = barslots.plan(with{ center = { fn, "hint", "tasks", "ctls", fn } })
    assert.are.same({ fn, "hint" }, ids(p.center.first))
    assert.are.same({ "tasks" }, ids(p.center.middle))
    assert.are.same({ "ctls", fn }, ids(p.center.third))
    p = barslots.plan(with{ center = { "hint", fn } })
    assert.are.same({}, p.center.first)
    assert.are.same({ "hint", fn }, ids(p.center.middle))
    assert.are.same({}, p.center.third)
  end)

  it("drops a side to nothing with an empty list", function()
    local p = barslots.plan(with{ center = {} })
    assert.are.same({ first = {}, middle = {}, third = {} }, p.center)
  end)
end)
