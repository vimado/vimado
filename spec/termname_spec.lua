local termname = require("vimado.termname")

describe("termname.terminal_class / is_terminal", function()
  it("is the terminal knob's first word's basename, lower case", function()
    assert.are.equal("kitty", termname.terminal_class("kitty"))
    assert.are.equal("kitty", termname.terminal_class("/usr/bin/Kitty -1"))
    assert.is_nil(termname.terminal_class(""))
    assert.is_nil(termname.terminal_class(nil))
  end)

  it("matches the class case-insensitively", function()
    assert.is_true(termname.is_terminal("kitty", "kitty"))
    assert.is_true(termname.is_terminal("XTerm", "xterm -fa mono"))
    assert.is_false(termname.is_terminal("firefox", "kitty"))
    assert.is_false(termname.is_terminal(nil, "kitty"))
  end)
end)

describe("termname.parse", function()
  it("names the program of kitty's command-line title", function()
    assert.are.same({ program = "nvim", app = "nvim", rest = "vimado/minimap.lua" },
      termname.parse("nvim vimado/minimap.lua", "kitty"))
    assert.are.same({ program = "htop", app = "htop", rest = "" }, termname.parse("htop", "kitty"))
    -- a lone absolute path reads as a prompt's cwd, not a program
    assert.is_true(termname.parse("/usr/bin/btop", "kitty").shell)
  end)

  it("drops a user@host: prefix (kitty's shell integration)", function()
    assert.are.equal("ssh 10.0.0.1",
      termname.parse("me@garden: ssh -o ConnectTimeout=300 me@10.0.0.1", "kitty").app)
    assert.are.same({ shell = true, cwd = "/home/me/src" }, termname.parse("me@garden: /home/me/src", "kitty"))
    assert.are.equal("/home/me/src", termname.chip(termname.parse("me@garden: /home/me/src"), "x"))
    assert.are.same({ shell = true }, termname.parse("me@garden:", "kitty"))
  end)

  it("skips wrappers and env assignments", function()
    assert.are.equal("htop", termname.parse("sudo htop", "kitty").program)
    assert.are.equal("nvim", termname.parse("EDITOR=x TERM=y nvim a.lua", "kitty").program)
    assert.are.equal("make", termname.parse("time make check", "kitty").program)
  end)

  it("takes a path's basename when the program has arguments", function()
    local p = termname.parse("/usr/bin/nvim x.lua", "kitty")
    assert.are.equal("nvim", p.program)
    assert.are.equal("x.lua", p.rest)
  end)

  it("names ssh by its host, options and user dropped", function()
    assert.are.same({ program = "ssh", app = "ssh garden", rest = "", host = "garden" },
      termname.parse("ssh garden", "kitty"))
    assert.are.equal("ssh h.example", termname.parse("ssh -p 2222 -i key me@h.example uptime", "kitty").app)
    assert.are.equal("mosh box", termname.parse("mosh box", "kitty").app)
    -- no host: just ssh
    assert.are.equal("ssh", termname.parse("ssh -V", "kitty").app)
  end)

  it("reads vim's own title", function()
    assert.are.same({ program = "nvim", app = "nvim", rest = "minimap.lua (~/dev)" },
      termname.parse("minimap.lua (~/dev) - NVIM", "kitty"))
    assert.are.equal("vim", termname.parse("a.txt - VIM", "kitty").program)
  end)

  it("is a shell at a prompt: a cwd, bash's user@host: cwd, a bare shell name", function()
    for _, t in ipairs({ "~", "~/dev/vimado", "/etc", "me@box: ~/dev", "me@box:/tmp", "zsh", "/bin/bash" }) do
      assert.is_true(termname.parse(t, "kitty").shell, t)
    end
    assert.are.equal("~/dev", termname.parse("me@box: ~/dev", "kitty").cwd)
    assert.is_nil(termname.parse("zsh", "kitty").cwd)
  end)

  it("is nil when the title says nothing", function()
    assert.is_nil(termname.parse("", "kitty"))
    assert.is_nil(termname.parse("  ", "kitty"))
    assert.is_nil(termname.parse("kitty", "kitty"))
    assert.is_nil(termname.parse("Kitty", "kitty"))
    assert.is_nil(termname.parse(nil, "kitty"))
    assert.is_nil(termname.parse("sudo", "kitty"))
  end)
end)

