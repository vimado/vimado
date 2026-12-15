-- spec/ai/actionrules_spec.lua
local rules = require("vimado.ai.actionrules")

describe("actionrules", function()
  local term = { id = 1, class = "XTerm", name = "shell" }
  local web = { id = 2, class = "Firefox", name = "mail" }
  local all = { term, web }
  local function id_of(c) return c.id end
  local function match(params) return rules.match(all, params, id_of) end
  local function require_clients(params, all_ok)
    return pcall(rules.require_clients, all, params, id_of, all_ok)
  end

  it("matches the class whatever its case, the name exactly", function()
    assert.same({ term }, match({ class = "xterm" }))
    assert.same({ web }, match({ name = "mail" }))
    assert.same({}, match({ name = "Mail" }))
  end)

  it("takes class or name, either hit", function()
    assert.same({ term, web }, match({ class = "xterm", name = "mail" }))
  end)

  it("lets the window id win over class and name", function()
    assert.same({ web }, match({ window = 2, class = "xterm" }))
  end)

  it("refuses to act on every client without a matcher", function()
    local ok, err = require_clients({})
    assert.is_false(ok)
    assert.equals("no client specified: give window, class or name", err)
  end)

  it("acts on every client when the caller allows it", function()
    local ok, found = require_clients({}, true)
    assert.is_true(ok)
    assert.same(all, found)
  end)

  it("raises what it looked for when nothing matches, even with all_ok", function()
    local ok, err = require_clients({ class = "gimp" }, true)
    assert.is_false(ok)
    assert.equals("no matching client (window=nil class=gimp name=nil)", err)
  end)

  it("reads a number from a string only where the old value is a number", function()
    assert.equals(3, rules.coerce("3", 1))
    assert.equals("3", rules.coerce("3", "#fff"))
    assert.equals("wide", rules.coerce("wide", 1))
    assert.equals("3", rules.coerce("3", nil))
  end)

  it("asks with the action's name and params", function()
    assert.equals("Execute action `spawn` (cmd=xterm)?", rules.confirm_text("spawn", { cmd = "xterm" }))
    assert.equals("Execute action `restart_awesome`?", rules.confirm_text("restart_awesome"))
  end)
end)
