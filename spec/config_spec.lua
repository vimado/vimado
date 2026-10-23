local config = require("vimado.config")

describe("config", function()
  it("has core knobs", function()
    assert.are.equal("Mod4", config.modkey)
    assert.is_string(config.terminal)
    assert.is_string(config.launcher_cmd)
  end)

  it("mirrors the mockup flavor toggles", function()
    assert.is_boolean(config.tag_inks)
    assert.is_boolean(config.show_registration)
    assert.are.equal("ZAWA ZAWA", config.wallpaper_sfx)
  end)

  it("defines 9 tags with name/layout/ink", function()
    assert.are.equal(9, #config.tags)
    assert.are.equal("dev", config.tags[1].name)
    assert.are.equal("blue", config.tags[1].ink)
    assert.are.equal("red",  config.tags[2].ink)
    assert.is_nil(config.tags[2].layout) -- tile, tilebottom on portrait
    assert.are.equal("fairh", config.tags[3].layout)
  end)

  it("has power commands for the dialog", function()
    for _, k in ipairs({ "lock", "reboot", "shutdown" }) do
      assert.is_string(config.power[k])
    end
  end)

  it("has JP kana for each SFX option", function()
    assert.are.equal("ザワザワ", config.wallpaper_sfx_jp["ZAWA ZAWA"])
  end)

  it("finds the checkout it lives in", function()
    assert.matches("^/.*/$", config.root)
    assert.is_truthy(io.open(config.root .. "theme.lua"))
    assert.matches(config.root .. "rofi/manga.rasi", config.launcher_cmd, 1, true)
  end)
end)
