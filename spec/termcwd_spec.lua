-- vimado/termcwd.lua: the terminal's directory for a new terminal (#711)
local t = require("vimado.termcwd")

describe("vimado.termcwd", function()
  it("names the program of a terminal command", function()
    assert.equal("kitty", t.program("kitty"))
    assert.equal("foot", t.program("/usr/bin/foot -o x"))
    assert.equal("", t.program(nil))
  end)

  it("matches a client class to the terminal, case apart", function()
    assert.is_true(t.is_terminal("kitty", "kitty"))
    assert.is_true(t.is_terminal("Alacritty", "/usr/bin/alacritty --x"))
    assert.is_false(t.is_terminal("firefox", "kitty"))
    assert.is_false(t.is_terminal(nil, "kitty"))
    assert.is_false(t.is_terminal("kitty", ""))
  end)

  it("parses a children file", function()
    assert.same({ 12, 7 }, t.parse_children("12 7 \n"))
    assert.same({}, t.parse_children(""))
    assert.same({}, t.parse_children(nil))
  end)

  describe("parse_stat", function()
    it("reads tty_nr and tpgid after a comm with spaces and parens", function()
      local st = t.parse_stat("42 (a (b) c) S 41 42 42 34816 77 4194304 1 0")
      assert.same({ tty = 34816, tpgid = 77 }, st)
    end)

    it("is nil on junk", function()
      assert.is_nil(t.parse_stat(nil))
      assert.is_nil(t.parse_stat("12 (x) S 1"))
    end)
  end)

  describe("foreground", function()
    local function stat(pid, tty, tpgid) return ("%d (x) S 1 %d %d %d %d 0"):format(pid, pid, pid, tty, tpgid) end
    local function procs(kids, stats)
      return function(p) return kids[p] end, function(p) return stats[p] end
    end

    it("skips tty-less helpers and takes the shell", function()
      local kc, ks = procs({ [100] = "101 102 103" },
        { [101] = stat(101, 0, -1), [102] = stat(102, 34816, 102), [103] = stat(103, 0, -1) })
      assert.equal(102, t.foreground(100, kc, ks))
    end)

    it("takes the tty's foreground group leader over the shell", function()
      local kc, ks = procs({ [100] = "102" }, { [102] = stat(102, 34816, 150), [150] = stat(150, 34816, 150) })
      assert.equal(150, t.foreground(100, kc, ks))
    end)

    it("falls back to the shell when the leader is gone", function()
      local kc, ks = procs({ [100] = "102" }, { [102] = stat(102, 34816, 150) })
      assert.equal(102, t.foreground(100, kc, ks))
    end)

    it("is nil without a shell", function()
      local kc, ks = procs({ [100] = "101" }, { [101] = stat(101, 0, -1) })
      assert.is_nil(t.foreground(100, kc, ks))
      assert.is_nil(t.foreground(100, function() return nil end, ks))
    end)
  end)

  describe("argv", function()
    it("gives kitty --directory", function()
      assert.same({ "kitty", "--directory", "/tmp/x y" }, t.argv("kitty", "/tmp/x y"))
    end)

    it("keeps the terminal's own arguments", function()
      assert.same({ "/usr/bin/foot", "-o", "a=b", "--working-directory", "/d" }, t.argv("/usr/bin/foot -o a=b", "/d"))
    end)

    it("puts a tail after the flag, or after the wrapped terminal", function()
      assert.same({ "kitty", "--directory", "/d", "-e", "vim" }, t.argv("kitty", "/d", { "-e", "vim" }))
      local a = t.argv("xterm", "/d", { "-e", "vim" })
      assert.same({ "xterm", "-e", "vim" }, { table.unpack(a, 6) })
    end)

    it("wraps an unknown terminal, the directory as a parameter", function()
      local a = t.argv("xterm -fg red", "/tmp/$(x)")
      assert.same({ "/bin/sh", "-c", 'cd -- "$1" && shift && exec "$@"', "vimado-termcwd", "/tmp/$(x)", "xterm", "-fg", "red" }, a)
    end)
  end)

  it("takes an absolute directory, else home", function()
    assert.equal("/tmp/x", t.dir("/tmp/x", "/h"))
    assert.equal("/h", t.dir(nil, "/h"))
    assert.equal("/h", t.dir("rel", "/h"))
  end)
end)
