-- multi-head tag moves of the tag leader and the screen swap (#218)
local tagmove = require("vimado.tagmove")

-- screens: list of { tag ids }, a "*" suffix marks a selected tag
local function state(focused, primary, screens)
  local s = { focused = focused, primary = primary, screens = {} }
  for i, tags in ipairs(screens) do
    s.screens[i] = {}
    for _, name in ipairs(tags) do
      local id, sel = name:match("^(%w+)(%*?)$")
      table.insert(s.screens[i], { id = id, selected = sel == "*" })
    end
  end
  return s
end

describe("tagmove", function()
  it("does nothing on one screen", function()
    local s = state(1, "a", { { "a*", "b" } })
    assert.is_nil(tagmove.to_next(s))
    assert.is_nil(tagmove.others_away(s))
    assert.is_nil(tagmove.swap(s, 1))
  end)

  describe("to_next", function()
    it("moves the primary tag to the next screen, views it there and follows", function()
      local plan = tagmove.to_next(state(1, "a", { { "a*", "b*", "c" }, { "x*", "y" } }))
      assert.are.same({ { tag = "a", screen = 2 } }, plan.moves)
      assert.are.same({ [1] = { "b" }, [2] = { "a" } }, plan.selected)
      assert.are.equal(2, plan.focus)
    end)

    it("falls back to the first tag left behind when none stays selected", function()
      local plan = tagmove.to_next(state(2, "y", { { "a*" }, { "x", "y*" } }))
      assert.are.same({ { tag = "y", screen = 1 } }, plan.moves)
      assert.are.same({ [2] = { "x" }, [1] = { "y" } }, plan.selected)
    end)

    it("gives the old screen a new line when it held only that one (ADR 0015)", function()
      local plan = tagmove.to_next(state(1, "a", { { "a*" }, { "x*" } }))
      assert.are.same({ [1] = {}, [2] = { "a" } }, plan.selected)
      assert.are.same({ 1 }, plan.fill)
    end)

    it("fills nothing when lines stay behind", function()
      assert.are.same({}, tagmove.to_next(state(1, "a", { { "a*", "b" }, { "x*" } })).fill)
    end)

    it("wraps from the last screen to the first", function()
      assert.are.equal(1, tagmove.to_next(state(3, "z", { { "a*" }, { "b*" }, { "z*" } })).focus)
    end)

    it("does nothing without a primary tag", function()
      assert.is_nil(tagmove.to_next(state(1, nil, { { "a" }, { "x*" } })))
    end)
  end)

  describe("others_away", function()
    it("moves every other tag to the next screen, keeps both views", function()
      local plan = tagmove.others_away(state(1, "b", { { "a", "b*", "c*" }, { "x*" } }))
      assert.are.same({ { tag = "a", screen = 2 }, { tag = "c", screen = 2 } }, plan.moves)
      assert.are.same({ [1] = { "b" }, [2] = { "x" } }, plan.selected)
      assert.are.equal(1, plan.focus)
    end)

    it("selects the next screen's first tag when it had none", function()
      local plan = tagmove.others_away(state(1, "b", { { "a", "b*" }, {} }))
      assert.are.same({ [1] = { "b" }, [2] = { "a" } }, plan.selected)
    end)

    it("does nothing when the primary tag is alone", function()
      assert.is_nil(tagmove.others_away(state(1, "a", { { "a*" }, { "x*" } })))
    end)
  end)

  describe("swap", function()
    it("swaps every tag with the next screen, selections travel, focus follows", function()
      local plan = tagmove.swap(state(1, "a", { { "a*", "b" }, { "x", "y*" } }), 1)
      assert.are.same({
        { tag = "a", screen = 2 }, { tag = "b", screen = 2 },
        { tag = "x", screen = 1 }, { tag = "y", screen = 1 },
      }, plan.moves)
      assert.are.same({ [1] = { "y" }, [2] = { "a" } }, plan.selected)
      assert.are.equal(2, plan.focus)
    end)

    it("swaps with the previous screen, wrapping", function()
      local plan = tagmove.swap(state(1, "a", { { "a*" }, { "m*" }, { "z*" } }), -1)
      assert.are.same({ { tag = "a", screen = 3 }, { tag = "z", screen = 1 } }, plan.moves)
      assert.are.equal(3, plan.focus)
    end)

    it("selects the first tag of a set that had no selection", function()
      local plan = tagmove.swap(state(1, "a", { { "a*" }, { "x", "y" } }), 1)
      assert.are.same({ [1] = { "x" }, [2] = { "a" } }, plan.selected)
    end)
  end)
end)

-- awesome 4.3's tag.screen setter runs c:tags({t}) on every client of the
-- moved tag, so a client on several moved tags keeps only the last (#233)
describe("tagmove.restore", function()
  local function now(tag_screen, clients) return { tag_screen = tag_screen, clients = clients } end

  it("gives a client on several moved tags all of them back", function()
    local before = { { client = "c", tags = { "a", "b" } } }
    local plan = tagmove.restore(before, now({ a = 2, b = 2 }, { c = { screen = 2, tags = { "b" } } }))
    assert.are.same({ { client = "c", tags = { "a", "b" } } }, plan)
  end)

  it("leaves a client alone that still has every tag", function()
    local before = { { client = "c", tags = { "a", "b" } } }
    -- the order awesome reports doesn't matter
    assert.are.same({}, tagmove.restore(before,
      now({ a = 2, b = 2 }, { c = { screen = 2, tags = { "b", "a" } } })))
  end)

  it("restores only the tags that are now on the client's screen", function()
    -- others_away: c was on moved tag a and the primary tag p that stayed
    local before = { { client = "c", tags = { "a", "p" } } }
    assert.are.same({}, tagmove.restore(before,
      now({ a = 2, p = 1 }, { c = { screen = 2, tags = { "a" } } })))
  end)

  it("keeps the client's own tags when none of the recorded ones apply", function()
    local before = { { client = "c", tags = { "p" } } }
    assert.are.same({}, tagmove.restore(before,
      now({ p = 1 }, { c = { screen = 2, tags = { "x" } } })))
  end)

  it("handles several clients and skips one that is gone", function()
    local before = { { client = "c", tags = { "a", "b" } }, { client = "d", tags = { "a" } },
                     { client = "gone", tags = { "a", "b" } } }
    local plan = tagmove.restore(before, now({ a = 1, b = 1 },
      { c = { screen = 1, tags = { "a" } }, d = { screen = 1, tags = { "a" } } }))
    assert.are.same({ { client = "c", tags = { "a", "b" } } }, plan)
  end)
end)

describe("tagmove: no screen ever without a line (ADR 0015)", function()
  it("others_away keeps the primary, swap trades whole screens", function()
    assert.are.same({}, tagmove.others_away(state(1, "a", { { "a*", "b" }, { "x*" } })).fill)
    assert.are.same({}, tagmove.swap(state(1, "a", { { "a*" }, { "x*" } }), 1).fill)
  end)
end)

describe("tagmove.line_events", function()
  -- moved (to: the index once every move is done): { { from = { screen, index }, to = { screen, index } }, ... }
  it("removes from the old screen, then inserts on the new one", function()
    local ev = tagmove.line_events({ { from = { 1, 2 }, to = { 2, 3 } } })
    assert.are.same({ { 1, 2, -1 }, { 2, 3, 1 } }, ev)
  end)

  it("removes bottom-up and inserts top-down, so indexes stay right (swap)", function()
    local ev = tagmove.line_events({
      { from = { 1, 1 }, to = { 2, 1 } }, { from = { 1, 2 }, to = { 2, 2 } },
      { from = { 2, 1 }, to = { 1, 1 } },
    })
    assert.are.same({ { 1, 2, -1 }, { 1, 1, -1 }, { 2, 1, -1 }, { 1, 1, 1 }, { 2, 1, 1 }, { 2, 2, 1 } }, ev)
  end)
end)
