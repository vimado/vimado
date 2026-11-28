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
        "keys: b: mod+j is bound already (a); not bound",
        "keys: c: 'k' needs Control or a Mod modifier unless it is an F-key, XF86 key, Print, Pause, Scroll_Lock, Menu or Insert",
        "keys: no action 'nope' (an awful.key description, see mod+s)",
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
      assert.are.equal("move to tag 1", b[bindings.grabbed({ "Shift", "Mod4" }, "!", IGNORE)].id)
      assert.are.equal("view tag 2", b[bindings.grabbed({ "Mod4" }, "2", IGNORE)].id)
      assert.are.equal("prev layout", b[bindings.grabbed({ "Mod4", "Shift" }, " ", IGNORE)].id)
      assert.is_nil(b[bindings.grabbed({}, "j", IGNORE)])
    end)
  end)
end)
