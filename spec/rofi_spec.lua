local rofi = require("vimado.rofi")
local tokens = require("vimado.tokens")

describe("rofi", function()
  local role = tokens.themes["manga-yoru"]

  it("renders every rasi variable from the theme role", function()
    local s = rofi.vars(role, { color = "#112233" })
    assert.matches("bg: " .. role.bg .. ";", s, 1, true)
    assert.matches("row-bg: " .. role.row_active_bg .. ";", s, 1, true)
    assert.matches("accent-fg: " .. role.accent_fg .. ";", s, 1, true)
  end)

  it("lets the ink replace the theme accent", function()
    assert.matches("accent: #112233;", rofi.vars(role, { color = "#112233" }), 1, true)
  end)

  it("keeps the nahui accent over the tag ink", function()
    local nahui = tokens.themes["nahui-midnight"]
    local s = rofi.vars(nahui, { color = "#112233" }, "nahui")
    assert.matches("accent: " .. nahui.accent .. ";", s, 1, true)
    assert.matches("row-bg: " .. nahui.row_active_bg .. ";", s, 1, true)
    assert.matches("bg: " .. nahui.bg .. ";", s, 1, true)
  end)

  it("renders every theme's role tokens", function()
    for id, r in pairs(tokens.themes) do
      assert.has_no.errors(function() rofi.vars(r, { color = "#112233" }, id:match("^%l+")) end)
    end
  end)

  it("passes the skin through the command", function()
    local nahui = tokens.themes["nahui-paper"]
    local c = rofi.command("/opt/", nahui, { color = "#112233" }, nil, "nahui")
    assert.matches("accent: " .. nahui.accent .. ";", c, 1, true)
  end)

  it("fails on a role missing a token", function()
    assert.has_error(function() rofi.vars({}, { color = "#000000" }) end)
  end)

  it("builds a quoted drun command with the terminal", function()
    local c = rofi.command("/o'pt/", role, { color = "#112233" }, "kitty")
    assert.matches("^rofi %-show drun %-theme '/o'\\''pt/rofi/vimado%.rasi'", c)
    assert.matches("-terminal 'kitty'", c, 1, true)
  end)

  it("passes the session DPI (rofi ignores Xft.dpi)", function()
    local c = rofi.command("/opt/", role, { color = "#112233" }, nil, nil, 144)
    assert.matches(" -dpi 144", c, 1, true)
    assert.is_nil(rofi.command("/opt/", role, { color = "#112233" }):find("-dpi", 1, true))
  end)
end)
