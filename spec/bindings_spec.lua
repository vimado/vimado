-- vimado/bindings.lua: global keys derived from keytable entries (ADR 0014)
local bindings = require("vimado.bindings")

local function f() end
local IGNORE = { "Lock", "Mod2" }

describe("bindings", function()
  describe("collect", function()
    it("finds entries with a global through sub-states, with the keys that reach them", function()
      local kt = {
        label = "normal",
        j = { f, label = "line down" },
        [":"] = { f, label = "palette", global = "mod+p", description = "command palette", group = "launcher", exit = true },
        space = { label = "desktop",
          r = { f, label = "launcher", global = "mod+r", group = "launcher" },
          f = { f, label = "fullscreen", global = "mod+f", group = "client", client = true } },
        patterns = { { "%d", { f, global = "mod+x" } } },
      }
      kt.space.back = kt -- a sub-state may point back up
      local out = bindings.collect(kt, "normal")
      for _, e in ipairs(out) do e.fn = nil end
      assert.are.same({
        { id = "command palette", global = "mod+p", group = "launcher", client = false, exit = true,
          mode = "normal", keys = { ":" } },
        { id = "fullscreen", global = "mod+f", group = "client", client = true, exit = false,
          mode = "normal", keys = { "space", "f" } },
        { id = "launcher", global = "mod+r", group = "launcher", client = false, exit = false,
          mode = "normal", keys = { "space", "r" } },
      }, out)
    end)
  end)

  describe("resolve", function()
    it("stands mod for modkey and validates the combo", function()
      assert.are.same({ { "Mod1", "Shift" }, "j" }, { bindings.resolve("mod+Shift+j", "Mod1") })
      assert.are.same({ {}, "XF86AudioMute" }, { bindings.resolve("XF86AudioMute", "Mod4") })
      assert.are.same({ { "Mod4" }, "#10" }, { bindings.resolve("mod+#10", "Mod4") })
      assert.is_nil((bindings.resolve("j", "Mod4")))
      assert.is_nil((bindings.resolve("Hyper+j", "Mod4")))
    end)
  end)

  describe("derive", function()
    local function entry(id, global, extra)
      local e = { id = id, global = global, fn = f, client = false, exit = false, mode = "normal", keys = { id } }
      for k, v in pairs(extra or {}) do e[k] = v end
      return e
    end

    it("resolves combos, folding the tag keycodes to digits", function()
      local out = bindings.derive({ entry("view tag 1", "mod+#10"), entry("swap next", "mod+Shift+j") },
        { modkey = "Mod4", ignore = IGNORE })
      assert.are.same({ "Mod4+1", "Mod4+Shift+j" }, { out[1].combo, out[2].combo })
      assert.are.same({ { "Mod4" }, "#10", "view tag 1" }, { out[1].mods, out[1].key, out[1].description })
    end)

    it("drops the modal group unless modal is on", function()
      local es = { entry("enter media mode", "mod+Shift+m", { group = "modal" }), entry("launcher", "mod+r") }
      assert.are.equal(1, #bindings.derive(es, {}))
      assert.are.equal(2, #bindings.derive(es, { modal = true }))
    end)

    it("applies the keys knob: a combo rebinds, false drops", function()
      local out, warn = bindings.derive({ entry("focus next", "mod+j"), entry("toggle mark", "mod+m") },
        { keys = { ["focus next"] = "mod+n", ["toggle mark"] = false } })
      assert.are.same({}, warn)
      assert.are.same({ "Mod4+n" }, { out[1].combo, out[2] and out[2].combo })
    end)

    it("warns on a duplicate combo, an unknown id and a bad combo, skipping them", function()
      local out, warn = bindings.derive({ entry("a", "mod+j"), entry("b", "mod+j"), entry("c", "mod+k") },
        { keys = { c = "k", nope = "mod+z" } })
      assert.are.same({ "a" }, { out[1].id, out[2] and out[2].id })
      assert.are.same({
        -- overrides go first (c), then the defaults in order (b after a)
        "keys: c: 'k' needs Control or a Mod modifier unless it is an F-key, XF86 key, Print, Pause, Scroll_Lock, Menu or Insert",
        "keys: b: mod+j is bound already (a); not bound",
        "keys: no action 'nope' (an awful.key description, see Zs)",
      }, warn)
    end)

    it("treats a global and a client key on one combo as a clash", function()
      local out, warn = bindings.derive({ entry("x", "mod+f"), entry("fullscreen", "mod+f", { client = true }) }, {})
      assert.are.equal(1, #out)
      assert.are.equal(1, #warn)
    end)
  end)

  describe("grabbed", function()
    it("folds a keygrabber press to the binding's combo", function()
      local b = bindings.index(bindings.derive({
        { id = "swap next", global = "mod+Shift+j", fn = f },
        { id = "move to tag 1", global = "mod+Shift+#10", fn = f },
        { id = "view tag 2", global = "mod+#11", fn = f },
        { id = "prev layout", global = "mod+Shift+space", fn = f },
      }, { ignore = IGNORE }))
      assert.are.equal("swap next", b[bindings.grabbed({ "Mod4", "Shift", "Mod2" }, "J", IGNORE)].id)
      assert.are.equal("view tag 2", b[bindings.grabbed({ "Mod4" }, "2", IGNORE)].id)
      assert.are.equal("prev layout", b[bindings.grabbed({ "Mod4", "Shift" }, " ", IGNORE)].id)
      assert.is_nil(b[bindings.grabbed({}, "j", IGNORE)])
    end)
  end)

  describe("passthrough (#214)", function()
    -- the digit row's keysyms per layout, as vimado/digitrow.lua reads them from
    -- the keymap (Gdk translate_keyboard_state: unshifted, shifted; char, name)
    local LAYOUTS = {
      us = { { "1", "!", "exclam" }, { "2", "@", "at" }, { "3", "#", "numbersign" }, { "4", "$", "dollar" },
             { "5", "%", "percent" }, { "6", "^", "asciicircum" }, { "7", "&", "ampersand" },
             { "8", "*", "asterisk" }, { "9", "(", "parenleft" }, { "0", ")", "parenright" } },
      de = { { "1", "!", "exclam" }, { "2", '"', "quotedbl" }, { "3", "§", "section" }, { "4", "$", "dollar" },
             { "5", "%", "percent" }, { "6", "&", "ampersand" }, { "7", "/", "slash" },
             { "8", "(", "parenleft" }, { "9", ")", "parenright" }, { "0", "=", "equal" } },
      fr = { { "&", "ampersand", "1" }, { "é", "eacute", "2" }, { '"', "quotedbl", "3" },
             { "'", "apostrophe", "4" }, { "(", "parenleft", "5" }, { "-", "minus", "6" },
             { "è", "egrave", "7" }, { "_", "underscore", "8" }, { "ç", "ccedilla", "9" },
             { "à", "agrave", "0" } },
    }
    local function fold(layout)
      local syms = {}
      for i, row in ipairs(LAYOUTS[layout]) do syms[9 + i] = row end
      return bindings.digit_fold(syms)
    end
    local entries = { { id = "minus", global = "mod+minus", fn = f },
                      { id = "slash", global = "mod+Shift+slash", fn = f } }
    for n = 1, 10 do
      local code, d = 9 + n, n % 10
      entries[#entries + 1] = { id = "view " .. d, global = "mod+#" .. code, fn = f }
      entries[#entries + 1] = { id = "move " .. d, global = "mod+Shift+#" .. code, fn = f }
    end
    local b = bindings.index(bindings.derive(entries, { ignore = IGNORE }))
    local function run(mods, key, layout)
      local hit = bindings.passthrough(b, mods, key, IGNORE, layout and fold(layout))
      return hit and hit.id
    end
    -- what the keygrabber reports for mod[+shift] on each digit key, per layout
    local PRESSED = {
      us = { plain = { "1", "2", "3", "4", "5", "6", "7", "8", "9", "0" },
             shift = { "!", "@", "#", "$", "%", "^", "&", "*", "(", ")" } },
      de = { plain = { "1", "2", "3", "4", "5", "6", "7", "8", "9", "0" },
             shift = { "!", '"', "§", "$", "%", "&", "/", "(", ")", "=" } },
      fr = { plain = { "&", "é", '"', "'", "(", "-", "è", "_", "ç", "à" },
             shift = { "1", "2", "3", "4", "5", "6", "7", "8", "9", "0" } },
    }
    for _, layout in ipairs({ "us", "de", "fr" }) do
      it("mod+[shift+]digit is the tag key on " .. layout, function()
        for n = 1, 10 do
          local d = n % 10
          assert.are.equal("view " .. d, run({ "Mod4" }, PRESSED[layout].plain[n], layout))
          assert.are.equal("move " .. d, run({ "Mod4", "Shift", "Mod2" }, PRESSED[layout].shift[n], layout))
        end
      end)
    end
    it("keeps the keysym's binding off the digit row's tag keys", function()
      -- de mod+shift+7 is "/": the tag move, as outside a mode, not mod+shift+slash
      assert.are.equal("move 7", run({ "Mod4", "Shift" }, "/", "de"))
      -- fr's "&" is on the 1 key: no mod+Control+1 binding -> falls back to the keysym
      local only = bindings.index(bindings.derive({ { id = "amp", global = "mod+Control+ampersand", fn = f } },
        { ignore = IGNORE }))
      assert.are.equal("amp", bindings.passthrough(only, { "Mod4", "Control" }, "&", IGNORE, fold("fr")).id)
    end)
    it("folds nothing without a keymap, the US table on us", function()
      assert.is_nil(run({ "Mod4", "Shift" }, "!", nil))
      assert.are.equal("view 2", run({ "Mod4" }, "2", nil))
      assert.are.same(fold("us")["!"], bindings.US_FOLD["!"])
      assert.is_nil(bindings.US_FOLD["§"])
    end)
    it("keeps the lower key's digit for a sym on two keys", function()
      assert.are.same({ x = "1", y = "2" }, bindings.digit_fold({ [10] = { "x" }, [11] = { "x", "y" } }))
    end)
  end)
end)

-- #344: awesome matches a root key against its keycode's unshifted keysym
describe("level_combo", function()
  -- where each layout's first group puts semicolon, as vimado/digitrow.lua reads it
  local US = { { level = 0, base = "semicolon" } }
  local DE = { { level = 1, base = "comma" } }
  local FR = { { level = 0, base = "semicolon" } }
  it("keeps a keysym typed unshifted (us, fr)", function()
    for _, at in ipairs({ US, FR }) do
      local mods, key = bindings.level_combo({ "Mod4" }, "semicolon", at)
      assert.are.same({ "Mod4" }, mods)
      assert.are.equal("semicolon", key)
    end
  end)
  it("binds a shifted keysym as Shift + its key (de)", function()
    local mods, key = bindings.level_combo({ "Mod4" }, "semicolon", DE)
    assert.are.same({ "Mod4", "Shift" }, mods)
    assert.are.equal("comma", key)
    mods, key = bindings.level_combo({ "Mod4", "Shift" }, "semicolon", DE)
    assert.are.same({ "Mod4", "Shift" }, mods)
    assert.are.equal("comma", key)
  end)
  it("prefers an unshifted key, then the first shifted one", function()
    local _, key = bindings.level_combo({ "Mod4" }, "x", { { level = 1, base = "a" }, { level = 0, base = "x" } })
    assert.are.equal("x", key)
    _, key = bindings.level_combo({ "Mod4" }, "x", { { level = 1, base = "a" }, { level = 1, base = "b" } })
    assert.are.equal("a", key)
  end)
  it("keeps the combo without a keymap or the keysym", function()
    for _, at in ipairs({ false, {} }) do
      local mods, key = bindings.level_combo({ "Mod4" }, "semicolon", at or nil)
      assert.are.same({ "Mod4" }, mods)
      assert.are.equal("semicolon", key)
    end
  end)
end)

-- ADR 0016: mod+<key> does what <key> does in normal mode
describe("global_of", function()
  it("derives mod + the key, Shift for uppercase and shifted symbols", function()
    assert.are.equal("mod+j", bindings.global_of("j"))
    assert.are.equal("mod+Shift+g", bindings.global_of("G"))
    -- awesome 4.3 matches column 0 of the keycode: Shift + the US base key
    assert.are.equal("mod+Shift+semicolon", bindings.global_of(":"))
    assert.are.equal("mod+Shift+bracketleft", bindings.global_of("{"))
    assert.are.equal("mod+Shift+period", bindings.global_of(">"))
    assert.are.equal("mod+Shift+apostrophe", bindings.global_of('"'))
    assert.are.equal("mod+slash", bindings.global_of("/"))
    assert.are.equal("mod+Control+o", bindings.global_of("Control+o"))
    assert.are.equal("mod+Shift+space", bindings.global_of("Shift+space"))
    assert.are.equal("mod+Return", bindings.global_of("Return"))
    -- the shifted digit row is the tag-move keycode global
    assert.is_nil(bindings.global_of("$"))
    assert.is_nil(bindings.global_of("#"))
  end)

  it("folds a grabbed punctuation key to the keysym the global binds", function()
    local b = bindings.index(bindings.derive({
      { id = "palette", global = "mod+Shift+semicolon", fn = f },
      { id = "line", global = "mod+Shift+bracketleft", fn = f },
    }, { ignore = IGNORE }))
    assert.are.equal("palette", b[bindings.grabbed({ "Mod4", "Shift" }, ":", IGNORE)].id)
    assert.are.equal("palette", b[bindings.grabbed({ "Mod4", "Shift" }, "colon", IGNORE)].id)
    assert.are.equal("line", b[bindings.grabbed({ "Mod4", "Shift" }, "{", IGNORE)].id)
  end)
end)

-- review #241: modal = false runs globals through direct; mod+u must undo
describe("direct keeps the undo stack across calls", function()
  it("undoes the last change of an earlier call", function()
    local undone = {}
    local kt = {
      x = function() return function() undone[#undone + 1] = "x" end end,
      u = require("vimado.modal").undo,
    }
    local _, stack = bindings.direct(kt, { "x" })
    _, stack = bindings.direct(kt, { "x" }, nil, stack)
    _, stack = bindings.direct(kt, { "u" }, nil, stack)
    assert.are.same({ "x" }, undone)
    assert.are.equal(1, #stack)
    bindings.direct(kt, { "u" }, nil, stack)
    assert.are.same({ "x", "x" }, undone)
  end)
end)

-- review #241: an action inside a sub-state has no global; keys can give it one
describe("user_paths", function()
  local kt = {
    Z = { label = "quit", s = { f, label = "show keybinds" } },
    r = { f, label = "launcher", exit = true },
    t = { label = "tag", l = { f = { f, label = "floating" } } },
  }
  it("splits key paths from id overrides; a leaf takes its label, a prefix needs the modes", function()
    local paths, ids, ws = bindings.user_paths(kt, {
      ["mod+F1"] = { "Z", "s" }, ["mod+F2"] = { "t", "l" }, ["mod+F3"] = { "r" },
      ["mod+F4"] = { "Z", "x" }, undo = false, ["next layout"] = "mod+F5" })
    assert.are.same({ undo = false, ["next layout"] = "mod+F5" }, ids)
    assert.are.same({ "show keybinds", "mod+F1", "user" }, { paths[1].id, paths[1].global, paths[1].group })
    assert.are.same({ "t l keys", "modal" }, { paths[2].id, paths[2].group })
    assert.are.same({ "launcher", "user" }, { paths[3].id, paths[3].group })
    assert.are.equal(3, #paths)
    assert.matches("mod%+F4: no action at 'Z x'", ws[1])
  end)
  it("binds a path global that runs the action directly (modal = false)", function()
    local ran
    local kt2 = { Z = { label = "quit", s = { function() ran = true end, label = "show keybinds" } } }
    local paths = bindings.user_paths(kt2, { ["mod+F1"] = { "Z", "s" } })
    local b = bindings.derive(bindings.entries({}, paths), { modal = false, ignore = IGNORE })
    assert.are.same({ "Mod4+F1", "show keybinds" }, { b[1].combo, b[1].description })
    bindings.direct(kt2, b[1].keys)
    assert.is_true(ran)
  end)
end)

-- #269: an id override names the keytable global, never a user path that
-- runs the same action (so the label, the id, is the same)
describe("user paths and id overrides", function()
  it("warns on an id override no keytable global has, even when a path runs it (review #273)", function()
    local kt = {}
    local paths, ids = bindings.user_paths({ z = { label = "client mode", enters = "client", f } },
      { ["mod+f"] = { "z", "y" }, fullscreen = "mod+F11" }, { client = { y = { f, label = "fullscreen" } } })
    local b, ws = bindings.derive(bindings.entries(kt, paths), { modal = true, ignore = IGNORE, keys = ids })
    assert.are.same({ "Mod4+f" }, { b[1].combo })
    assert.are.equal(1, #b)
    assert.matches("fullscreen", ws[1])
  end)

  it("drops the derived global by id and keeps the path on its own combo", function()
    local kt = { h = { f, label = "previous client" } }
    local paths, ids = bindings.user_paths(kt, { ["previous client"] = false, ["mod+k"] = { "h" } })
    local b, ws = bindings.derive(bindings.entries(kt, paths), { modal = true, ignore = IGNORE, keys = ids })
    assert.are.same({}, ws)
    assert.are.same({ "Mod4+k" }, { b[1].combo })
    assert.are.equal(1, #b)
  end)
end)

-- #269: a path follows into the mode its action enters (enters=), so a
-- client mode key gets a combo too, with or without the modal layer
describe("user_paths into another mode", function()
  local entered, ran
  local function kt()
    return {
      z = { function() entered = "client" end, label = "client mode", enters = "client" },
      v = { function() entered = "visual" end, label = "visual", enters = "visual" },
      j = { function() entered = "j" end, label = "line down" },
    }
  end
  local client_kt = {
    y = { function(ctx) ran[#ran + 1] = { "fullscreen", ctx.client } end, label = "fullscreen" },
    g = { label = "grid", ["1"] = { function() ran[#ran + 1] = { "grid 1" } end, label = "top left" } },
  }
  before_each(function() entered, ran = nil, {} end)

  it("binds the target mode's action, run there without entering the mode", function()
    local paths, _, ws = bindings.user_paths(kt(), { ["mod+f"] = { "z", "y" }, ["mod+F1"] = { "z", "g", "1" } },
                                             { client = client_kt })
    assert.are.same({}, ws)
    local b = bindings.derive(bindings.entries({}, paths), { modal = false, ignore = IGNORE })
    local by = {}
    for _, x in ipairs(b) do by[x.combo] = x end
    assert.are.same({ "fullscreen", "client", { "y" }, "user" },
                    { by["Mod4+f"].description, by["Mod4+f"].mode, by["Mod4+f"].keys, by["Mod4+f"].group })
    assert.are.same({ "top left", { "g", "1" } }, { by["Mod4+F1"].description, by["Mod4+F1"].keys })
    by["Mod4+f"].fn({ client = "c" })
    by["Mod4+F1"].fn({})
    assert.are.same({ { "fullscreen", "c" }, { "grid 1" } }, ran)
    assert.is_nil(entered)
  end)

  it("still binds the bare mode entry, which enters the mode", function()
    local paths, _, ws = bindings.user_paths(kt(), { ["mod+F2"] = { "z" } }, { client = client_kt })
    assert.are.same({}, ws)
    assert.are.same({ "client mode", "normal", { "z" } }, { paths[1].id, paths[1].mode or "normal", paths[1].keys })
  end)

  it("forwards a count to the mode and refuses an action before the mode key (review #273)", function()
    local counted = {
      l = { function(ctx) ran[#ran + 1] = { "right", ctx.count } end, label = "move right" },
    }
    local paths, _, ws = bindings.user_paths(kt(), { ["mod+F6"] = { "1", "2", "z", "l" }, ["mod+F7"] = { "j", "z", "l" } },
                                             { client = counted })
    assert.are.same({ "1", "2", "l" }, paths[1].keys)
    paths[1].fn({})
    assert.are.same({ { "right", 12 } }, ran)
    assert.are.equal(1, #paths)
    assert.matches("mod%+F7: keys after the action at 'j' in normal mode", ws[1])
    assert.is_nil(entered)
  end)

  it("warns on a key that does nothing or keys after the action, in either mode (review #273)", function()
    local paths, _, ws = bindings.user_paths(kt(), {
      ["mod+F1"] = { "z", "bogus", "y" }, ["mod+F2"] = { "z", "y", "y" }, ["mod+F3"] = { "q", "z", "y" },
    }, { client = client_kt })
    assert.are.same({}, paths)
    assert.are.same({
      "keys: mod+F1: no action at 'bogus' in client mode; not bound",
      "keys: mod+F2: keys after the action at 'y' in client mode; not bound",
      "keys: mod+F3: no action at 'q' in normal mode; not bound",
    }, ws)
  end)

  it("warns, never drops keys silently, on a mode it can't follow or no action there", function()
    local paths, _, ws = bindings.user_paths(kt(),
      { ["mod+F3"] = { "v", "d" }, ["mod+F4"] = { "z", "q" }, ["mod+F5"] = { "z", "g" } }, { client = client_kt })
    assert.are.same({}, paths)
    assert.are.equal(3, #ws)
    assert.matches("mod+F3: 'v' enters visual mode, which a key path can't follow; not bound", ws[1], 1, true)
    assert.matches("mod%+F4: no action at 'q' in client mode", ws[2])
    assert.matches("mod%+F5: no action at 'g' in client mode", ws[3])
  end)
end)

describe("derive reserved (review #241: vimado AI's chat key)", function()
  local es = {
    { id = "go keys", global = "mod+g", group = "modal" },
    { id = "launch after the cursor", global = "mod+a", fn = f },
  }
  it("drops only the global on the reserved combo, quietly", function()
    local ws
    local b = bindings.derive(es, { modal = true, ignore = IGNORE, reserved = { ["Mod4+a"] = "vimado AI" } })
    assert.are.same({ "go keys" }, { b[1].description })
    assert.are.equal(1, #b)
    b, ws = bindings.derive(es, { modal = true, ignore = IGNORE, reserved = { ["Mod4+g"] = "vimado AI" } })
    assert.are.same({ "launch after the cursor" }, { b[1].description })
    assert.are.same({}, ws)
  end)
  it("warns when keys moved a global onto it", function()
    local _, ws = bindings.derive(es, { modal = true, ignore = IGNORE, keys = { ["launch after the cursor"] = "mod+g" },
                                        reserved = { ["Mod4+g"] = "vimado AI" } })
    assert.matches("launch after the cursor: mod%+g is vimado AI's; not bound", ws[1])
  end)
end)

describe("derived and direct", function()
  it("derives a root leaf, a prefix (no fn, group modal) and skips global = false", function()
    local kt = {
      j = { f, label = "line down" },
      i = { f, label = "insert mode", global = false },
      ["Control+w"] = { label = "window", global = "mod+w", h = { f, label = "focus left" } },
      t = { label = "tag", s = { f, label = "s" } },
    }
    local out = bindings.derived(kt)
    for _, e in ipairs(out) do e.fn = nil end
    assert.are.same({
      { id = "window keys", global = "mod+w", group = "modal", client = false, exit = false,
        mode = "normal", keys = { "Control+w" }, prefix = true },
      { id = "line down", global = "mod+j", group = "normal", client = false, exit = false,
        mode = "normal", keys = { "j" }, prefix = false },
      { id = "tag keys", global = "mod+t", group = "modal", client = false, exit = false,
        mode = "normal", keys = { "t" }, prefix = true },
    }, out)
  end)

  it("runs a key path without a mode, count and sub-states included", function()
    local got = {}
    local kt = {
      G = { function(ctx) got[#got + 1] = { "G", ctx.count, ctx.client } end },
      [">"] = { ["3"] = { function() got[#got + 1] = { ">3" } end } },
    }
    bindings.direct(kt, { "3", "G" }, { client = "c" })
    bindings.direct(kt, { ">", "3" })
    assert.are.same({ { "G", 3, "c" }, { ">3" } }, got)
  end)
end)

-- the data-level proof of ADR 0016's keymap
describe("the default keytables' globals (ADR 0016)", function()
  local normal = require("vimado.modes.normal")
  local media = require("vimado.mediamode")
  local golden = dofile("spec/helpers/keymap_golden.lua")

  local function recorder()
    local calls = {}
    return setmetatable({}, { __index = function(_, name)
      return function(...) calls[#calls + 1] = { name, ... } end
    end }), calls
  end

  local function exported(opts)
    local cmd, calls = recorder()
    local kt = normal.keytable(cmd)
    local fx = media.keytable(setmetatable({}, { __index = function(_, n)
      return function(...) calls[#calls + 1] = { "fx." .. n, ... } end
    end }))
    local list, warn = bindings.derive(bindings.entries(kt, normal.globals(), { { fx, "media" } }),
      { modkey = "Mod4", ignore = IGNORE, modal = opts.modal, keys = opts.keys })
    return list, warn, calls, kt
  end

  local function rows(list)
    local out = {}
    for _, b in ipairs(list) do
      local mods = { table.unpack(b.mods) }
      table.sort(mods)
      out[#out + 1] = table.concat({ b.key, table.concat(mods, "+"), b.description, b.group,
                                     b.client and "client" or "global" }, " | ")
    end
    table.sort(out)
    return out
  end

  local function want(modal_on)
    local out = {}
    for _, r in ipairs(golden) do
      if modal_on or r[4] ~= "modal" then
        local mods = { table.unpack(r[2]) }
        table.sort(mods)
        out[#out + 1] = table.concat({ r[1], table.concat(mods, "+"), r[3], r[4], r[5] }, " | ")
      end
    end
    table.sort(out)
    return out
  end

  it("is the golden list with modal on, without a clash", function()
    local list, warn = exported({ modal = true })
    assert.are.same({}, warn)
    assert.are.same(want(true), rows(list))
  end)

  it("drops the prefixes and mode entries with modal off", function()
    local list, warn = exported({ modal = false })
    assert.are.same({}, warn)
    assert.are.same(want(false), rows(list))
  end)

  -- ADR 0016's exceptions: every other global is mod + its normal key
  local EXCEPTIONS = {
    ["window keys"] = "mod+w",
    ["screenshot region"] = "Print", ["screenshot window"] = "Shift+Print", ["screenshot screen"] = "mod+Print",
  }
  for i = 1, 9 do
    local code = "#" .. (i + 9)
    EXCEPTIONS["view tag " .. i] = "mod+" .. code
    EXCEPTIONS["view tag " .. i .. " alongside"] = "mod+Control+" .. code
    EXCEPTIONS["move to tag " .. i] = "mod+Shift+" .. code
  end

  it("binds every global as mod + its normal key, except the listed exceptions", function()
    local list = exported({ modal = true })
    for _, b in ipairs(list) do
      local ex = EXCEPTIONS[b.description]
      if ex then
        assert.are.equal(ex, b.global, b.description)
      elseif b.description:match("^XF86") or b.global:match("^XF86") then
        assert.are.equal("media", b.mode, b.description)
      else
        assert.are.same({ b.mode, 1 }, { "normal", #b.keys }, b.description)
        assert.are.equal(bindings.global_of(b.keys[1]), b.global, b.description)
      end
    end
  end)

  -- #265: s is the launch substate; q is the macro recorder (#281)
  it("binds mod+s to the launch substate and mod+q to macro recording", function()
    local list = exported({ modal = true })
    local on = {}
    for _, b in ipairs(list) do
      if b.combo == "Mod4+s" or b.combo == "Mod4+q" then on[#on + 1] = { b.combo, b.description } end
    end
    table.sort(on, function(x, y) return x[1] < y[1] end)
    assert.are.same({ { "Mod4+q", "record macro keys" }, { "Mod4+s", "launch keys" } }, on)
  end)

  it("lets an override win a clash with a default", function()
    local list, warn = exported({ modal = true, keys = { ["next layout"] = "mod+j" } })
    local by = {}
    for _, b in ipairs(list) do by[b.combo] = b.description end
    assert.are.equal("next layout", by["Mod4+j"])
    assert.are.same({ "keys: line down: mod+j is bound already (next layout); not bound" }, warn)
  end)

  it("runs the command a global replaced: a leaf directly, a key path through normal", function()
    local list, _, calls, kt = exported({ modal = false })
    local by = {}
    for _, b in ipairs(list) do by[b.description] = b end
    by["prev layout"].fn({})
    bindings.direct(kt, by["view tag 3"].keys)
    bindings.direct(kt, by["move to tag 4"].keys)
    bindings.direct(kt, by["view tag 2 alongside"].keys)
    by["screenshot screen"].fn({})
    assert.are.same({ { "layout_cycle", -1 }, { "motion", "G", 3 }, { "move_to_tag", 4 },
                      { "toggle_tag", 2 }, { "fx.screenshot", "full" } }, calls)
  end)

  -- #269: a key path follows into client and media mode; visual and pointer
  -- are named so a path into them is warned, not cut short
  it("names the mode each mode entry enters, and follows paths into client and media mode", function()
    local nop = setmetatable({}, { __index = function() return function() end end })
    local kt = normal.keytable(nop)
    assert.are.same({ "client", "media", "visual", "visual", "pointer" },
                    { kt.z.enters, kt.M.enters, kt.v.enters, kt.V.enters, kt["Control+w"].p.enters })
    local modes = { client = require("vimado.clientmode").keytable(nop), media = media.keytable(nop) }
    local paths, _, ws = bindings.user_paths(kt, { ["mod+F11"] = { "z", "y" }, ["mod+F12"] = { "M", "space" },
                                                   ["mod+F10"] = { "Control+w", "p", "u" } }, modes)
    assert.are.equal(1, #ws)
    assert.matches("enters pointer mode", ws[1])
    assert.are.same({ "client", "media" }, { paths[1].mode, paths[2].mode })
  end)

  -- #269: root scroll runs normal mode's j / k, the same action as mod+j / mod+k
  it("scrolls the desktop through lines: down is j, up is k", function()
    local cmd, calls = recorder()
    local kt = normal.keytable(cmd)
    assert.are.same({ [4] = { "k" }, [5] = { "j" } }, bindings.ROOT_SCROLL)
    bindings.direct(kt, bindings.ROOT_SCROLL[5])
    bindings.direct(kt, bindings.ROOT_SCROLL[4])
    assert.are.same({ { "motion", "j" }, { "motion", "k" } }, calls)
  end)

  -- #269: the vanilla preset binds every combo to its path, with or without
  -- the modal layer, and displaces only ids that exist
  for _, modal_on in ipairs({ true, false }) do
    it("binds the vanilla preset cleanly (modal = " .. tostring(modal_on) .. ")", function()
      local preset = require("vimado.keys.vanilla")
      local nop = setmetatable({}, { __index = function() return function() end end })
      local kt = normal.keytable(nop)
      local fx = media.keytable(nop)
      local follow = { client = require("vimado.clientmode").keytable(nop), media = fx }
      local paths, ids, pw = bindings.user_paths(kt, preset, follow)
      local all = normal.globals()
      for _, p in ipairs(paths) do all[#all + 1] = p end
      local list, warn = bindings.derive(bindings.entries(kt, all, { { fx, "media" } }),
        { modkey = "Mod4", ignore = IGNORE, modal = modal_on, keys = ids })
      assert.are.same({}, pw)
      assert.are.same({}, warn)
      local by = {}
      for _, b in ipairs(list) do by[b.combo] = b end
      for combo, path in pairs(preset) do
        if type(path) == "table" then
          local mods, key = bindings.resolve(combo, "Mod4")
          local b = by[require("vimado.mcp.keymap").combo(mods, key, IGNORE)]
          assert.is_truthy(b, combo)
          assert.are.equal("user", b.group, combo)
          local tail = { table.unpack(path, #path - #b.keys + 1) }
          assert.are.same(tail, b.keys, combo)
        end
      end
      assert.are.equal("line down", by["Mod4+Right"].description)
    end)
  end

  -- one action, one home: an action's id is reachable from one keytable only
  it("reaches no action from two keytables", function()
    local modehint = require("vimado.modehint")
    local nop = setmetatable({}, { __index = function() return function() end end })
    local tables = {
      normal = normal.keytable(nop),
      client = require("vimado.clientmode").keytable(nop),
      media = media.keytable(nop),
      visual = require("vimado.visualmode").keytable(nop, {}),
    }
    -- visual mode's motions, objects and operators are its own variants of
    -- normal's (extend the selection, act on it: ADR 0012)
    local own = {}
    for _, l in pairs(normal.LABELS) do own[l] = true end
    for _, o in pairs(normal.OBJECTS) do for _, l in pairs(o) do own[l] = true end end
    for _, l in ipairs({ "cut", "copy", "change", "class initial", "register a-z (A-Z appends), 0-9" }) do
      own[l] = true
    end
    local where = {}
    for mode, kt in pairs(tables) do
      local seen = {}
      for _, leaf in ipairs(modehint.leaves(kt)) do
        if not seen[leaf.label] and not (mode == "visual" and own[leaf.label]) then
          seen[leaf.label] = true
          where[leaf.label] = where[leaf.label] or {}
          table.insert(where[leaf.label], mode)
        end
      end
    end
    local twice = {}
    for label, modes in pairs(where) do
      if #modes > 1 then table.sort(modes); twice[#twice + 1] = label .. ": " .. table.concat(modes, ", ") end
    end
    table.sort(twice)
    assert.are.same({}, twice)
  end)

  it("binds no mode's reserved keys: ? (mode palette) and Escape", function()
    local nop = setmetatable({}, { __index = function() return function() end end })
    for name, kt in pairs({ normal = normal.keytable(nop), client = require("vimado.clientmode").keytable(nop),
                            media = media.keytable(nop), visual = require("vimado.visualmode").keytable(nop, {}) }) do
      local function walk(t, seen)
        if seen[t] then return end
        seen[t] = true
        assert.is_nil(rawget(t, "?"), name)
        assert.is_nil(rawget(t, "question"), name)
        for k, e in pairs(t) do
          if type(e) == "table" and type(e[1]) ~= "function" and k ~= "patterns" then walk(e, seen) end
        end
      end
      walk(kt, {})
    end
  end)
end)

-- #288: user actions on a `keys` combo and in a mode's keytable
describe("user actions (#288)", function()
  local modal = require("vimado.modal")
  local function runner(log)
    return function(action, ctx) log[#log + 1] = { action.label, ctx.count, ctx.key } end
  end
  local function base()
    return {
      label = "normal",
      j = { f, label = "line down" },
      ["0"] = { f, label = "first client" },
      Z = { label = "session", s = { f, label = "show keybinds" } },
      m = { label = "mark", patterns = { { "%l", f, label = "set mark" } } },
      f = { label = "find", ["*"] = { f, label = "class initial" } },
    }
  end

  it("merges new keys and sub-states; they run through the runner, returning nothing", function()
    local log, kt = {}, base()
    local errs = bindings.user_merge(kt, {
      ["\\"] = { label = "leader", w = { label = "work vm", run = "x" } },
      Z = { x = { label = "my quit", run = "y" } },
      F12 = { label = "f12", run = "z" },
    }, "normal", runner(log))
    assert.are.same({}, errs)
    local st, acts = modal.feed_keys(modal.start(kt), { "3", "\\", "w" })
    assert.are.equal(1, #acts)
    assert.is_nil(acts[1].fn(acts[1].ctx))
    assert.are.same({ { "work vm", 3, "w" } }, log)
    assert.is_true(st.active)
    assert.are.equal("session", kt.Z.label)
    assert.are.equal("my quit", kt.Z.x.label)
    assert.are.equal("show keybinds", kt.Z.s.label)
  end)

  it("skips a clash with vimado's keys, never overriding, and says why", function()
    local kt = base()
    local errs = bindings.user_merge(kt, {
      j = { label = "mine", run = "x" },
      Z = { label = "mine", s = { label = "mine", run = "x" }, q = { label = "ok", run = "x" } },
      m = { a = { label = "mine", run = "x" } },
      f = { x = { label = "mine", run = "x" } },
      ["5"] = { label = "five", run = "x" },
      ["0"] = { label = "zero", run = "x" },
      Escape = { label = "esc", run = "x" },
      ["?"] = { label = "q", run = "x" },
    }, "normal", runner({}), { Escape = true, ["?"] = true })
    assert.are.same({
      "mode_keys.normal: 0 is vimado's (first client); not bound",
      "mode_keys.normal: 5 is a count in normal mode; not bound",
      "mode_keys.normal: ? is kept by every mode; not bound",
      "mode_keys.normal: Escape is kept by every mode; not bound",
      "mode_keys.normal: Z s is vimado's (show keybinds); not bound",
      "mode_keys.normal: f x is vimado's (class initial); not bound",
      "mode_keys.normal: j is vimado's (line down); not bound",
      "mode_keys.normal: m a is vimado's (set mark); not bound",
    }, errs)
    assert.are.equal("line down", kt.j.label)
    assert.are.equal("show keybinds", kt.Z.s.label)
    assert.are.equal("ok", kt.Z.q.label)
    assert.is_nil(kt["5"])
  end)

  it("a sub-state over a vimado action, or an action over a vimado sub-state, is a clash", function()
    local kt = base()
    local errs = bindings.user_merge(kt, {
      j = { x = { label = "a", run = "x" } }, Z = { label = "b", run = "x" },
    }, "normal", runner({}))
    assert.are.same({ "mode_keys.normal: Z is vimado's (session); not bound",
                      "mode_keys.normal: j is vimado's (line down); not bound" }, errs)
  end)

  it("digits are keys outside normal's root; a fully skipped new sub-state leaves no prefix", function()
    local kt = { label = "media" }
    local errs = bindings.user_merge(kt, {
      ["5"] = { label = "five", run = "x" }, q = { label = "q", Escape = { label = "e", run = "x" } },
    }, "media", runner({}), { Escape = true })
    assert.are.same({ "mode_keys.media: q Escape is kept by every mode; not bound" }, errs)
    assert.are.equal("five", kt["5"].label)
    assert.is_nil(kt.q)
  end)

  it("a user root key derives its global, group user; its clash is the user's warning", function()
    local kt = { label = "normal", j = { f, label = "line down" } }
    bindings.user_merge(kt, {
      J = { label = "mine J", run = "x" },
      ["\\"] = { label = "leader", w = { label = "w", run = "x" } },
      F12 = { label = "dup", run = "x", global = "mod+j" },
    }, "normal", runner({}))
    local b, ws, mine = bindings.derive(bindings.entries(kt, {}), { modal = true, ignore = IGNORE })
    local by = {}
    for _, x in ipairs(b) do by[x.description] = x end
    assert.are.same({ "Mod4+Shift+j", "user action" }, { by["mine J"].combo, by["mine J"].group })
    assert.are.same({ "Mod4+backslash", "modal" }, { by["leader keys"].combo, by["leader keys"].group })
    assert.is_nil(by.dup)
    assert.are.same({ "keys: dup: mod+j is bound already (line down); not bound" }, mine)
    assert.are.same(mine, ws)
  end)

  it("a media user key with a string global runs directly (collect)", function()
    local log, kt = {}, { label = "media" }
    bindings.user_merge(kt, { o = { label = "open with", run = "x", global = "XF86Tools" } }, "media", runner(log))
    local e = bindings.collect(kt, "media")
    assert.are.same({ "open with", "XF86Tools", "user action", true }, { e[1].id, e[1].global, e[1].group, e[1].user_action })
    e[1].fn({ key = "o" })
    assert.are.same({ { "open with", nil, "o" } }, log)
  end)

  it("`keys` actions: entries of mode user, id = label; user_paths leaves them alone", function()
    local log = {}
    local keys = { ["mod+F12"] = { label = "term", run = "kitty" }, ["mod+F1"] = { "j" }, undo = false }
    local acts = bindings.user_actions(keys, runner(log))
    assert.are.equal(1, #acts)
    local paths, ids = bindings.user_paths({ j = { f, label = "line down" } }, keys)
    assert.are.same({ undo = false }, ids)
    assert.are.equal(1, #paths)
    local b, _, mine = bindings.derive(bindings.entries({}, acts), { modal = false, ignore = IGNORE })
    assert.are.same({ "Mod4+F12", "term", "user action", "user" }, { b[1].combo, b[1].description, b[1].group, b[1].mode })
    assert.are.same({}, mine)
    b[1].fn({ client = "c" })
    assert.are.same({ { "term" } }, log)
  end)

  it("a `keys` action on a combo vimado AI holds is the user's warning", function()
    local acts = bindings.user_actions({ ["mod+g"] = { label = "mine", run = "x" } }, runner({}))
    local b, _, mine = bindings.derive(bindings.entries({}, acts),
      { ignore = IGNORE, reserved = { ["Mod4+g"] = "vimado AI" } })
    assert.are.same({}, b)
    assert.are.same({ "keys: mine: mod+g is vimado AI's; not bound" }, mine)
  end)

  it("merges into every default keytable without error for fresh keys", function()
    local normal = require("vimado.modes.normal")
    local kt = normal.keytable(setmetatable({}, { __index = function() return f end }))
    assert.are.same({}, bindings.user_merge(kt, { F12 = { label = "x", run = "x" } }, "normal", runner({})))
    modal.start(kt)
  end)
end)

-- #288 x #287: the scratch leader is vimado's once `scratch` is set
describe("user keys and the scratch leader", function()
  local part = require("vimado.modes.normal.scratch")
  local config = require("vimado.config")
  local saved
  before_each(function() saved = config.scratch end)
  after_each(function() config.scratch = saved end)
  local nop = setmetatable({}, { __index = function() return f end })

  it("a user ` action clash-skips with scratch set; a new key under it merges", function()
    config.scratch = { term = { key = "t", cmd = "kitty" } }
    local kt = part.keys(nop)
    assert.are.same({ "mode_keys.normal: ` is vimado's (scratchpads); not bound" },
      bindings.user_merge(kt, { ["`"] = { label = "mine", run = "x" } }, "normal", f))
    assert.are.same({ "mode_keys.normal: ` t is vimado's (term); not bound" },
      bindings.user_merge(kt, { ["`"] = { t = { label = "mine", run = "x" }, x = { label = "x", run = "x" } } },
        "normal", f))
    assert.are.equal("x", kt["`"].x.label)
  end)

  it("without scratch the ` key is the user's", function()
    config.scratch = nil
    local kt = part.keys(nop)
    assert.are.same({}, bindings.user_merge(kt, { ["`"] = { label = "mine", run = "x" } }, "normal", f))
    assert.are.equal("mine", kt["`"].label)
  end)
end)
