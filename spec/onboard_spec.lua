local onboard = require("vimado.onboard")
local tokens = require("vimado.tokens")

describe("onboard", function()
  it("covers all 12 themes", function()
    assert.equal(12, #onboard.themes())
  end)

  it("colors are format 2.1 and use the theme's surfaces", function()
    for _, id in ipairs(onboard.themes()) do
      local xml = onboard.colors(id)
      assert.matches('<color_scheme name="vimado-' .. id .. '" format="2.1">', xml, 1, true)
      assert.matches("</color_scheme>", xml, 1, true)
      -- Onboard reads rgb + opacity only; rgba and <key> blocks are dropped
      assert.is_nil(xml:find("rgba=", 1, true))
      assert.is_nil(xml:find("<key[ >]"))
      for v in xml:gmatch(' rgb="([^"]*)"') do assert.matches("^#%x%x%x%x%x%x$", v) end
    end
  end)

  it("writes #rrggbb from the tokens", function()
    local th = tokens.themes["manga-kami"]
    local xml = onboard.colors("manga-kami")
    assert.matches('<layer> <color element="background" rgb="' .. th.surface_0:lower() .. '" opacity="1.0"/> </layer>',
      xml, 1, true)
  end)

  it("states are boolean attributes, before the plain rule of their group", function()
    local th = tokens.themes["nahui-midnight"]
    local xml = onboard.colors("nahui-midnight")
    -- nahui: pressed is accent_soft under the normal label; latched keeps the cap, accent stroke
    assert.matches('element="fill" pressed="true" rgb="' .. th.accent_soft .. '"', xml, 1, true)
    assert.matches('element="stroke" active="true" rgb="' .. th.accent .. '"', xml, 1, true)
    assert.matches('element="fill" active="true" rgb="' .. th.surface_2 .. '"', xml, 1, true)
    assert.matches('element="label" locked="true" rgb="' .. th.accent_fg .. '"', xml, 1, true)
    -- manga: pressed is inverted
    local m = tokens.themes["manga-kami"]
    local mx = onboard.colors("manga-kami")
    assert.matches('element="fill" pressed="true" rgb="' .. m.fg_1 .. '"', mx, 1, true)
    assert.matches('element="label" pressed="true" rgb="' .. m.surface_2 .. '"', mx, 1, true)
    local p = xml:find('element="fill" pressed="true"', 1, true)
    local plain = xml:find('element="fill" rgb="', 1, true)
    assert.is_true(p < plain)
  end)

  it("control keys are a nested key_group of Onboard's key ids", function()
    local xml = onboard.colors("manga-kami")
    local inner = xml:match("<!%-%- control keys %-%->%s*<key_group>(.-)</key_group>")
    assert.matches("LCTL", inner, 1, true)
    assert.matches("BKSP", inner, 1, true)
    assert.matches('element="fill" pressed="true"', inner, 1, true)
  end)

  it("theme names the colour scheme and is flat", function()
    local xml = onboard.theme("manga-kami")
    assert.matches('<theme format="1.3" name="vimado-manga-kami">', xml, 1, true)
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
