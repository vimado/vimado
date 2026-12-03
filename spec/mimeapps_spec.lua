-- the XDG mimeapps.list parser and default lookup (#265)
local mimeapps = require("vimado.mimeapps")

describe("mimeapps.parse", function()
  it("reads the three groups, trailing ; optional, comments and other groups skipped", function()
    local l = mimeapps.parse(table.concat({
      "# a comment",
      "[Default Applications]",
      "x-scheme-handler/https=firefox.desktop;chromium.desktop;",
      " inode/directory = thunar.desktop ",
      "[Other Group]",
      "text/plain=nope.desktop",
      "[Added Associations]",
      "text/plain=mousepad.desktop;nvim.desktop",
      "",
      "[Removed Associations]",
      "text/plain=nvim.desktop;",
    }, "\n"))
    assert.are.same({ ["x-scheme-handler/https"] = { "firefox.desktop", "chromium.desktop" },
                      ["inode/directory"] = { "thunar.desktop" } }, l.default)
    assert.are.same({ ["text/plain"] = { "mousepad.desktop", "nvim.desktop" } }, l.added)
    assert.are.same({ ["text/plain"] = { "nvim.desktop" } }, l.removed)
  end)

  it("reads a mimeinfo.cache as added associations", function()
    local l = mimeapps.parse("[MIME Cache]\ninode/directory=kitty-open.desktop;thunar.desktop;\n")
    assert.are.same({ ["inode/directory"] = { "kitty-open.desktop", "thunar.desktop" } }, l.added)
  end)

  it("gives empty groups for nil or junk", function()
    assert.are.same({ default = {}, added = {}, removed = {} }, mimeapps.parse(nil))
    assert.are.same({ default = {}, added = {}, removed = {} }, mimeapps.parse("garbage\n=x\n"))
  end)
end)

describe("mimeapps.paths", function()
  local function env(t) return function(k) return t[k] end end

  it("defaults the XDG dirs under HOME", function()
    assert.are.same({
      "/h/.config/mimeapps.list", "/etc/xdg/mimeapps.list",
      "/h/.local/share/applications/mimeapps.list",
      "/usr/local/share/applications/mimeapps.list", "/usr/share/applications/mimeapps.list",
      "/h/.local/share/applications/mimeinfo.cache",
      "/usr/local/share/applications/mimeinfo.cache", "/usr/share/applications/mimeinfo.cache",
    }, mimeapps.paths(env({ HOME = "/h" })))
  end)

  it("puts the desktop-specific file first in each dir", function()
    assert.are.same({
      "/c/awesome-mimeapps.list", "/c/mimeapps.list",
      "/x/awesome-mimeapps.list", "/x/mimeapps.list",
      "/d/applications/awesome-mimeapps.list", "/d/applications/mimeapps.list",
      "/s/applications/awesome-mimeapps.list", "/s/applications/mimeapps.list",
      "/d/applications/mimeinfo.cache", "/s/applications/mimeinfo.cache",
    }, mimeapps.paths(env({ HOME = "/h", XDG_CURRENT_DESKTOP = "Awesome", XDG_CONFIG_HOME = "/c",
      XDG_CONFIG_DIRS = "/x", XDG_DATA_HOME = "/d", XDG_DATA_DIRS = "/s" })))
  end)
end)

describe("mimeapps.default", function()
  local installed = { ["firefox.desktop"] = true, ["chromium.desktop"] = true, ["mousepad.desktop"] = true }
  local function has(id) return installed[id] == true end
  local user = mimeapps.parse("[Default Applications]\nx-scheme-handler/https=gone.desktop;chromium.desktop\n")
  local system = mimeapps.parse("[Default Applications]\nx-scheme-handler/https=firefox.desktop\n"
    .. "[Added Associations]\ntext/plain=nvim.desktop;mousepad.desktop\n")

  it("takes the first installed default, the more important file first", function()
    assert.are.equal("chromium.desktop", mimeapps.default({ user, system }, "x-scheme-handler/https", has))
    assert.are.equal("firefox.desktop", mimeapps.default({ system, user }, "x-scheme-handler/https", has))
  end)

  it("falls back to an installed added association", function()
    assert.are.equal("mousepad.desktop", mimeapps.default({ user, system }, "text/plain", has))
  end)

  it("skips an association removed in the same or a more important file", function()
    local rm = mimeapps.parse("[Removed Associations]\ntext/plain=mousepad.desktop\n")
    assert.is_nil(mimeapps.default({ rm, system }, "text/plain", has))
    -- a less important file's removal doesn't apply
    assert.are.equal("mousepad.desktop", mimeapps.default({ system, rm }, "text/plain", has))
  end)

  it("is nil with no entry", function()
    assert.is_nil(mimeapps.default({ user, system }, "x-scheme-handler/mailto", has))
    assert.is_nil(mimeapps.default({}, "text/plain", has))
  end)
end)
