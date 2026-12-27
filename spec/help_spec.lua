local help = require("vimado.help")

describe("help", function()
  it("lists only the docs on disk, in order", function()
    local have = { ["/r/README.md"] = true, ["/r/docs/mcp.md"] = true, ["/r/docs/THEMES.md"] = true }
    local docs = help.list("/r/", function(p) return have[p] == true end)
    assert.are.same({ "readme", "themes", "mcp" }, { docs[1].name, docs[2].name, docs[3].name })
    assert.are.equal("/r/docs/THEMES.md", docs[2].path)
    assert.are.equal(3, #docs)
  end)

  it("lists every user doc under docs/, or excludes it with a reason (#821)", function()
    local p = assert(io.popen("ls docs/*.md"))
    for line in p:lines() do
      local base = line:match("([^/]+)$")
      local listed = false
      for _, d in ipairs(help.DOCS) do if d.file == "docs/" .. base then listed = true end end
      if not listed then
        assert.is_string(help.EXCLUDED[base], "docs/" .. base .. " is neither in M.DOCS nor excluded")
      end
    end
    p:close()
  end)

  it("lists docs/ai.md as ai (#821)", function()
    local by = {}
    for _, d in ipairs(help.DOCS) do by[d.name] = d end
    assert.are.equal("docs/ai.md", by.ai.file)
  end)

  describe("check", function()
    it("takes a viewer or nothing", function()
      assert.is_nil(help.check({}, {}))
      assert.is_nil(help.check({ viewer = "glow -p" }, { viewer = "glow -p" }))
    end)
    it("rejects unknown keys and bad viewers", function()
      assert.matches("unknown key 'docs.x'", help.check({ x = 1 }, { x = 1 }))
      assert.matches("docs.viewer", help.check({ viewer = 3 }, { viewer = 3 }))
      assert.matches("docs.viewer", help.check({ viewer = "  " }, { viewer = "  " }))
    end)
  end)

  describe("viewer", function()
    local function env(t) return function(k) return t[k] end end
    it("prefers the knob, then $PAGER, then less -R", function()
      assert.are.equal("glow -p", help.viewer({ viewer = " glow -p " }, env({ PAGER = "more" })))
      assert.are.equal("more", help.viewer({}, env({ PAGER = "more" })))
      assert.are.equal("less -R", help.viewer({}, env({ PAGER = "" })))
      assert.are.equal("less -R", help.viewer(nil, env({})))
    end)
  end)

  describe("argv", function()
    it("appends the path to the viewer", function()
      assert.are.same({ "kitty", "-e", "less", "-R", "/r/a b.md" }, help.argv("kitty", "less -R", "/r/a b.md"))
    end)
    it("puts the path at %s", function()
      assert.are.same({ "kitty", "-e", "mdcat", "/p.md", "--paginate" },
        help.argv("kitty", "mdcat %s --paginate", "/p.md"))
    end)
    it("splits a terminal with flags", function()
      assert.are.same({ "kitty", "--class", "docs", "-e", "glow", "-p", "/p.md" },
        help.argv("kitty --class docs", "glow -p", "/p.md"))
    end)
    it("jumps a less viewer to the heading, others ignore it", function()
      assert.are.same({ "kitty", "-e", "less", "+/^#+ +Scratchpads", "-R", "/p.md" },
        help.argv("kitty", "less -R", "/p.md", "Scratchpads"))
      assert.are.same({ "kitty", "-e", "/usr/bin/less", "+/^#+ +A\\.B", "/p.md" },
        help.argv("kitty", "/usr/bin/less", "/p.md", "A.B"))
      assert.are.same({ "kitty", "-e", "glow", "-p", "/p.md" }, help.argv("kitty", "glow -p", "/p.md", "Scratchpads"))
    end)
  end)

  describe("heading", function()
    local text = "# Top\n## Scratchpad entries\n```\n# Scratchpads in a fence\n```\n## Scratchpads\n### Zen mode\n"
    it("finds the shortest heading holding every word, outside fences", function()
      assert.are.equal("Scratchpads", help.heading(text, "scratch"))
      assert.are.equal("Scratchpad entries", help.heading(text, "scratchpad ENTRIES"))
      assert.are.equal("Zen mode", help.heading(text, "zen"))
    end)
    it("lands on a knob's own section in docs/CONFIG.md (#815)", function()
      local f = assert(io.open("docs/CONFIG.md"))
      local config = f:read("*a")
      f:close()
      for _, knob in ipairs({ "theme", "keys", "gutter", "terminal", "terminal_names", "notifications" }) do
        assert.are.equal(knob, help.heading(config, knob))
      end
    end)
    it("is nil with no match or no words", function()
      assert.is_nil(help.heading(text, "nope"))
      assert.is_nil(help.heading(text, "  "))
    end)
  end)

  describe("parse / match", function()
    it("reads help queries", function()
      assert.is_nil(help.parse("helpful"))
      assert.is_nil(help.parse("kill help"))
      assert.are.same({ doc = "", section = "" }, help.parse(" help"))
      assert.are.same({ doc = "customizing", section = "scratch pads" }, help.parse("help Customizing scratch pads"))
    end)
    it("matches a name prefix, the exact name alone", function()
      local docs = { { name = "mcp" }, { name = "migrating" }, { name = "themes" } }
      assert.are.equal(3, #help.match(docs, { doc = "" }))
      assert.are.equal(2, #help.match(docs, { doc = "m" }))
      assert.are.equal(1, #help.match(docs, { doc = "mcp" }))
      assert.are.equal(0, #help.match(docs, { doc = "x" }))
    end)
  end)
end)
