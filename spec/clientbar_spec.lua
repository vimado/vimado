local clientbar = require("vimado.clientbar")
local clientprops = require("vimado.clientprops")

local ALL = clientbar.shown(clientprops.ORDER)

local function ids(f)
  local r = {}
  for i, e in ipairs(f.props) do r[i] = e.id end
  return r
end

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

describe("clientbar.head", function()
  it("carries the title and the glyphs the knob shows, nothing per screen (#522)", function()
    local c = { name = "~/dev", class = "kitty", marked = true, sticky = true }
    local h = clientbar.head(c, true, "manga", clientbar.shown({ "marked", "master" }))
    assert.are.equal("~/dev", h.title)
    assert.are.same({ "master", "marked" }, ids(h))
    assert.is_nil(h.layout)
    assert.is_nil(h.class)
  end)

  it("has an empty title and no glyphs for a bare client", function()
    assert.are.same({ title = "", props = {} }, clientbar.head({}, false, "nahui", ALL))
  end)
end)

describe("clientbar.head_key", function()
  local c = { name = "a" }
  local function k(cl, m, f, a) return clientbar.head_key(clientbar.head(cl, m, "manga", ALL), f, a) end
  local base = k(c, true, true, "#ff0000")

  it("is stable for what the head does not draw", function()
    assert.are.equal(base, k({ name = "a", class = "mpv" }, true, true, "#ff0000"))
  end)

  it("changes with title, focus, ink, master and properties", function()
    assert.are_not.equal(base, k({ name = "b" }, true, true, "#ff0000"))
    assert.are_not.equal(base, k(c, true, false, "#ff0000"))
    assert.are_not.equal(base, k(c, true, true, "#00ff00"))
    assert.are_not.equal(base, k(c, false, true, "#ff0000"))
    assert.are_not.equal(base, k({ name = "a", ontop = true }, true, true, "#ff0000"))
  end)
end)

describe("clientbar.split", function()
  it("puts the glyphs in the head, or in the foot when there is one, never in both (#522)", function()
    local head, foot = clientbar.split({ foot = false, props = { "master" } })
    assert.are.same({ { master = true }, nil }, { head, foot })
    head, foot = clientbar.split({ foot = true, props = { "master" } })
    assert.are.same({ {}, { master = true } }, { head, foot })
  end)
end)

describe("clientbar.positions", function()
  it("is the head alone by default, with the zen strip on it", function()
    assert.are.same({ "top" }, clientbar.positions(false, "top"))
  end)

  it("has a bottom bar for the foot, or for a zen strip at the bottom", function()
    assert.are.same({ "top", "bottom" }, clientbar.positions(true, "top"))
    assert.are.same({ "top", "bottom" }, clientbar.positions(false, "bottom"))
  end)
end)
