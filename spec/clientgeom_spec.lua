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

describe("clientgeom.wfact (#753)", function()
  local function sum(col, num)
    local s = 0
    for i = 1, num do s = s + col[i] end
    return s
  end
  it("names the layouts whose columns have window factors", function()
    for _, name in ipairs({ "tile", "tileleft", "tilebottom", "tiletop" }) do
      assert.is_true(geom.COLUMN_LAYOUTS[name], name)
    end
    for _, name in ipairs({ "fairv", "fairh", "bsp", "spiral", "dwindle", "max", "fullscreen", "scroll", "floating" }) do
      assert.is_nil(geom.COLUMN_LAYOUTS[name], name)
    end
  end)
  it("seeds missing entries as tile's arrange does, then steps the share", function()
    -- a column that grew by two since its last arrange: awful's normalize met nil here
    local col = geom.wfact({ 1 }, 3, 3, 0.05, 0.05)
    assert.are.equal(3, #col)
    assert.near(1, sum(col, 3), 1e-9)
    assert.near(1 / 3 + 0.05, col[3], 1e-9)
    assert.near(col[1], col[2], 1e-9)
  end)
  it("seeds a missing entry with the smallest factor before it", function()
    local col = geom.wfact({ 0.5, 0.2 }, 1, 3, 0, 0.05)
    assert.near(0.5 / 0.9, col[1], 1e-9)
    assert.near(0.2 / 0.9, col[3], 1e-9)
  end)
  it("re-seeds factors that are not positive numbers", function()
    local col = geom.wfact({ -12, 7, 6 }, 2, 3, 0, 0.05)
    for i = 1, 3 do assert.is_true(col[i] > 0, i) end
    assert.near(1, sum(col, 3), 1e-9)
  end)
  it("keeps the others' proportions", function()
    local col = geom.wfact({ 0.25, 0.5, 0.25 }, 1, 3, 0.25, 0.05)
    assert.near(0.5, col[1], 1e-9)
    assert.near(1 / 3, col[2], 1e-9)
    assert.near(1 / 6, col[3], 1e-9)
  end)
  it("clamps a counted step to [min, 1 - min * (num - 1)]", function()
    local up = geom.wfact({ 1, 1, 1 }, 2, 3, -0.95, 0.05)
    assert.near(0.05, up[2], 1e-9)
    local down = geom.wfact({ 1, 1, 1 }, 2, 3, 0.95, 0.05)
    assert.near(0.9, down[2], 1e-9)
    assert.near(0.05, down[1], 1e-9)
    assert.near(0.05, down[3], 1e-9)
  end)
  it("lowers min when the column cannot give every client min", function()
    local col = geom.wfact({}, 1, 25, -1, 0.05)
    assert.near(1 / 25, col[1], 1e-9)
    assert.near(1, sum(col, 25), 1e-9)
  end)
  it("leaves entries past num alone and does not touch the input", function()
    local input = { 1, 1, 0.3 }
    local col = geom.wfact(input, 1, 2, 0.1, 0.05)
    assert.are.equal(0.3, col[3])
    assert.same({ 1, 1, 0.3 }, input)
  end)
  it("returns nil when there is nothing to share", function()
    assert.is_nil(geom.wfact({ 1 }, 1, 1, 0.05, 0.05))
    assert.is_nil(geom.wfact({}, 1, 0, 0.05, 0.05))
    assert.is_nil(geom.wfact({}, 0 / 0, 0, 0.05, 0.05))  -- awful.client.idx when column_count > clients
    assert.is_nil(geom.wfact({}, 4, 3, 0.05, 0.05))
    assert.is_nil(geom.wfact({}, 1.5, 3, 0.05, 0.05))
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