describe("termname.label", function()
  it("maps known programs, ssh hosts, prompts, else the first two columns", function()
    assert.are.equal("vi", termname.label({ program = "nvim" }))
    assert.are.equal("ht", termname.label({ program = "htop" }))
    assert.are.equal("@g", termname.label({ program = "ssh", host = "garden" }))
    assert.are.equal("$", termname.label({ shell = true }))
    assert.are.equal("ca", termname.label({ program = "cargo" }))
    assert.are.equal("將", termname.label({ program = "將棋" }))
    assert.are.equal("x", termname.label({ program = "x" }))
    assert.is_nil(termname.label(nil))
  end)

  it("lets a minimap.labels program rule win, case-insensitively", function()
    local rules = { { class = "kitty", label = "kt" }, function() return "zz" end, { program = "NVIM", label = "nv" } }
    assert.are.equal("nv", termname.label({ program = "nvim" }, rules))
    assert.are.equal("ht", termname.label({ program = "htop" }, rules))
  end)
end)

describe("termname.of / client", function()
  it("names only the terminal's clients", function()
    local n = termname.of("kitty", "nvim a.lua", "kitty", {})
    assert.are.equal("nvim", n.app)
    assert.are.equal("vi", n.label)
    assert.is_nil(termname.of("firefox", "nvim a.lua", "kitty", {}))
    assert.is_nil(termname.of("kitty", "kitty", "kitty", {}))
  end)

  it("follows terminal_names and the config's rules", function()
    local cfg = { terminal_names = true, terminal = "kitty", minimap = { labels = { { program = "htop", label = "H" } } } }
    assert.are.equal("H", termname.client({ class = "kitty", name = "htop" }, cfg).label)
    cfg.terminal_names = false
    assert.is_nil(termname.client({ class = "kitty", name = "htop" }, cfg))
  end)
end)

describe("termname.chip / glyph", function()
  it("is the program and the rest of its line; a prompt keeps the title", function()
    assert.are.equal("nvim a.lua", termname.chip(termname.parse("sudo nvim a.lua"), "sudo nvim a.lua"))
    assert.are.equal("ssh garden", termname.chip(termname.parse("ssh -p 22 me@garden"), "ssh -p 22 me@garden"))
    assert.are.equal("~/dev", termname.chip({ shell = true }, "~/dev"))
    assert.are.equal("title", termname.chip(nil, "title"))
  end)

  it("draws the program's glyph when it has one, else the class's", function()
    local glyphs = require("vimado.glyphs")
    assert.are.equal(glyphs.apps.btop, termname.glyph("kitty", { program = "btop" }))
    assert.are.equal(glyphs.apps.kitty, termname.glyph("kitty", { program = "cargo" }))
    assert.are.equal(glyphs.apps.kitty, termname.glyph("kitty", { shell = true }))
    assert.are.equal(glyphs.apps.kitty, termname.glyph("kitty", nil))
  end)
end)

describe("termname.line", function()
  local cfg = { terminal_names = true, terminal = "kitty" }
  it("names an unnamed line by its terminal master's program or prompt cwd (#730)", function()
    assert.are.equal("nvim", termname.line({ class = "kitty", name = "nvim a.lua" }, cfg))
    assert.are.equal("ssh garden", termname.line({ class = "kitty", name = "ssh -p 22 me@garden" }, cfg))
    assert.are.equal("~/src/x", termname.line({ class = "kitty", name = "me@box: ~/src/x" }, cfg))
  end)

  it("keeps the class when the title says nothing, for other clients, or when off", function()
    assert.are.equal("kitty", termname.line({ class = "kitty", name = "zsh" }, cfg))
    assert.are.equal("kitty", termname.line({ class = "kitty", name = "kitty" }, cfg))
    assert.are.equal("firefox", termname.line({ class = "firefox", name = "nvim" }, cfg))
    assert.are.equal("kitty", termname.line({ class = "kitty", name = "htop" },
      { terminal_names = false, terminal = "kitty" }))
    assert.is_nil(termname.line({ name = "x" }, cfg))
  end)
end)
