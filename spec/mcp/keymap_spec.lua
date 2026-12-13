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

  it("reads the key of a somewm record, which has only keys (#389)", function()
    local hotkeys = { { mod = { "Mod4" }, keys = { { "Return" } }, description = "terminal" } }
    local out = keymap.list(hotkeys, objs({ "Mod4" }, "Return"), {}, IGNORE)
    assert.are.same({ "Mod4+Return", "Return", "global" }, { out.keys[1].combo, out.keys[1].key, out.keys[1].scope })
  end)

  it("adds the mode keys of a binding a keytable exports (ADR 0014)", function()
    local hotkeys = {
      { mod = { "Mod4" }, key = "j", description = "focus next", group = "client" },
      { mod = { "Mod4" }, key = "#12", description = "view tag 3", group = "tag" },
      { mod = { "Mod4" }, key = "g", description = "Toggle vimado AI chat", group = "vimado ai" },
    }
    local installed = {
      { mods = { "Mod4" }, key = "j", description = "focus next", mode = "normal", keys = { "space", "j" } },
      { mods = { "Mod4" }, key = "#12", description = "view tag 3", mode = "normal", keys = { "space", "3" } },
    }
    local out = keymap.list(hotkeys, {}, {}, IGNORE, installed)
    assert.are.same({ mode = "normal", keys = { "space", "j" } }, out.keys[1].modal)
    assert.are.same({ mode = "normal", keys = { "space", "3" } }, out.keys[2].modal)
    assert.is_nil(out.keys[3].modal)
  end)

  it("reports a combo bound twice in one scope", function()
    local hotkeys = {
      { mod = { "Mod4" }, key = "b", description = "toggle gutter" },
      { mod = { "Mod4" }, key = "b", description = "brightness" },
      { mod = { "Mod4" }, key = "f", description = "fullscreen" },
    }
    local global = objs({ "Mod4" }, "b")
    local out = keymap.list(hotkeys, global, objs({ "Mod4" }, "f"), IGNORE)
    assert.are.same({ { scope = "global", combo = "Mod4+b", descriptions = { "toggle gutter", "brightness" } } },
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

describe("mcp.keymap send_keys", function()
  local hotkeys = {
    { mod = { "Mod4" }, key = "Return", description = "terminal", group = "launcher" },
    { mod = { "Mod4", "Shift" }, key = "c", description = "next client", group = "client" },
    { mod = { "Mod4" }, key = "#11", description = "view tag 2", group = "tag" },
    { mod = { "Mod4", "Shift" }, key = "#11", description = "move to tag 2", group = "tag" },
    { mod = { "Mod4", "Control" }, key = "q", description = "quit awesome", group = "awesome" },
    { mod = {}, key = "XF86AudioMute", description = "mute", group = "media" },
    { mod = { "Mod4" }, key = "u", description = "something new", group = "tag" },
    { mod = { "Mod4" }, key = "b", description = "toggle gutter", group = "awesome" },
    { mod = { "Mod4" }, key = "b", description = "brightness", group = "media" },
  }
  local global = {}
  for _, combo in ipairs({ { { "Mod4" }, "Return" }, { { "Mod4" }, "#11" }, { { "Mod4", "Shift" }, "#11" },
      { { "Mod4", "Control" }, "q" }, { {}, "XF86AudioMute" }, { { "Mod4" }, "u" }, { { "Mod4" }, "b" } }) do
    for _, o in ipairs(objs(combo[1], combo[2])) do global[#global + 1] = o end
  end
  local client = objs({ "Mod4", "Shift" }, "c")
  local function refusal(s, test_focus)
    local combo = assert(keymap.parse(s, IGNORE))
    local recs, conflict = keymap.find(hotkeys, combo, global, client, IGNORE)
    return keymap.send_refusal(combo, recs, conflict, test_focus)
  end

  it("parses combos as list_keys prints them, in any modifier order", function()
    assert.are.equal("Mod4+Shift+c", keymap.parse("Shift+Mod4+c", IGNORE))
    assert.are.equal("Mod4+#11", keymap.parse("Mod4+#11", IGNORE))
    assert.matches("not a combo", select(2, keymap.parse("Mod4+", IGNORE)))
    assert.matches("not a combo", select(2, keymap.parse("", IGNORE)))
  end)

  it("finds every installed record, and conflicts", function()
    local recs, conflict = keymap.find(hotkeys, "Mod4+#11", global, client, IGNORE)
    assert.are.same({ "view tag 2" }, { recs[1].description })
    assert.is_false(conflict)
    recs, conflict = keymap.find(hotkeys, "Mod4+b", global, client, IGNORE)
    assert.are.equal(2, #recs)
    assert.is_true(conflict)
  end)

  it("runs view bindings whatever has focus", function()
    assert.is_nil(refusal("Mod4+#11", false))
  end)

  it("runs bindings that act on a window only on a test window", function()
    assert.matches("only on a spawn_test_client window", refusal("Mod4+Shift+c", false))
    assert.matches("only on a spawn_test_client window", refusal("Mod4+Shift+#11", false))  -- global
    assert.is_nil(refusal("Mod4+Shift+c", true))
    assert.is_nil(refusal("Mod4+Shift+#11", true))
  end)

  it("refuses launchers, media, quit, unlisted bindings, double bindings and unknown combos", function()
    assert.matches("starts programs", refusal("Mod4+Return", true))
    assert.matches("volume", refusal("XF86AudioMute", true))
    assert.matches("ends the session", refusal("Control+Mod4+q", true))
    assert.matches("has no send_keys decision", refusal("Mod4+u", true))
    assert.matches("bound twice", refusal("Mod4+b", true))
    assert.matches("no binding Mod4%+z", refusal("Mod4+z", true))
  end)

  -- vimado's own bindings: the globals the keytables export (ADR 0014, 0016) and vimado
  -- AI's, read from its source. A new one without a decision (SEND or
  -- SEND_REFUSED) fails here, so the allow-list can't fall behind
  it("has a decision for every vimado keybinding", function()
    local found = 0
    local function check(where, desc, group)
      found = found + 1
      local kind, why = keymap.send_kind(desc, group)
      assert.is_truthy(kind or why ~= "has no send_keys decision (vimado.mcp.keymap SEND)",
        ("%s: '%s' (%s) has no send_keys decision"):format(where, desc, group))
    end
    local bindings = require("vimado.bindings")
    local cmd = setmetatable({}, { __index = function() return function() end end })
    local normal = require("vimado.modes.normal")
    local media = require("vimado.mediamode").keytable(cmd)
    local es = bindings.entries(normal.keytable(cmd), normal.globals(), { { media, "media" } })
    for _, b in ipairs(bindings.derive(es, { modal = true })) do
      check("vimado/modes/normal", b.description, b.group)
    end
    -- vimado.modes.entry_key: modal.key
    check("vimado/modes.lua", "enter normal mode", "modal")
    local function scan(path, pattern)
      for line in io.lines(path) do
        local desc, rest, group = line:match(pattern)
        if desc then
          -- "view tag " .. i .. " alongside" -> "view tag 1 alongside"
          local full = desc .. (rest or ""):gsub('%s*%.%.%s*i%s*', "1"):gsub('%.%.%s*"([^"]*)"', "%1")
          check(path, (full:gsub('"', "")), group)
        end
      end
    end
    -- vimado AI's chat key: a part of normal mode with config.ai set (#213)
    local config = require("vimado.config")
    local saved = config.ai
    config.ai = { keybinding = { "Mod4", "g" } }
    local ok, ai_es = pcall(bindings.entries, normal.keytable(cmd), normal.globals(), {})
    config.ai = saved
    assert(ok, ai_es)
    for _, b in ipairs(bindings.derive(ai_es, { modal = true })) do
      check("vimado/modes/normal/ai.lua", b.description, b.group)
    end
    assert.is_true(found > 70, "found only " .. found .. " bindings: the scan pattern broke")
  end)
end)
