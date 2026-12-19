local onboard = require("vimado.onboard")
local tokens = require("vimado.tokens")

describe("onboard", function()
  it("covers all 10 themes", function()
    assert.equal(10, #onboard.themes())
  end)

  it("colors name the scheme and use the theme's surfaces", function()
    for _, id in ipairs(onboard.themes()) do
      local xml = onboard.colors(id)
      assert.matches('<color_scheme name="vimado-' .. id .. '"', xml, 1, true)
      assert.matches("</color_scheme>", xml, 1, true)
      -- every colour is four floats in 0..1
      for v in xml:gmatch('rgba="([^"]*)"') do
        local n = 0
        for f in v:gmatch("[^,]+") do n = n + 1; assert.is_true(tonumber(f) >= 0 and tonumber(f) <= 1) end
        assert.equal(4, n)
      end
    end
  end)

  it("converts #rrggbb exactly", function()
    local th = tokens.themes["manga-kami"]
    local r, g, b = th.surface_0:match("^#(%x%x)(%x%x)(%x%x)$")
    local want = ("%.3f,%.3f,%.3f,1.0"):format(tonumber(r, 16) / 255, tonumber(g, 16) / 255, tonumber(b, 16) / 255)
    assert.matches('element="background" rgba="' .. want .. '"', onboard.colors("manga-kami"), 1, true)
  end)

  it("pressed keys use the accent", function()
    local th = tokens.themes["nahui-midnight"]
    local r, g, b = th.accent:match("^#(%x%x)(%x%x)(%x%x)$")
    local want = ("%.3f,%.3f,%.3f,1.0"):format(tonumber(r, 16) / 255, tonumber(g, 16) / 255, tonumber(b, 16) / 255)
    local pressed = onboard.colors("nahui-midnight"):match('<key pressed="true">(.-)</key>')
    assert.matches('element="fill" rgba="' .. want .. '"', pressed, 1, true)
  end)

  it("theme names the colour scheme and is flat", function()
    local xml = onboard.theme("manga-kami")
    assert.matches("<color_scheme>vimado-manga-kami</color_scheme>", xml, 1, true)
    assert.matches("<key_style>flat</key_style>", xml, 1, true)
  end)

  it("files are keyed by name and carry the marker", function()
    local files = onboard.files("manga-kami")
    assert.is_truthy(files["vimado-manga-kami.colors"])
    assert.is_truthy(files["vimado-manga-kami.theme"])
    for _, text in pairs(files) do assert.is_true(onboard.ours(text)) end
  end)

  it("keeps a file vimado did not write", function()
    assert.is_true(onboard.ours(nil))
    assert.is_false(onboard.ours("<theme/>"))
  end)

  it("points org.onboard at the installed theme", function()
    assert.are.same({ { "gsettings", "set", "org.onboard", "theme", "/d/vimado-manga-kami.theme" } },
      onboard.gsettings("manga-kami", "/d"))
  end)

  it("rejects an unknown theme", function()
    assert.has_error(function() onboard.colors("nope") end)
    assert.has_error(function() onboard.theme("nope") end)
  end)
end)
