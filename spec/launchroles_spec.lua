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
end)
