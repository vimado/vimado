local actions = require("vimado.clientactions")
local defaults = require("vimado.defaults")

local function ids(rows)
  local out = {}
  for i, r in ipairs(rows) do out[i] = r.id end
  return out
end

describe("clientactions.check", function()
  it("takes false, the stock list, and any subset in any order", function()
    assert.is_nil(actions.check(false))
    assert.is_nil(actions.check(actions.IDS))
    assert.is_nil(actions.check({ "mark", "close" }))
  end)

  it("the default is the full list", function()
    assert.are.same(actions.IDS, defaults.client_actions)
  end)

  it("refuses a non-list, an empty list, a map", function()
    assert.matches("must be false or a list", actions.check(true))
    assert.matches("must be false or a list", actions.check("close"))
    assert.matches("must be false or a list", actions.check({}))
    assert.matches("must be false or a list", actions.check({ close = true }))
    assert.matches("must be false or a list", actions.check({ "close", x = 1 }))
  end)

  it("names an unknown or repeated id", function()
    assert.matches("client_actions%[2%]': unknown action \"kill\"", actions.check({ "close", "kill" }))
    assert.matches("client_actions%[1%]': unknown action \"1\"", actions.check({ 1 }))
    assert.matches("client_actions%[3%]': \"mark\" is listed twice", actions.check({ "mark", "close", "mark" }))
  end)
end)

describe("clientactions.rows", function()
  local c = { class = "Firefox", name = "Home", floating = true, sticky = false, ontop = false,
    maximized = true, marked = false }

  it("follows the knob's order", function()
    assert.are.same({ "mark", "close" }, ids(actions.rows(c, { "mark", "close" }, { modal = true })))
    assert.are.same(actions.IDS, ids(actions.rows(c, actions.IDS, { modal = true })))
  end)

  it("drops client mode without the modal layer", function()
    local got = ids(actions.rows(c, actions.IDS, {}))
    assert.are.same({ "floating", "sticky", "ontop", "maximized", "line", "freeze", "mark", "close" }, got)
  end)

  it("a toggle's hint is its state now", function()
    local by = {}
    for _, r in ipairs(actions.rows(c, actions.IDS, { modal = true })) do by[r.id] = r end
    assert.are.equal("on", by.floating.hint)
    assert.are.equal("off", by.sticky.hint)
    assert.are.equal("off", by.ontop.hint)
    assert.are.equal("on", by.maximized.hint)
    assert.are.equal("off", by.mark.hint)
    assert.is_nil(by.close.hint)
    assert.is_true(by.close.danger)
    assert.is_nil(by.floating.danger)
  end)

  it("every row has a glyph and a label", function()
    for _, r in ipairs(actions.rows(c, actions.IDS, { modal = true })) do
      assert.is_string(r.glyph)
      assert.is_string(r.label)
    end
  end)

  it("freeze reads thaw on a frozen client", function()
    assert.are.equal("freeze", actions.rows(c, { "freeze" })[1].label)
    assert.are.equal("thaw", actions.rows({ vimado_frozen = true }, { "freeze" })[1].label)
  end)

  it("the move row names the client's line", function()
    assert.are.equal("now 3", actions.rows(c, { "line" }, { line = 3 })[1].hint)
    assert.is_nil(actions.rows(c, { "line" })[1].hint)
  end)
end)

describe("clientactions.line_rows", function()
  it("lists the other lines, then a new one", function()
    local rows = actions.line_rows({ "web", "", "mail" }, 2)
    assert.are.same({
      { glyph = "1", label = "1 web", line = 1 },
      { glyph = "3", label = "3 mail", line = 3 },
      { glyph = "+", icon = "plus", label = "new line", line = 4 },
    }, rows)
  end)

  it("a lone line offers only a new one", function()
    assert.are.same({ { glyph = "+", icon = "plus", label = "new line", line = 2 } }, actions.line_rows({ "" }, 1))
  end)
end)

describe("clientactions.title", function()
  it("is the class, lower case, and the name cut; a classless client is a client", function()
    assert.are.equal("firefox · Home", actions.title({ class = "Firefox", name = "Home" }))
    assert.are.equal("firefox", actions.title({ class = "Firefox" }))
    assert.are.equal("client", actions.title({ class = "" }))
    assert.are.equal("client · vim", actions.title({ name = "vim" }))
    assert.are.equal("kitty · " .. ("x"):rep(23) .. "…", actions.title({ class = "kitty", name = ("x"):rep(40) }))
  end)

  it("stock order closes last: the first row is what Enter runs", function()
    assert.are.equal("close", actions.IDS[#actions.IDS])
  end)
end)

describe("clientactions.folded_rows", function()
  it("one row per folded client, pointing back by index", function()
    local rows = actions.folded_rows({ { class = "kitty", name = "vim" }, { class = "Firefox", name = "Home" } })
    assert.are.same({
      { glyph = "\u{25A2}", icon = "client", label = "kitty", hint = "vim", client = 1 },
      { glyph = "\u{25A2}", icon = "client", label = "firefox", hint = "Home", client = 2 },
    }, rows)
  end)
end)
