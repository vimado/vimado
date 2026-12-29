local cr = require("vimado.client_rules")

describe("client_rules.check", function()
  local function check(t) return cr.check(t) end

  it("accepts an empty list and defaults to one", function()
    assert.is_nil(check{})
    assert.is_nil(check(require("vimado.defaults").client_rules))
  end)

  it("accepts rule, rule_any, except, except_any and properties", function()
    assert.is_nil(check{
      { rule = { class = "firefox" }, properties = { floating = true } },
      { rule_any = { class = { "a", "b" }, type = "dialog" },
        except = { name = "skip" }, properties = { ontop = false } },
      { except_any = { role = { "pop-up", "bubble" } }, properties = { width = 800 } },
    })
  end)

  it("rejects a non-table", function()
    assert.matches("'client_rules' must be a table", check("nope"))
  end)

  it("rejects a map", function()
    assert.matches("'client_rules' must be a list of rules", check{ x = {} })
  end)

  it("rejects an unknown top-level field", function()
    assert.matches("'client_rules%[1%]': unknown field 'callback'", check{ { callback = "x", properties = {} } })
  end)

  it("rejects a missing properties table", function()
    assert.matches("'client_rules%[1%]': a rule needs a 'properties' table", check{ { rule = {} } })
  end)

  it("rejects unknown matchers", function()
    assert.matches("unknown matcher 'title'", check{ { rule = { title = "x" }, properties = {} } })
  end)

  it("rejects empty or bad matcher values", function()
    assert.matches("'client_rules%[1%]'.rule%.class must be a non%-empty string",
      check{ { rule = { class = "" }, properties = {} } })
    assert.matches("'client_rules%[1%]'.rule_any%.class%[2%] must be a non%-empty string",
      check{ { rule_any = { class = { "a", "" } }, properties = {} } })
    assert.matches("list must not be empty",
      check{ { rule = { class = {} }, properties = {} } })
  end)

  it("rejects unknown property keys", function()
    assert.matches("unknown key 'callback'", check{ { properties = { callback = "x" } } })
  end)

  it("refuses properties awesome does nothing with, naming what to use", function()
    assert.matches("properties%.honor_size_hints: .*use 'size_hints_honor'",
      check{ { properties = { honor_size_hints = true } } })
    assert.matches("properties%.master: awesome ignores it .*setmaster",
      check{ { properties = { master = true } } })
    assert.matches("properties%.slave: awesome ignores it .*setslave",
      check{ { properties = { slave = false } } })
    assert.is_nil(check{ { properties = { size_hints_honor = false } } })
  end)

  it("accepts no property it also refuses", function()
    for k in pairs(cr.NO_EFFECT) do assert.is_nil(cr.PROPERTIES[k], k) end
  end)

  it("rejects bad property value types", function()
    assert.matches("floating must be true or false",
      check{ { properties = { floating = "yes" } } })
    assert.matches("width must be a number",
      check{ { properties = { width = "800" } } })
    assert.matches("border_color must be a string",
      check{ { properties = { border_color = 1 } } })
    assert.matches("screen must be a screen index",
      check{ { properties = { screen = {} } } })
    assert.matches("placement must be a placement name",
      check{ { properties = { placement = 1 } } })
    assert.matches("unknown placement 'nowhere'",
      check{ { properties = { placement = "nowhere" } } })
  end)
end)

describe("client_rules.resolve", function()
  local function fake_awful()
    return { placement = { centered = "CENTER", no_offscreen = "NO_OFF" } }
  end

  local function fake_screen()
    local screens = {
      { name = "DP-1", outputs = { ["DP-1"] = {} } },
      { name = "DP-2", outputs = { ["DP-2"] = {} } },
    }
    local function screen(_, prev)
      if prev == nil then return screens[1] end
      for i, s in ipairs(screens) do
        if prev == s then return screens[i + 1] end
      end
    end
    debug.setmetatable(screen, { __index = screens })
    return screen
  end

  it("converts placement names and screen refs to lazy indices", function()
    local screen = fake_screen()
    local rules = cr.resolve({
      { rule = { class = "mpv" }, properties = { placement = "centered", screen = 2, floating = true } },
      { rule = { class = "x" }, properties = { screen = "DP-1" } },
      { rule = { class = "y" }, properties = { screen = "DP-2" } },
    }, fake_awful(), screen)
    assert.are.equal("CENTER", rules[1].properties.placement)
    assert.are.equal(2, rules[1].properties.screen("client"))
    assert.are.equal("DP-1", screen[rules[2].properties.screen("client")].name)
    assert.are.equal("DP-2", screen[rules[3].properties.screen("client")].name)
    assert.is_true(rules[1].properties.floating)
  end)

  it("returns nil for an unknown placement", function()
    local rules = cr.resolve({ { properties = { placement = "missing" } } }, fake_awful(), nil)
    assert.is_nil(rules[1].properties.placement)
  end)

  it("returns nil for a missing screen", function()
    local rules = cr.resolve({ { properties = { screen = 9 } } }, nil, fake_screen())
    assert.is_nil(rules[1].properties.screen("client"))
    local rules2 = cr.resolve({ { properties = { screen = "HDMI-0" } } }, nil, fake_screen())
    assert.is_nil(rules2[1].properties.screen("client"))
  end)

  it("passes other properties through unchanged", function()
    local rules = cr.resolve({ { properties = { floating = true, width = 400 } } }, nil, nil)
    assert.is_true(rules[1].properties.floating)
    assert.are.equal(400, rules[1].properties.width)
  end)
end)
