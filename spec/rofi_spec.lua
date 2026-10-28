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

  it("fails on a role missing a token", function()
    assert.has_error(function() rofi.vars({}, { color = "#000000" }) end)
  end)

  it("builds a quoted drun command with the terminal", function()
    local c = rofi.command("/o'pt/", role, { color = "#112233" }, "kitty")
    assert.matches("^rofi %-show drun %-theme '/o'\\''pt/rofi/vimado%.rasi'", c)
    assert.matches("-terminal 'kitty'", c, 1, true)
  end)
end)
