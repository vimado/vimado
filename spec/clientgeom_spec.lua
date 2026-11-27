local geom = require("vimado.clientgeom")
local clientmode = require("vimado.clientmode")
local modal = require("vimado.modal")
local normal = require("vimado.modes.normal")

local G = { x = 100, y = 100, width = 400, height = 300 }

describe("clientgeom.move", function()
  it("moves n steps in a direction", function()
    assert.same({ x = 40, y = 100, width = 400, height = 300 }, geom.move(G, "left", 3, 20))
    assert.same({ x = 100, y = 160, width = 400, height = 300 }, geom.move(G, "down", 3, 20))
    assert.same({ x = 120, y = 100, width = 400, height = 300 }, geom.move(G, "right", 1, 20))
    assert.same({ x = 100, y = 80, width = 400, height = 300 }, geom.move(G, "up", 1, 20))
  end)
  it("rejects an unknown direction", function()
    assert.has_error(function() geom.move(G, "sideways", 1, 20) end)
  end)
end)

describe("clientgeom.resize", function()
  it("right / down grow, left / up shrink, the origin stays", function()
    assert.same({ x = 100, y = 100, width = 440, height = 300 }, geom.resize(G, "right", 2, 20, 60))
    assert.same({ x = 100, y = 100, width = 400, height = 320 }, geom.resize(G, "down", 1, 20, 60))
    assert.same({ x = 100, y = 100, width = 380, height = 300 }, geom.resize(G, "left", 1, 20, 60))
    assert.same({ x = 100, y = 100, width = 400, height = 240 }, geom.resize(G, "up", 3, 20, 60))
  end)
  it("stops at the minimum", function()
    assert.are.equal(60, geom.resize(G, "left", 100, 20, 60).width)
  end)
  it("a client already below the minimum doesn't grow when shrunk", function()
    local small = { x = 0, y = 0, width = 40, height = 40 }
    assert.are.equal(40, geom.resize(small, "left", 1, 20, 60).width)
  end)
end)

describe("client mode keytable", function()
  local calls, st, kt

  local function press(key)
    local actions
    st, actions = modal.feed(st, {}, key, "press")
    for _, a in ipairs(actions) do
      if a.kind == "run" then a.fn(a.ctx) end
    end
  end

  before_each(function()
    calls = {}
    local fx = setmetatable({}, { __index = function(_, name)
      return function(...) calls[#calls + 1] = { name, ... } end
    end })
    kt = clientmode.keytable(fx)
    st = modal.start(kt, { name = "client" })
  end)

  it("hjkl move, HJKL resize, counts multiply", function()
    for _, k in ipairs({ "h", "3", "j", "k", "l", "H", "2", "J", "K", "L" }) do press(k) end
    assert.same({ { "move", "left", 1 }, { "move", "down", 3 }, { "move", "up", 1 },
                  { "move", "right", 1 }, { "resize", "left", 1 }, { "resize", "down", 2 },
                  { "resize", "up", 1 }, { "resize", "right", 1 } }, calls)
  end)

  it("f m o toggle floating, maximize, raise", function()
    for _, k in ipairs({ "f", "m", "o" }) do press(k) end
    assert.same({ { "float" }, { "maximize" }, { "raise" } }, calls)
  end)
end)

describe("<C-w>m", function()
  it("enters client mode from normal mode", function()
    local called = {}
    local cmd = setmetatable({}, { __index = function(_, name)
      return function() called[#called + 1] = name end
    end })
    local st = modal.start(normal.keytable(cmd), { name = "normal" })
    local actions
    st, actions = modal.feed(st, { "Control" }, "w", "press")
    st, actions = modal.feed(st, {}, "m", "press")
    for _, a in ipairs(actions) do if a.kind == "run" then a.fn(a.ctx) end end
    assert.same({ "client_mode" }, called)
  end)
end)
