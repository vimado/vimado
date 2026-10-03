local ink = require("vimado.ink")
local palette = require("vimado.palette")

describe("ink", function()
  before_each(function() ink.set("red") end)

  it("defaults to red", function()
    assert.are.equal("red", ink.current().name)
    assert.are.equal(palette.ansi.red, ink.current().color)
  end)

  it("set() switches the active ink and exposes soft", function()
    ink.set("blue")
    assert.are.equal("blue", ink.current().name)
    assert.are.equal(palette.ansi.blue, ink.current().color)
    assert.are.equal(palette.ansi_soft.blue, ink.current().soft)
  end)

  it("falls back to red for unknown inks", function()
    ink.set("chartreuse")
    assert.are.equal("red", ink.current().name)
  end)

  it("notifies subscribers with the new state", function()
    local seen
    ink.subscribe(function(s) seen = s end)
    ink.set("green")
    assert.are.equal("green", seen.name)
    assert.are.equal(palette.ansi.green, seen.color)
  end)

  it("unsubscribe() stops notifications", function()
    local calls = 0
    local fn = ink.subscribe(function() calls = calls + 1 end)
    ink.unsubscribe(fn)
    ink.set("blue")
    assert.are.equal(0, calls)
  end)
end)
