local regchip = require("vimado.regchip")
local registers = require("vimado.registers")

describe("regchip.state", function()
  local classes = { [1] = "firefox", [2] = "kitty", [3] = "mpv", [4] = "nvim", [5] = "zathura" }

  it("is nil while no register holds a hidden cut", function()
    local r = registers.new()
    assert.is_nil(regchip.state(r:list(), {}, classes))
    r:store({ op = "yank", ids = { 1 } })
    assert.is_nil(regchip.state(r:list(), { [1] = true }, classes)) -- a copy isn't held
    r:store({ op = "cut", ids = { 2 } })
    assert.is_nil(regchip.state(r:list(), {}, classes)) -- cut, but still on a line
  end)

  it("counts each held client once, glyphs in :registers order, then +n", function()
    local r = registers.new()
    r:store({ op = "cut", ids = { 4, 5 } }, "a")
    r:store({ op = "cut", ids = { 1, 2 } })
    r:store({ op = "cut", ids = { 3 } })
    local hidden = { [1] = true, [2] = true, [3] = true, [4] = true, [5] = true }
    local st = regchip.state(r:list(), hidden, classes)
    assert.are.equal(5, st.count)
    -- "" and "1 hold 3, "2 holds 1 and 2, "a 4 and 5
    assert.are.same({ "▷", "◇", "◐" }, st.glyphs)
    assert.are.equal(2, st.more)
    assert.are.same({ mark = '"', count = "5", glyphs = "▷◇◐ +2" }, regchip.words(st))
  end)

  it("leaves out +n when every glyph shows; an unknown class gets the fallback", function()
    local r = registers.new()
    r:store({ op = "cut", ids = { 9 } })
    local st = regchip.state(r:list(), { [9] = true }, {})
    assert.are.same({ mark = '"', count = "1", glyphs = "▪" }, regchip.words(st))
  end)
end)

describe("regchip.style", function()
  local role = { wibar_fg = "#111111", wibar_bg = "#eeeeee", fg_1 = "#010101", fg_2 = "#020202",
    fg_3 = "#030303", surface_2 = "#202020", accent = "#ff0000" }

  it("manga: an outlined pocket on the bar ground; nahui: a soft surface-2 chip", function()
    local m = regchip.style("manga", role)
    assert.are.equal(role.wibar_fg, m.frame)
    assert.are.equal(role.wibar_bg, m.bg)
    local n = regchip.style("nahui", role)
    assert.is_nil(n.frame)
    assert.are.equal(role.surface_2, n.bg)
    assert.are.equal(4, n.radius)
  end)

  it("never takes the accent", function()
    for _, skin in ipairs({ "manga", "nahui" }) do
      for _, v in pairs(regchip.style(skin, role)) do assert.are_not.equal(role.accent, v) end
    end
  end)
end)
