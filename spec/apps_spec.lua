local apps = require("vimado.apps")

local function entry(t)
  return { show = t.show ~= false, Name = t.Name, cmdline = t.cmdline, GenericName = t.GenericName,
    Keywords = t.Keywords, categories = t.categories, file = t.file, id = t.id, Hidden = t.Hidden,
    Path = t.Path }
end

describe("apps.desktop_id", function()
  it("is the path below the applications dir, / as -", function()
    assert.are.equal("firefox.desktop", apps.desktop_id("/usr/share/applications/firefox.desktop",
      "/usr/share/applications/"))
    assert.are.equal("kde-foo.desktop", apps.desktop_id("/a/applications/kde/foo.desktop", "/a/applications/"))
    assert.is_nil(apps.desktop_id("/elsewhere/x.desktop", "/a/applications/"))
  end)
end)

describe("apps.tryexec_paths", function()
  it("searches PATH for a bare name, takes a path as is", function()
    assert.are.same({ "/usr/bin/gimp", "/bin/gimp" }, apps.tryexec_paths("gimp", "/usr/bin:/bin"))
    assert.are.same({ "/opt/x/run" }, apps.tryexec_paths("/opt/x/run", "/usr/bin"))
  end)
end)

describe("apps.dedupe (#248)", function()
  it("keeps shown entries with a name and a command, first one per name + command", function()
    local out = apps.dedupe({
      entry{ Name = "kitty ", cmdline = "kitty ", file = "/home/a.desktop" },
      entry{ Name = "kitty", cmdline = "kitty", file = "/usr/a.desktop" },
      entry{ Name = "hidden", cmdline = "x", show = false },
      entry{ Name = "nocmd" },
      entry{ Name = "Firefox", cmdline = "firefox" },
    })
    assert.are.equal(2, #out)
    assert.are.same({ "Firefox", "kitty" }, { out[1].name, out[2].name })
    assert.are.equal("kitty", out[2].cmdline)
    assert.are.equal("/home/a.desktop", out[2].file)
  end)

  it("sorts by name, case-insensitive, then exact case", function()
    local out = apps.dedupe({
      entry{ Name = "b", cmdline = "b" }, entry{ Name = "A", cmdline = "z" }, entry{ Name = "a", cmdline = "y" },
    })
    assert.are.same({ "A", "a", "b" }, { out[1].name, out[2].name, out[3].name })
  end)

  it("lets the first entry per desktop ID win, shown or not (a user override)", function()
    local out = apps.dedupe({
      entry{ id = "a.desktop", Name = "A mine", cmdline = "a --mine" },
      entry{ id = "a.desktop", Name = "A", cmdline = "a" },
      entry{ id = "b.desktop", Name = "B", cmdline = "b", show = false },
      entry{ id = "b.desktop", Name = "B", cmdline = "b" },
      entry{ id = "c.desktop", Name = "C", cmdline = "c", Hidden = true },
      entry{ id = "c.desktop", Name = "C", cmdline = "c" },
    })
    assert.are.equal(1, #out)
    assert.are.same({ "a.desktop", "A mine", "a --mine" }, { out[1].id, out[1].name, out[1].cmdline })
  end)

  it("keeps Path as the working directory", function()
    assert.are.equal("/srv", apps.dedupe({ entry{ Name = "x", cmdline = "x", Path = "/srv" } })[1].path)
    assert.is_nil(apps.dedupe({ entry{ Name = "x", cmdline = "x", Path = "" } })[1].path)
  end)

  it("carries GenericName, Keywords and categories", function()
    local out = apps.dedupe({ entry{ Name = "x", cmdline = "x", GenericName = "Web Browser",
      Keywords = { "www" }, categories = { "Network", "WebBrowser" } } })
    assert.are.equal("Web Browser", out[1].generic)
    assert.are.same({ "www" }, out[1].keywords)
    assert.are.same({ "Network", "WebBrowser" }, out[1].categories)
  end)
end)

describe("apps.kind", function()
  it("takes the most specific category, whatever the order", function()
    assert.are.same({ "◇", "web", "browser" }, { apps.kind({ "Network", "WebBrowser" }) })
    assert.are.same({ "▣", "shell", "terminal" }, { apps.kind({ "System", "TerminalEmulator" }) })
    assert.are.same({ "◐", "files", "files" }, { apps.kind({ "Utility", "FileManager" }) })
  end)

  it("falls back to a plain app", function()
    assert.are.same({ "›", "app", "app" }, { apps.kind(nil) })
    assert.are.same({ "›", "app", "app" }, { apps.kind({ "X-Unknown" }) })
  end)
end)

describe("apps.rows", function()
  local list = apps.dedupe({
    entry{ Name = "Firefox", cmdline = "firefox", GenericName = "Web Browser", categories = { "WebBrowser" } },
    entry{ Name = "mpv", cmdline = "mpv", categories = { "AudioVideo" } },
  })

  it("makes spawn rows with the category word as hint", function()
    local r = apps.rows(list, "category")
    assert.are.same({ glyph = "◇", icon = "browser", label = "Firefox", hint = "web", keys = {}, action = "spawn",
      arg = "firefox", app = list[1], search = "web Web Browser", count = 0 }, r[1])
  end)

  it("hints GenericName when asked, the category word without one", function()
    local r = apps.rows(list, "generic")
    assert.are.equal("Web Browser", r[1].hint)
    assert.are.equal("media", r[2].hint)
  end)

  it("finds by the category word, GenericName and Keywords whatever the hint", function()
    local l = apps.dedupe({ entry{ Name = "kitty", cmdline = "kitty", GenericName = "Terminal emulator",
      Keywords = { "tty", "term" }, categories = { "TerminalEmulator" } } })
    assert.are.equal("shell Terminal emulator tty term", apps.rows(l, "generic")[1].search)
  end)

  it("counts by desktop ID, else by menubar's Name key", function()
    local l = apps.dedupe({ entry{ id = "f.desktop", Name = "Files", cmdline = "thunar" },
      entry{ id = "g.desktop", Name = "Gimp", cmdline = "gimp" }, entry{ Name = "x", cmdline = "x" } })
    local r = apps.rows(l, "category", { ["f.desktop"] = 4, Files = 9, Gimp = 2 })
    assert.are.same({ 4, 2, 0 }, { r[1].count, r[2].count, r[3].count })
    assert.are.equal("f.desktop", apps.count_key(l[1]))
    assert.are.equal("x", apps.count_key(l[3]))
  end)

  it("skips a GenericName that repeats the name", function()
    local l = apps.dedupe({ entry{ Name = "Bulk Rename", cmdline = "thunar -B", GenericName = "Bulk Rename",
      categories = { "Utility" } } })
    assert.are.equal("utility", apps.rows(l, "generic")[1].hint)
  end)
end)

describe("apps.command (Shift+Enter)", function()
  it("wraps the pick in the terminal", function()
    assert.are.equal("kitty -e gimp", apps.command({ arg = "gimp" }, true, "kitty"))
    assert.are.equal("gimp", apps.command({ arg = "gimp" }, false, "kitty"))
  end)
  it("doesn't wrap one that runs in a terminal already", function()
    local htop = apps.dedupe({ { show = true, Name = "htop", cmdline = "kitty -e htop", Terminal = true } })[1]
    assert.is_true(htop.terminal)
    assert.are.equal("kitty -e htop", apps.command({ arg = htop.cmdline, app = htop }, true, "kitty"))
    assert.are.equal("kitty -e nvim", apps.command({ arg = "kitty -e nvim" }, true, "kitty"))
    assert.are.equal("kitty", apps.command({ arg = "kitty" }, true, "kitty"))
    assert.are.equal("kitty2 -e x", apps.command({ arg = "x" }, true, "kitty2"))
  end)
end)

describe("apps counts (menubar's menu_count_file)", function()
  it("parses name;count lines and skips junk", function()
    assert.are.same({ Firefox = 3, ["a b"] = 1 },
      apps.parse_counts("Firefox;3\nbad line\na b;1\nx;y\n"))
    assert.are.same({}, apps.parse_counts(nil))
  end)

  it("formats sorted, and round-trips", function()
    local text = apps.format_counts({ b = 2, a = 1 })
    assert.are.equal("a;1\nb;2\n", text)
    assert.are.same({ a = 1, b = 2 }, apps.parse_counts(text))
  end)

  it("bumps a count, dropping names the format can't hold", function()
    local c = apps.bump({ a = 1 }, "a")
    assert.are.equal(2, c.a)
    assert.are.equal(1, apps.bump(c, "new").new)
    assert.is_nil(apps.bump(c, "x;y")["x;y"])
    assert.is_nil(apps.bump(c, "x\ny")["x\ny"])
  end)
end)
