local compat = require("vimado.compat")
local measure = require("vimado.measure")

-- fake widgets: a stock class name, private fields, children
local function widget(class, priv, kids)
  return { widget_name = "wibox." .. class, _private = priv or {},
    get_children = function() return kids or {} end }
end
local function text(w, h, priv)
  local tb = widget("widget.textbox", priv)
  tb.get_preferred_size = function() return w, h end
  return tb
end
local CTX = { screen = "s" }

-- under busted compat is the awesome backend: preferred_size asks the textbox
describe("vimado.measure", function()
  it("takes a textbox's text size, an imagebox's image size", function()
    assert.is_false(compat.somewm)
    assert.are.same({ 30, 12 }, { measure(CTX, text(30, 12), 100, 100) })
    local ib = widget("widget.imagebox", { default = { width = 16, height = 8 } })
    assert.are.same({ 16, 8 }, { measure(CTX, ib, 100, 100) })
  end)
  it("matches a class name behind somewm's install path", function()
    local tb = text(30, 12)
    tb.widget_name = "usr.share.somewm.lua.wibox.widget.textbox"
    assert.are.same({ 30, 12 }, { measure(CTX, tb, 100, 100) })
  end)
  it("lets forced sizes win and clamps to the bounds", function()
    assert.are.same({ 50, 12 }, { measure(CTX, text(30, 12, { forced_width = 50 }), 100, 100) })
    assert.are.same({ 20, 10 }, { measure(CTX, text(30, 12), 20, 10) })
  end)
  it("measures an invisible widget as nothing", function()
    assert.are.same({ 0, 0 }, { measure(CTX, text(30, 12, { visible = false }), 100, 100) })
  end)
  it("adds margins around the child, offering it what is left", function()
    local m = widget("container.margin", { left = 4, right = 6, top = 1, bottom = 2 }, { text(30, 12) })
    assert.are.same({ 40, 15 }, { measure(CTX, m, 100, 100) })
    assert.are.same({ 32, 15 }, { measure(CTX, m, 32, 100) })
  end)
  it("stacks fixed children along dir with spacing", function()
    local v = widget("layout.fixed", { dir = "y", spacing = 3 }, { text(30, 12), text(40, 10) })
    assert.are.same({ 40, 25 }, { measure(CTX, v, 100, 100) })
    local h = widget("layout.fixed", { dir = "x", spacing = 2 }, { text(30, 12), text(40, 10) })
    assert.are.same({ 72, 12 }, { measure(CTX, h, 100, 100) })
  end)
  it("ignores spacing in an align layout", function()
    local a = widget("layout.align", { dir = "x", spacing = 9 }, { text(30, 12), text(40, 10) })
    assert.are.same({ 70, 12 }, { measure(CTX, a, 100, 100) })
  end)
  it("asks a vimado widget its own fit, clamped", function()
    local own = { widget_name = "vimado.ui", _private = {}, get_children = function() return {} end }
    function own:fit(_, width) return width - 6, 300 end
    assert.are.same({ 94, 200 }, { measure(CTX, own, 100, 200) })
  end)
  it("sizes any other stock widget by its biggest child", function()
    local bg = widget("container.background", {}, { text(30, 12) })
    local stack = widget("layout.stack", {}, { bg, text(10, 20) })
    assert.are.same({ 30, 20 }, { measure(CTX, stack, 100, 100) })
    assert.are.same({ 0, 0 }, { measure(CTX, widget("container.background"), 100, 100) })
  end)
end)
