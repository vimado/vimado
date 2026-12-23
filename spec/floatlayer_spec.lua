-- the float layer's pure part (#736)
local fl = require("vimado.floatlayer")

local function c(id, t)
  t = t or {}
  t.id = id
  return t
end

describe("floatlayer membership", function()
  it("floating: floating clients, not scratchpads nor docks", function()
    assert.is_true(fl.floating(c(1, { floating = true })))
    assert.is_false(fl.floating(c(2, {})))
    assert.is_false(fl.floating(c(3, { floating = true, scratch = true })))
    assert.is_false(fl.floating(c(4, { floating = true, dock = true })))
  end)
  it("pinned: sticky clients, not scratchpads", function()
    assert.is_true(fl.pinned(c(1, { sticky = true })))
    assert.is_false(fl.pinned(c(2, { sticky = true, scratch = true })))
    assert.is_false(fl.pinned(c(3, { floating = true })))
  end)
end)

describe("floatlayer.cycle", function()
  local list = { c(1, { floating = true }), c(2, {}), c(3, { floating = true }),
                 c(4, { floating = true, minimized = true }), c(5, { floating = true }) }
  local function id(r) return r and r.id end
  it("steps through the shown floating clients only, wrapping", function()
    assert.equal(3, id(fl.cycle(list, 1, 1, fl.floating)))
    assert.equal(5, id(fl.cycle(list, 3, 1, fl.floating)))
    assert.equal(1, id(fl.cycle(list, 5, 1, fl.floating)))
    assert.equal(5, id(fl.cycle(list, 1, -1, fl.floating)))
    assert.equal(5, id(fl.cycle(list, 1, 2, fl.floating)))
  end)
  it("from a tiled client: the first, or the last going back", function()
    assert.equal(1, id(fl.cycle(list, 2, 1, fl.floating)))
    assert.equal(5, id(fl.cycle(list, 2, -1, fl.floating)))
    assert.equal(1, id(fl.cycle(list, nil, 1, fl.floating)))
  end)
  it("nil without one", function()
    assert.is_nil(fl.cycle({ c(1, {}), c(2, { floating = true, hidden = true }) }, 1, 1, fl.floating))
  end)
  it("cycles the pin board with pinned", function()
    local l = { c(1, { sticky = true }), c(2, {}), c(3, { sticky = true, floating = true }) }
    assert.equal(3, id(fl.cycle(l, 1, 1, fl.pinned)))
    assert.equal(1, id(fl.cycle(l, 3, 1, fl.pinned)))
  end)
end)

describe("floatlayer.toggle", function()
  local recent = { c(1, { floating = true }), c(2, {}), c(3, { floating = true }), c(4, {}) }
  it("from floating: the last tiled client", function()
    assert.equal(2, fl.toggle(recent, recent[1]).id)
  end)
  it("from tiled or nothing: the last floating client", function()
    assert.equal(1, fl.toggle(recent, recent[2]).id)
    assert.equal(1, fl.toggle(recent, nil).id)
  end)
  it("skips hidden, scratchpads and docks; nil when the layer is empty", function()
    local r = { c(1, { floating = true, hidden = true }), c(2, { floating = true, scratch = true }),
                c(3, { floating = true, dock = true }), c(4, {}) }
    assert.is_nil(fl.toggle(r, r[4]))
    assert.is_nil(fl.toggle({ c(1, { floating = true }) }, { id = 1, floating = true }))
  end)
end)

describe("floatlayer geometry", function()
  local area = { x = 0, y = 20, width = 1000, height = 700 }
  it("inside counts the border", function()
    assert.is_true(fl.inside({ x = 0, y = 20, width = 996, height = 696 }, 2, area))
    assert.is_false(fl.inside({ x = 0, y = 20, width = 997, height = 696 }, 2, area))
    assert.is_false(fl.inside({ x = -1, y = 20, width = 10, height = 10 }, 0, area))
  end)
  it("clamp slides a client in at the nearest edge, keeping its size", function()
    assert.same({ x = 0, y = 20, width = 200, height = 100 },
      fl.clamp({ x = -150, y = -40, width = 200, height = 100 }, 0, area))
    assert.same({ x = 796, y = 616, width = 200, height = 100 },
      fl.clamp({ x = 3000, y = 900, width = 200, height = 100 }, 2, area))
  end)
  it("clamp shrinks a client larger than the area", function()
    assert.same({ x = 0, y = 20, width = 996, height = 696 },
      fl.clamp({ x = 50, y = 50, width = 1400, height = 900 }, 2, area))
  end)
end)

describe("floatlayer.gather", function()
  local area = { x = 0, y = 0, width = 1000, height = 800 }
  local IN, OFF = { x = 10, y = 10, width = 100, height = 100 }, { x = 1500, y = 10, width = 100, height = 100 }
  it("brings the line's floating clients that stray off the workarea", function()
    local out = fl.gather({
      c(1, { floating = true, here = true, geo = IN, bw = 1 }),
      c(2, { floating = true, here = true, geo = OFF, bw = 1 }),
      c(3, { here = true, geo = OFF }),
      c(4, { floating = true, here = true, geo = OFF, minimized = true }),
      c(5, { floating = true, here = true, geo = OFF, sticky = true }),
    }, area)
    assert.same({ { id = 2, geo = { x = 898, y = 10, width = 100, height = 100 }, move = false },
                  { id = 5, geo = { x = 900, y = 10, width = 100, height = 100 }, move = false } }, out)
  end)
  it("takes another screen's floating clients to the line, not its pin board", function()
    local out = fl.gather({
      c(1, { floating = true, geo = IN }),
      c(2, { floating = true, sticky = true, geo = IN }),
      c(3, { floating = true, dock = true, geo = IN }),
    }, area)
    assert.same({ { id = 1, geo = IN, move = true } }, out)
  end)
end)

describe("floatlayer.stash", function()
  it("hides the line's shown floating clients", function()
    local action, ids = fl.stash({ c(1, { floating = true }), c(2, {}), c(3, { floating = true, sticky = true }),
      c(4, { floating = true, minimized = true }), c(5, { floating = true, scratch = true }), c(6, { floating = true }) })
    assert.equal("hide", action)
    assert.same({ 1, 6 }, ids)
  end)
  it("shows them all again when some are stashed", function()
    local action, ids = fl.stash({ c(1, { floating = true, hidden = true, stashed = true }), c(2, { floating = true }) })
    assert.equal("show", action)
    assert.same({ 1 }, ids)
  end)
  it("nil when there is nothing to hide", function()
    assert.is_nil(fl.stash({ c(1, {}) }))
  end)
end)
