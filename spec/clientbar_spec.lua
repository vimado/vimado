local clientbar = require("vimado.clientbar")
local clientprops = require("vimado.clientprops")

local ALL = clientbar.shown(clientprops.ORDER)

local function ids(f)
  local r = {}
  for i, e in ipairs(f.props) do r[i] = e.id end
  return r
end

describe("clientbar.center", function()
  it("centres a short title over the whole bar, not the gap between groups", function()
    -- 400 wide, nothing left, 72px of controls right: still centred at 200
    local x, w = clientbar.center(400, 0, 72, 100, 6)
    assert.are.equal(100, w)
    assert.are.equal(150, x)
  end)

  it("cuts a long title to the room the wider group leaves on both sides", function()
    local x, w = clientbar.center(400, 10, 72, 1000, 6)
    assert.are.equal(400 - 2 * 78, w)
    assert.are.equal(78, x)
  end)

  it("never goes negative on a bar narrower than its groups", function()
    local x, w = clientbar.center(100, 0, 72, 50, 6)
    assert.are.equal(0, w)
    assert.are.equal(50, x)
  end)
end)

describe("clientbar.foot", function()
  local tiled = { class = "kitty", floating = false }

  it("carries the class and the layout glyph and label", function()
    local f = clientbar.foot(tiled, false, "tile", "manga", ALL)
    assert.are.equal("kitty", f.class)
    assert.are.same({ name = "tile", glyph = "田", label = "master" }, f.layout)
    assert.are.same({}, f.props)
  end)

  it("falls back to 田 and the engine name for an unknown layout", function()
    local f = clientbar.foot({}, false, "weird", "nahui", ALL)
    assert.are.equal("", f.class)
    assert.are.same({ name = "weird", glyph = "田", label = "weird" }, f.layout)
  end)

  it("puts the master glyph first, then the client's properties in order", function()
    local c = { class = "kitty", marked = true, sticky = true, vimado_frozen = true }
    assert.are.same({ "master", "sticky", "frozen", "marked" }, ids(clientbar.foot(c, true, "tile", "manga", ALL)))
  end)

  it("never marks a floating client as master", function()
    local c = { class = "mpv", floating = true, ontop = true }
    assert.are.same({ "floating", "ontop" }, ids(clientbar.foot(c, true, "tile", "manga", ALL)))
  end)

  it("keeps only the properties the knob shows", function()
    local c = { class = "kitty", marked = true, sticky = true, maximized = true }
    local f = clientbar.foot(c, true, "tile", "nahui", clientbar.shown({ "maximized", "master" }))
    assert.are.same({ "master", "maximized" }, ids(f))
    assert.are.equal("master", f.props[1].icon)
    assert.are.same({}, ids(clientbar.foot(c, true, "tile", "nahui", clientbar.shown({}))))
  end)
end)

describe("clientbar.key", function()
  local c = { class = "kitty" }
  local base = clientbar.key(clientbar.foot(c, true, "tile", "manga", ALL), true, "#ff0000")

  it("is stable for an unchanged foot", function()
    assert.are.equal(base, clientbar.key(clientbar.foot(c, true, "tile", "manga", ALL), true, "#ff0000"))
  end)

  it("changes with focus, ink, layout, class and properties", function()
    local function k(cl, m, l, f, a) return clientbar.key(clientbar.foot(cl, m, l, "manga", ALL), f, a) end
    assert.are_not.equal(base, k(c, true, "tile", false, "#ff0000"))
    assert.are_not.equal(base, k(c, true, "tile", true, "#00ff00"))
    assert.are_not.equal(base, k(c, true, "max", true, "#ff0000"))
    assert.are_not.equal(base, k({ class = "mpv" }, true, "tile", true, "#ff0000"))
    assert.are_not.equal(base, k(c, false, "tile", true, "#ff0000"))
    assert.are_not.equal(base, k({ class = "kitty", ontop = true }, true, "tile", true, "#ff0000"))
  end)
end)
