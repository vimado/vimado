-- the launch substate's roles and their resolution (#265)
local roles = require("vimado.launchroles")
local mimeapps = require("vimado.mimeapps")

describe("launchroles", function()
  local by = roles.by_key()
  local apps = {
    ["firefox.desktop"] = { name = "Firefox", cmdline = "firefox" },
    ["org.gnome.Nautilus.desktop"] = { name = "Files", cmdline = "nautilus" },
  }
  local function ctx(over)
    local c = {
      config = { terminal = "kitty", editor = "nvim", file_manager = "thunar" },
      env = function() return nil end,
      lists = { mimeapps.parse("[Default Applications]\nx-scheme-handler/https=firefox.desktop\n"
        .. "inode/directory=org.gnome.Nautilus.desktop\naudio/mpeg=gone.desktop\n") },
      app = function(id) return apps[id] end,
    }
    for k, v in pairs(over or {}) do c[k] = v end
    return c
  end

  it("has the six roles in order, none on a placement key", function()
    local keys = {}
    for i, r in ipairs(roles.ROLES) do keys[i] = r.key end
    assert.are.same({ "t", "f", "w", "m", "e", "p" }, keys)
    for _, p in ipairs(roles.PLACES) do assert.is_nil(by[p.key], p.key) end
  end)

  it("resolves a MIME default to its app", function()
    assert.are.same({ name = "Firefox", app = apps["firefox.desktop"] }, roles.resolve(by.w, ctx()))
    assert.are.same({ name = "Files", app = apps["org.gnome.Nautilus.desktop"] }, roles.resolve(by.f, ctx()))
  end)

  it("falls back to the knob or the environment", function()
    local none = ctx({ lists = {} })
    assert.are.same({ name = "thunar", cmd = "thunar" }, roles.resolve(by.f, none))
    local env = ctx({ lists = {}, env = function(k) return k == "BROWSER" and "/usr/bin/qutebrowser:lynx" or nil end })
    assert.are.same({ name = "qutebrowser", cmd = "/usr/bin/qutebrowser" }, roles.resolve(by.w, env))
  end)

  it("runs the editor knob in the terminal, else the text/plain default", function()
    assert.are.same({ name = "nvim", cmd = "kitty -e nvim" }, roles.resolve(by.e, ctx()))
    local c = ctx({ config = { terminal = "kitty" },
      lists = { mimeapps.parse("[Default Applications]\ntext/plain=firefox.desktop\n") } })
    assert.are.equal("Firefox", roles.resolve(by.e, c).name)
  end)

  it("says why a role has no app", function()
    assert.are.same({ missing = "no default app for x-scheme-handler/mailto" }, roles.resolve(by.m, ctx()))
    -- a default that isn't installed (or hides) doesn't count
    assert.are.same({ missing = "no default app for audio/mpeg" }, roles.resolve(by.p, ctx()))
    assert.are.same({ missing = "no default app for x-scheme-handler/https, $BROWSER is unset" },
      roles.resolve(by.w, ctx({ lists = {} })))
    assert.are.same({ missing = "terminal is unset" }, roles.resolve(by.t, ctx({ config = {} })))
  end)

  it("labels a role with its app or none", function()
    assert.are.equal("web: Firefox", roles.label(by.w, roles.resolve(by.w, ctx())))
    assert.are.equal("mail: none", roles.label(by.m, roles.resolve(by.m, ctx())))
  end)

  -- #266: the user's `launch` knob
  describe("launch knob", function()
    local function keys(list)
      local out = {}
      for i, r in ipairs(list) do out[i] = r.key end
      return out
    end

    it("adds letters after the defaults, by key", function()
      local list = roles.roles({ s = "steam.desktop", b = { "blender", "--factory" }, z = "zathura ~/x.pdf" })
      assert.are.same({ "t", "f", "w", "m", "e", "p", "b", "s", "z" }, keys(list))
      local by_k = roles.by_key(list)
      assert.are.same({ key = "s", from = { { "desktop", "steam.desktop" } }, what = "steam" }, by_k.s)
      assert.are.same({ { "cmd", { "blender", "--factory" } } }, by_k.b.from)
      assert.are.equal("zathura", roles.placeholder(by_k.z))
      assert.are.equal("blender", roles.placeholder(by_k.b))
      assert.are.equal("steam", roles.placeholder(by_k.s))
    end)

    it("overrides a role by name or by its letter, keeping its place and name", function()
      for _, launch in ipairs({ { web = "chromium.desktop" }, { w = "chromium.desktop" } }) do
        local list = roles.roles(launch)
        assert.are.same({ "t", "f", "w", "m", "e", "p" }, keys(list))
        assert.are.same({ key = "w", name = "web", from = { { "desktop", "chromium.desktop" } } }, list[3])
      end
      assert.are.equal("t", roles.ROLES[1].key)  -- the defaults are untouched
      assert.are.same({ { "mime", "x-scheme-handler/https" }, { "env", "BROWSER" } }, by.w.from)
    end)

    it("drops a role set to false, by name or letter", function()
      assert.are.same({ "t", "f", "w", "e", "p" }, keys(roles.roles({ mail = false })))
      assert.are.same({ "t", "f", "w", "m", "e" }, keys(roles.roles({ p = false })))
      assert.are.same({ "t", "f", "w", "m", "e", "p" }, keys(roles.roles({ x = false })))
    end)

    it("resolves desktop IDs and commands", function()
      local apps2 = { ["steam.desktop"] = { name = "Steam" } }
      local c = ctx({ app = function(id) return apps2[id] end })
      local list = roles.by_key(roles.roles({ s = "steam.desktop", g = "gone.desktop",
        b = { "blender" }, z = "zathura ~/x.pdf", mail = "thunderbird" }))
      assert.are.same({ name = "Steam", app = apps2["steam.desktop"] }, roles.resolve(list.s, c))
      assert.are.same({ missing = "gone.desktop is not installed (or NoDisplay)" }, roles.resolve(list.g, c))
      assert.are.same({ name = "blender", cmd = { "blender" } }, roles.resolve(list.b, c))
      -- a string runs in the shell, like launcher_cmd
      assert.are.same({ name = "zathura", cmd = "zathura ~/x.pdf", shell = true }, roles.resolve(list.z, c))
      assert.are.equal("Steam", roles.label(list.s, roles.resolve(list.s, c)))
      assert.are.equal("gone: none", roles.label(list.g, roles.resolve(list.g, c)))
      assert.are.equal("mail: thunderbird", roles.label(list.m, roles.resolve(list.m, c)))
    end)

    it("checks keys, values and clashes", function()
      assert.is_nil(roles.check({}))
      assert.is_nil(roles.check({ s = "steam.desktop", web = "firefox.desktop", mail = false,
        b = { "blender", "--factory" }, ["ñ"] = "foo", Z = "bar", ["1"] = "baz" }))
      assert.matches("'launch' keys must be letters or role names, got number 1", roles.check({ "steam.desktop" }))
      assert.matches("'launch.browser': a key is one letter or a role %(terminal, files, web, mail, editor, music%)",
        roles.check({ browser = "x" }))
      assert.matches("'launch. ': a key is one letter", roles.check({ [" "] = "x" }))
      for _, k in ipairs({ "a", "A", "I", "o", "O" }) do
        assert.matches("'launch." .. k .. "': " .. k .. " is the .+ placement in the launch substate", roles.check({ [k] = "x" }))
      end
      assert.matches("'launch.%?': %? opens the mode palette", roles.check({ ["?"] = "x" }))
      assert.are.equal("'launch.w' and 'launch.web' both set the letter w", roles.check({ w = "x", web = "y" }))
      assert.are.equal("'launch.m' and 'launch.mail' both set the letter m", roles.check({ m = "x", mail = false }))
      for _, bad in ipairs({ true, 3, "", "  " }) do
        assert.matches("'launch.s' must be a desktop ID", roles.check({ s = bad }))
      end
      for _, bad in ipairs({ {}, { "a", 2 }, { "" }, { "a", x = 1 } }) do
        assert.matches("'launch.s' must be an argv list of strings", roles.check({ s = bad }))
      end
    end)
  end)
end)
