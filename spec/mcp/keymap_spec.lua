local keymap = require("vimado.mcp.keymap")

local IGNORE = { "Lock", "Mod2" }
-- awful.key makes one key object per ignored-modifier subset
local function objs(mods, key)
  return { { modifiers = mods, key = key }, { modifiers = { "Lock", table.unpack(mods) }, key = key } }
end

describe("mcp.keymap", function()
  it("normalises combos: ignored modifiers out, sorted", function()
    assert.are.equal("Control+Mod4+q", keymap.combo({ "Mod4", "Lock", "Control" }, "q", IGNORE))
    assert.are.equal("Return", keymap.combo(nil, "Return", IGNORE))
  end)

  it("scopes each record by where its key objects are installed", function()
    local hotkeys = {
      { mod = { "Mod4" }, key = "Return", description = "terminal", group = "launcher" },
      { mod = { "Mod4", "Shift" }, key = "c", description = "close", group = "client" },
      { mod = { "Mod4" }, key = "x" },
    }
    local out = keymap.list(hotkeys, objs({ "Mod4" }, "Return"), objs({ "Mod4", "Shift" }, "c"), IGNORE)
    assert.are.same({ "global", "client", "other" }, { out.keys[1].scope, out.keys[2].scope, out.keys[3].scope })
    assert.are.same({ "Mod4+Return", "terminal", "launcher" },
      { out.keys[1].combo, out.keys[1].description, out.keys[1].group })
    assert.are.same({}, out.conflicts)
  end)

  it("reports a combo bound twice in one scope", function()
    local hotkeys = {
      { mod = { "Mod4" }, key = "b", description = "toggle aux side bar" },
      { mod = { "Mod4" }, key = "b", description = "brightness" },
      { mod = { "Mod4" }, key = "f", description = "fullscreen" },
    }
    local global = objs({ "Mod4" }, "b")
    local out = keymap.list(hotkeys, global, objs({ "Mod4" }, "f"), IGNORE)
    assert.are.same({ { scope = "global", combo = "Mod4+b", descriptions = { "toggle aux side bar", "brightness" } } },
      out.conflicts)
  end)

  it("flags a combo installed in both scopes, not as a global conflict", function()
    local hotkeys = {
      { mod = { "Mod4" }, key = "f", description = "find" },
      { mod = { "Mod4" }, key = "f", description = "fullscreen" },
    }
    local out = keymap.list(hotkeys, objs({ "Mod4" }, "f"), objs({ "Mod4" }, "f"), IGNORE)
    assert.are.same({ "both", "both" }, { out.keys[1].scope, out.keys[2].scope })
    assert.are.same({ { scope = "global+client", combo = "Mod4+f", descriptions = { "find", "fullscreen" } } },
      out.conflicts)
    -- one record whose combo also sits in the other scope's keys
    out = keymap.list({ hotkeys[1] }, objs({ "Mod4" }, "f"), objs({ "Mod4" }, "f"), IGNORE)
    assert.are.equal("global+client", out.conflicts[1].scope)
  end)
end)
