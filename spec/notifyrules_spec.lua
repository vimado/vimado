local nr = require("vimado.notifyrules")

local INKS = { red = "#f00", blue = "#00f" }

describe("notifyrules.check", function()
  local function check(v) return nr.check(v, INKS) end

  it("accepts the default and a full rule list", function()
    assert.is_nil(check(require("vimado.defaults").notifications))
    assert.is_nil(check{
      rules = { { app = "Slack", preset = "low", ink = "blue", timeout = 5 },
                { title = "^Build failed", urgency = "normal", preset = "critical" },
                { app = "spotify", ignore = true },
                {} },
      template = { manga = function() end, nahui = function() end },
    })
  end)

  it("rejects an unknown key", function()
    assert.matches("unknown key 'notifications.presets'", check{ presets = {} })
  end)

  it("rejects a rules map", function()
    assert.matches("'notifications.rules' must be a list", check{ rules = { x = {} } })
  end)

  it("rejects an unknown rule field and names the known ones", function()
    assert.matches("'notifications.rules%[1%]': unknown field 'class' %(one of: app, title, urgency, ignore",
      check{ rules = { { class = "x" } } })
  end)

  it("rejects a wrong type", function()
    assert.matches("'notifications.rules%[2%].timeout' must be a number",
      check{ rules = { {}, { timeout = "5" } } })
    assert.matches("'notifications.rules%[1%].ignore' must be a boolean", check{ rules = { { ignore = 1 } } })
  end)

  it("rejects a broken title pattern", function()
    assert.matches("title' is not a valid Lua pattern", check{ rules = { { title = "[" } } })
  end)

  it("rejects an unknown urgency, preset or ink", function()
    assert.matches("urgency' must be one of: critical, low, normal", check{ rules = { { urgency = "high" } } })
    assert.matches("preset' must be one of", check{ rules = { { preset = "loud" } } })
    assert.matches("ink' must be one of: blue, red", check{ rules = { { ink = "teal" } } })
  end)

  it("rejects a negative timeout", function()
    assert.matches("timeout' must be 0", check{ rules = { { timeout = -1 } } })
  end)

  it("takes a template per skin, functions only", function()
    assert.matches("unknown key 'notifications.template.dunst' %(one of: manga, nahui%)",
      check{ template = { dunst = function() end } })
    assert.matches("'notifications.template.manga' must be a function", check{ template = { manga = "x" } })
  end)
end)

describe("notifyrules.urgency", function()
  it("names the D-Bus hint, a name or nothing", function()
    assert.equal("low", nr.urgency("\0"))
    assert.equal("critical", nr.urgency("\2"))
    assert.equal("normal", nr.urgency(1))
    assert.equal("critical", nr.urgency("critical"))
    assert.equal("normal", nr.urgency(nil))
    assert.equal("normal", nr.urgency("odd"))
  end)
end)

describe("notifyrules.match", function()
  local rules = {
    { app = "Slack", preset = "low" },
    { title = "^Build failed", preset = "critical" },
    { urgency = "low", app = "mail", ignore = true },
    { app = "Slack", ignore = true },
  }

  it("takes the first rule every matcher of which holds", function()
    local r, i = nr.match(rules, { app = "Slack", title = "hi", urgency = "normal" })
    assert.equal(1, i)
    assert.equal("low", r.preset)
  end)

  it("matches app exactly and title as a Lua pattern", function()
    assert.is_nil(nr.match(rules, { app = "slack", title = "x", urgency = "normal" }))
    assert.equal(2, select(2, nr.match(rules, { app = "ci", title = "Build failed: main", urgency = "normal" })))
    assert.is_nil(nr.match(rules, { app = "ci", title = "The Build failed", urgency = "normal" }))
  end)

  it("needs all of a rule's matchers", function()
    assert.is_nil(nr.match(rules, { app = "mail", title = "", urgency = "normal" }))
    assert.equal(3, select(2, nr.match(rules, { app = "mail", title = "", urgency = "low" })))
  end)

  it("treats a rule without matchers as a catch-all and a missing title as empty", function()
    assert.equal(1, select(2, nr.match({ { timeout = 3 } }, { app = "x", urgency = "normal" })))
    assert.is_nil(nr.match(nil, { app = "x" }))
  end)
end)
