local luacompat = require("vimado.luacompat")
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

describe("clientgeom.place", function()
  local AREA = { x = 0, y = 20, width = 1000, height = 700 }
  local C = { x = 5, y = 5, width = 200, height = 100 }

  it("puts the client in grid cell 1-9 of the area, keeping its size", function()
    local xs, ys = { 0, 400, 800 }, { 20, 320, 620 }
    for n = 1, 9 do
      local g = geom.place(C, AREA, n, 0)
      assert.same({ x = xs[(n - 1) % 3 + 1], y = ys[luacompat.idiv(n - 1, 3) + 1], width = 200, height = 100 }, g)
    end
  end)

  it("counts the border on both sides", function()
    assert.same({ x = 796, y = 616, width = 200, height = 100 }, geom.place(C, AREA, 9, 2))
    assert.same({ x = 398, y = 318, width = 200, height = 100 }, geom.place(C, AREA, 5, 2))
  end)

  it("rejects a cell outside 1-9", function()
    assert.has_error(function() geom.place(C, AREA, 0, 0) end)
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

  it("f o toggle floating, raise; m n z mark, minimize, freeze (ADR 0016)", function()
    for _, k in ipairs({ "f", "o", "m", "n", "z" }) do press(k) end
    assert.same({ { "float" }, { "raise" }, { "mark" }, { "minimize" }, { "freeze" } }, calls)
  end)

  it("stays after a once-run's action until it idles (after = insert)", function()
    assert.are.equal("insert", kt.after)
    assert.are.equal(clientmode.AFTER_TIMEOUT, kt.after_timeout)
  end)

  it("toggles vivid's client properties", function()
    for _, k in ipairs({ "\\", "|", "t", "b", "s", "y" }) do press(k) end
    assert.same({ { "toggle", "maximized_horizontal" }, { "toggle", "maximized_vertical" },
                  { "toggle", "ontop" }, { "toggle", "below" }, { "toggle", "sticky" },
                  { "fullscreen" } }, calls)
  end)

  it("- / = step the opacity, , the titlebar, r the rules, i the info toast", function()
    for _, k in ipairs({ "-", "=", ",", "r", "i" }) do press(k) end
    assert.same({ { "opacity", -1 }, { "opacity", 1 }, { "titlebar" }, { "rules" }, { "info" } }, calls)
  end)

  it("g1-g9 place the client on the grid; digits stay counts", function()
    for n = 1, 9 do press("g"); press(tostring(n)) end
    local want = {}
    for n = 1, 9 do want[n] = { "place", n } end
    assert.same(want, calls)
    calls = {}
    press("1"); press("2"); press("l")
    assert.same({ { "move", "right", 12 } }, calls)
  end)

  it("leaves the dropped and #217 keys unbound (p docks, #646)", function()
    for _, k in ipairs({ "/", "`", "d", "u" }) do assert.is_nil(kt[k]) end
  end)
end)

describe("clientmode.info_text", function()
  it("lists the client's name and state", function()
    local text = clientmode.info_text({ name = "vim", class = "kitty", floating = true, ontop = false,
      sticky = false, fullscreen = false, maximized = false, maximized_horizontal = false,
      maximized_vertical = false, below = false, opacity = 0.8 })
    assert.matches("^kitty: vim\n", text)
    assert.matches("floating: true", text)
    assert.matches("opacity: 0.8", text)
  end)
end)

describe("z", function()
  it("enters client mode from normal mode (ADR 0016; ^W m before)", function()
    local called = {}
    local cmd = setmetatable({}, { __index = function(_, name)
      return function() called[#called + 1] = name end
    end })
    local st = modal.start(normal.keytable(cmd), { name = "normal" })
    local actions
    st, actions = modal.feed(st, {}, "z", "press")
    for _, a in ipairs(actions) do if a.kind == "run" then a.fn(a.ctx) end end
    assert.same({ "client_mode" }, called)
  end)
end)
