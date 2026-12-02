local apps = require("vimado.apps")

local function entry(t)
  return { show = t.show ~= false, Name = t.Name, cmdline = t.cmdline, GenericName = t.GenericName,
    Keywords = t.Keywords, categories = t.categories, file = t.file }
end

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
    assert.are.same({ "◇", "web" }, { apps.kind({ "Network", "WebBrowser" }) })
    assert.are.same({ "▣", "shell" }, { apps.kind({ "System", "TerminalEmulator" }) })
    assert.are.same({ "◐", "files" }, { apps.kind({ "Utility", "FileManager" }) })
  end)

  it("falls back to a plain app", function()
    assert.are.same({ "›", "app" }, { apps.kind(nil) })
    assert.are.same({ "›", "app" }, { apps.kind({ "X-Unknown" }) })
  end)
end)

describe("apps.rows", function()
  local list = apps.dedupe({
    entry{ Name = "Firefox", cmdline = "firefox", GenericName = "Web Browser", categories = { "WebBrowser" } },
    entry{ Name = "mpv", cmdline = "mpv", categories = { "AudioVideo" } },
  })

  it("makes spawn rows with the category word as hint", function()
    local r = apps.rows(list, "category")
    assert.are.same({ glyph = "◇", label = "Firefox", hint = "web", keys = {}, action = "spawn",
      arg = "firefox", app = list[1] }, r[1])
  end)

  it("hints GenericName when asked, the category word without one", function()
    local r = apps.rows(list, "generic")
    assert.are.equal("Web Browser", r[1].hint)
    assert.are.equal("media", r[2].hint)
  end)

  it("skips a GenericName that repeats the name", function()
    local l = apps.dedupe({ entry{ Name = "Bulk Rename", cmdline = "thunar -B", GenericName = "Bulk Rename",
      categories = { "Utility" } } })
    assert.are.equal("utility", apps.rows(l, "generic")[1].hint)
  end)
end)

describe("apps.top", function()
  it("keeps the n most launched, ties in list order", function()
    local rows = { { label = "a" }, { label = "b" }, { label = "c" }, { label = "d" } }
    local out = apps.top(rows, { c = 5, d = 1 }, 3)
    assert.are.same({ "c", "d", "a" }, { out[1].label, out[2].label, out[3].label })
    assert.are.equal(4, #apps.top(rows, {}, 9))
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
