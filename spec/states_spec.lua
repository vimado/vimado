local states = require("vimado.states")

local theme = {
  border_normal = "#normal", border_focus = "#focus",
  border_urgent = "#urgent", border_marked = "#marked", border_agent = "#agent",
}

describe("states.border", function()
  it("is normal for a plain unfocused client", function()
    assert.are.equal("#normal", states.border({}, false, theme))
  end)
  it("is urgent for an urgent client", function()
    assert.are.equal("#urgent", states.border({ urgent = true }, false, theme))
  end)
  it("is marked for a marked client", function()
    assert.are.equal("#marked", states.border({ marked = true }, false, theme))
  end)
  it("prefers urgent over marked", function()
    assert.are.equal("#urgent", states.border({ urgent = true, marked = true }, false, theme))
  end)
  it("flashes the agent border over urgent and marked, never over focus", function()
    assert.are.equal("#agent", states.border({ vimado_agent = true, urgent = true, marked = true }, false, theme))
    assert.are.equal("#focus", states.border({ vimado_agent = true }, true, theme))
  end)
  it("lets focus win over urgent and marked", function()
    assert.are.equal("#focus", states.border({ urgent = true, marked = true }, true, theme))
  end)
end)

describe("states.tag_urgent", function()
  local function tag(clients) return { clients = function() return clients end } end
  it("is false on an empty tag", function()
    assert.is_false(states.tag_urgent(tag({})))
  end)
  it("is false when no client is urgent", function()
    assert.is_false(states.tag_urgent(tag({ {}, { urgent = false } })))
  end)
  it("is true when any client is urgent", function()
    assert.is_true(states.tag_urgent(tag({ {}, { urgent = true } })))
  end)
end)

describe("states.border with a mode colour", function()
  it("takes the mode colour on the focused client only", function()
    assert.are.equal("#mode", states.border({}, true, theme, "#mode"))
    assert.are.equal("#urgent", states.border({ urgent = true }, false, theme, "#mode"))
  end)
end)
