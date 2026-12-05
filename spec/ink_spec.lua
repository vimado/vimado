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

  describe("skipping an unchanged ink (#268)", function()
    local calls, fn
    before_each(function()
      calls = 0
      fn = ink.subscribe(function() calls = calls + 1 end)
    end)
    after_each(function() ink.unsubscribe(fn); palette.apply("manga-kami"); ink.set("red") end)

    it("calls no subscriber when the ink is the same", function()
      ink.set("red")
      assert.are.equal(0, calls)
      assert.are.equal("red", ink.set("red").name)
    end)

    it("still notifies when the name stays but the colour changed", function()
      palette.apply("manga-yoru")
      assert.are_not.equal(palette.ansi.red, ink.current().color)
      ink.set("red")
      assert.are.equal(1, calls)
      assert.are.equal(palette.ansi.red, ink.current().color)
    end)

    it("calls no subscriber for a second nahui name (one accent)", function()
      palette.apply("nahui-midnight")
      ink.set("red")
      assert.are.equal(1, calls)
      ink.set("blue")
      assert.are.equal(1, calls)
    end)
  end)

  describe("under nahui", function()
    before_each(function() palette.apply("nahui-midnight"); ink.set("red") end)
    after_each(function() palette.apply("manga-kami"); ink.set("red") end)

    it("is the theme accent whatever ink is asked for", function()
      for _, name in ipairs({ "red", "blue", "chartreuse" }) do
        local st = ink.set(name)
        assert.are.equal("accent", st.name)
        assert.are.equal(palette.role.accent, st.color)
        assert.are.equal(palette.role.accent_soft, st.soft)
      end
    end)

    it("still notifies subscribers", function()
      local seen
      palette.apply("manga-kami"); ink.set("red")
      local fn = ink.subscribe(function(s) seen = s end)
      palette.apply("nahui-midnight")
      ink.set("green")
      ink.unsubscribe(fn)
      assert.are.equal(palette.role.accent, seen.color)
    end)
  end)

  it("keeps the per-tag ink under manga", function()
    palette.apply("manga-yoru")
    assert.are.equal(palette.ansi.blue, ink.set("blue").color)
    palette.apply("manga-kami")
  end)
end)
