local config = require("vimado.config")

describe("config", function()
  it("has core knobs", function()
    assert.are.equal("Mod4", config.modkey)
    assert.is_string(config.terminal)
  end)

  it("mirrors the mockup flavor toggles", function()
    assert.is_boolean(config.show_registration)
    assert.are.equal("ZAWA ZAWA", config.wallpaper_sfx)
  end)

  it("has dynamic lines: no fixed tags, a line cap (ADR 0015)", function()
    assert.is_nil(config.tags)
    assert.is_nil(config.app_tags)
    assert.are.equal(20, config.max_lines)
  end)

  it("has power commands for the dialog", function()
    for _, k in ipairs({ "lock", "suspend", "reboot", "shutdown" }) do
      assert.is_string(config.power[k])
    end
  end)

  it("has JP kana for each SFX option", function()
    assert.are.equal("ザワザワ", config.wallpaper_sfx_jp["ZAWA ZAWA"])
  end)

  it("finds the checkout it lives in", function()
    assert.matches("^/.*/$", config.root)
    assert.is_truthy(io.open(config.root .. "theme.lua"))
    assert.is_truthy(io.open(config.root .. "rofi/vimado.rasi"))
  end)
end)
