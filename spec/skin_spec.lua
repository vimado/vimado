local skin = require("vimado.skin")
local tokens = require("vimado.tokens")

describe("skin", function()
  it("derives the skin from the theme id prefix", function()
    assert.are.equal("manga", skin.of("manga-kami"))
    assert.are.equal("manga", skin.of("manga-sakura"))
    assert.are.equal("nahui", skin.of("nahui-midnight"))
    assert.are.equal("nahui", skin.of("nahui-paper"))
  end)

  it("knows the skin of every generated theme", function()
    for id in pairs(tokens.themes) do assert.is_truthy(skin.traits[skin.of(id)], id) end
  end)

  it("rejects a theme without a known skin prefix", function()
    assert.has_error(function() skin.of("sepia") end)
    assert.has_error(function() skin.of("paper") end)
    assert.has_error(function() skin.of(nil) end)
  end)

  it("gives both skins the same string keys", function()
    for _, a in ipairs(skin.NAMES) do
      for _, b in ipairs(skin.NAMES) do
        for k in pairs(skin.strings[a]) do assert.is_string(skin.strings[b][k], b .. "." .. k) end
      end
    end
  end)

  it("speaks nahui in sentence case, without kaomoji", function()
    assert.matches("^%u", skin.strings.nahui.empty)
    for k, s in pairs(skin.strings.nahui) do
      -- kaomoji are non-ASCII; nahui's only non-ASCII marks are », →, … and ·
      local bare = s:gsub("»", ""):gsub("→", ""):gsub("…", ""):gsub("·", "")
      assert.is_nil(bare:find("[\128-\255]"), k)
    end
  end)

  it("speaks manga in lowercase", function()
    for k, s in pairs(skin.strings.manga) do
      -- file names and the desktop-entry key are literal, not copy
      local bare = s:gsub("docs/[%w_./]+", ""):gsub("NoDisplay", "")
      assert.are.equal(bare:lower(), bare, k)
    end
  end)

  it("reads the active skin through t() (#478)", function()
    skin.use("nahui")
    assert.are.equal(skin.strings.nahui.pal_nomatch, skin.t("pal_nomatch"))
    skin.use("manga")
    assert.are.equal(skin.strings.manga.pal_nomatch, skin.t("pal_nomatch"))
  end)

  it("keeps format specifiers in step across the skins (#478)", function()
    local function specs(s)
      local out = {}
      for sp in s:gmatch("%%[%-%d%.]*[sdq]") do out[#out + 1] = sp end
      table.sort(out)
      return table.concat(out, " ")
    end
    for k, m in pairs(skin.strings.manga) do
      assert.are.equal(specs(m), specs(skin.strings.nahui[k]), k)
    end
  end)

  it("has a verb for every power.critical_action (#141)", function()
    local settings = require("vimado.settings")
    for _, sk in ipairs({ "manga", "nahui" }) do
      for action in pairs(settings.CRITICAL_ACTIONS) do
        assert.is_string(skin.text(sk, "verb_" .. action))
      end
      assert.are.equal("power off", skin.text(sk, "verb_poweroff"))
    end
  end)

  it("text() fails fast on an unknown skin or key", function()
    assert.are.equal(skin.strings.nahui.launcher_prompt, skin.text("nahui", "launcher_prompt"))
    assert.has_error(function() skin.text("nahui", "nope") end)
    assert.has_error(function() skin.text("sepia", "launcher_prompt") end)
  end)

  it("merges the nahui screen edge over the density metrics", function()
    local m = { gap = 8, gap_outer = 10, useless_gap = 4, density = "normal" }
    skin.apply_metrics(m, "nahui")
    assert.are.equal(8, m.gap_outer)
    assert.are.equal(8, m.gap)
  end)

  it("gives nahui its 26px bar at normal density only", function()
    local m = { wibar_height = 28, density = "normal" }
    skin.apply_metrics(m, "nahui")
    assert.are.equal(26, m.wibar_height)
    local t = { wibar_height = 40, density = "touch" }
    skin.apply_metrics(t, "nahui")
    assert.are.equal(40, t.wibar_height)
  end)

  it("scales the skin's px overrides by the metrics' dpi_scale", function()
    local m = { gap_outer = 15, density = "normal", dpi_scale = 1.5 }
    skin.apply_metrics(m, "nahui")
    assert.are.equal(12, m.gap_outer)
  end)

  it("leaves manga and the other densities alone", function()
    local m = { gap_outer = 10, density = "normal" }
    skin.apply_metrics(m, "manga")
    assert.are.equal(10, m.gap_outer)
    local t = { gap_outer = 12, density = "touch" }
    skin.apply_metrics(t, "nahui")
    assert.are.equal(12, t.gap_outer)
  end)
end)

-- #634: the bar's palette / keyboard buttons idle in a role that reads on the bar
describe("bar_button_ink (#634)", function()
  local tokens, contrast = require("vimado.tokens"), require("vimado.contrast")
  for id, t in pairs(tokens.themes) do
    it(id .. ": the button ink reaches 4.5:1 on wibar_bg", function()
      local role = skin.traits[skin.of(id)].bar_button_ink
      assert.is_string(t[role])
      local r = contrast.ratio(t[role], t.wibar_bg)
      assert.is_true(r >= 4.5, ("%s %s on wibar_bg is %.2f"):format(id, role, r))
    end)
  end
end)
