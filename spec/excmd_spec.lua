local excmd = require("vimado.excmd")
local skin = require("vimado.skin")

local T = skin.strings.manga

describe("excmd.parse", function()
  it("takes :! with or without a line", function()
    assert.same({ kind = "sh", line = "ls -la", prefix = "!" }, excmd.parse("!ls -la"))
    assert.same({ kind = "sh", line = "", prefix = "!" }, excmd.parse("!"))
    assert.same({ kind = "sh", line = "echo hi", prefix = "!" }, excmd.parse("  !  echo hi  "))
  end)

  it("takes term and terminal only with a space after them", function()
    assert.same({ kind = "term", line = "htop", prefix = "term " }, excmd.parse("term htop"))
    assert.same({ kind = "term", line = "nvim a b", prefix = "term " }, excmd.parse("terminal nvim a b"))
    assert.same({ kind = "term", line = "", prefix = "term " }, excmd.parse("term "))
    assert.is_nil(excmd.parse("term"))
    assert.is_nil(excmd.parse("terminal"))
    assert.is_nil(excmd.parse("termite"))
  end)

  it("leaves any other query alone", function()
    assert.is_nil(excmd.parse("firefox"))
    assert.is_nil(excmd.parse("lua print(1)"))
    assert.is_nil(excmd.parse(nil))
    assert.is_nil(excmd.parse("a!b"))
  end)

  it("turns control characters into spaces", function()
    assert.same("echo a b", excmd.parse("!echo a\tb").line)
  end)
end)

describe("excmd argv", function()
  it("hands a shell line to sh -c as one entry", function()
    local line = "echo \"$HOME\"; rm -rf 'x' && `id`"
    assert.same({ "/bin/sh", "-c", line }, excmd.sh_argv(line))
  end)

  it("runs :term's line as $1 of a fixed script, never spliced into it", function()
    local line = "htop; echo 'it'"
    local argv = excmd.term_argv("kitty --single-instance", line)
    assert.same({ "kitty", "--single-instance", "-e", "/bin/sh", "-c", excmd.HOLD, "vimado-term", line }, argv)
    assert.is_nil(excmd.HOLD:find(line, 1, true))
  end)

  it("opens the bare terminal for an empty line", function()
    assert.same({ "kitty" }, excmd.term_argv("kitty", ""))
  end)
end)

describe("excmd $PATH", function()
  it("splits $PATH, absolute dirs once each, in order", function()
    assert.same({ "/usr/bin", "/bin", "/home/u/.local/bin" },
      excmd.path_dirs("/usr/bin::/bin:.:/usr/bin:/home/u/.local/bin:"))
    assert.same({}, excmd.path_dirs(nil))
  end)

  it("lists executables with find over argv", function()
    local argv = excmd.scan_argv({ "/usr/bin", "/a b" })
    assert.same({ "find", "-L", "/usr/bin", "/a b" }, { argv[1], argv[2], argv[3], argv[4] })
    assert.equal("%f\\n", argv[#argv])
  end)

  it("parses names sorted and once each", function()
    assert.same({ "cat", "htop", "ls" }, excmd.parse_names("ls\nhtop\n\nls\ncat\nbad name\n"))
  end)
end)

describe("excmd history", function()
  it("parses entries, dropping blanks and non-commands", function()
    assert.same({ "!ls", "term htop" }, excmd.parse_history("!ls\nfoo\n!\nterm htop\n"))
  end)

  it("round-trips through format", function()
    local h = { "!make", "term nvim" }
    assert.same(h, excmd.parse_history(excmd.format_history(h)))
    assert.equal("", excmd.format_history({}))
  end)

  it("pushes newest last, moving a repeat up, capped", function()
    assert.same({ "!b", "!c", "!a" }, excmd.push({ "!a", "!b", "!c" }, "!a"))
    assert.same({ "!b", "!c" }, excmd.push({ "!a", "!b" }, "!c", 2))
  end)
end)

describe("excmd.complete", function()
  local names = { "htop", "htpasswd", "make", "makepkg", "nvim" }
  local hist = { "!make check", "!make test", "term htop -d 5" }

  it("completes the command word from $PATH, a single match with its space", function()
    assert.equal("!nvim ", excmd.complete("!nv", names, hist))
    assert.equal("term nvim ", excmd.complete("term nv", names, hist))
  end)

  it("extends several matches to their common prefix", function()
    assert.equal("!htp", excmd.complete("!h", { "htpa", "htpb" }, {}))
    assert.is_nil(excmd.complete("!ht", { "htop", "htpasswd" }, {}))
  end)

  it("falls back to the history past the command word", function()
    assert.equal("!make ", excmd.complete("!make", { "make" }, hist))
    assert.is_nil(excmd.complete("!make c", {}, {}))
    assert.equal("!make check", excmd.complete("!make c", names, hist))
    assert.is_nil(excmd.complete("!make t", names, { "!make test", "!make tags" }))
    assert.equal("term htop -d 5", excmd.complete("term htop -", names, hist))
  end)

  it("keeps the kinds apart", function()
    assert.is_nil(excmd.complete("!htop -", names, hist))
  end)

  it("is nil for a non-command or nothing to add", function()
    assert.is_nil(excmd.complete("firefox", names, hist))
    assert.is_nil(excmd.complete("!zz", names, hist))
  end)
end)

describe("excmd.rows", function()
  local ctx = { names = { "htop", "htpasswd", "make" }, history = { "!htop -t", "!make", "term htop" } }

  it("is nil for any other query", function()
    assert.is_nil(excmd.rows("firefox", ctx, T))
  end)

  it("puts the run row first, then history, then $PATH names", function()
    local secs = excmd.rows("!ht", ctx, T)
    assert.equal(1, #secs)
    local items = secs[1].items
    assert.same({ kind = "sh", line = "ht" }, items[1].op)
    assert.equal(T.pal_sh_run:format("ht"), items[1].label)
    assert.equal("htop -t", items[2].label)
    assert.equal("!htop -t", items[2].complete)
    assert.equal("htop", items[3].label)
    assert.equal("!htop ", items[3].complete)
    assert.equal("htpasswd", items[4].label)
    assert.equal(4, #items)
  end)

  it("shows an inert hint for a bare !, a plain terminal for a bare term", function()
    assert.is_nil(excmd.rows("!", ctx, T)[1].items[1].op)
    assert.same({ kind = "term", line = "" }, excmd.rows("term ", ctx, T)[1].items[1].op)
  end)

  it("drops the $PATH row equal to the typed word", function()
    local items = excmd.rows("!make", ctx, T)[1].items
    assert.equal(1, #items)
  end)

  it("caps the history and $PATH rows", function()
    local many = {}
    for i = 1, 20 do many[i] = ("a%02d"):format(i) end
    local items = excmd.rows("!a", { names = many, history = {} }, T)[1].items
    assert.equal(1 + excmd.MAX_PATH_ROWS, #items)
  end)
end)

describe("excmd.launcher_line", function()
  it("is the trimmed text, nil when blank", function()
    assert.equal("xterm -e top", excmd.launcher_line("  xterm -e top "))
    assert.is_nil(excmd.launcher_line("   "))
  end)
end)

describe("excmd.toast", function()
  it("shows the output lines and the exit status", function()
    local t = excmd.toast("ls", { "a", "b" }, 0, "exit", 0, T)
    assert.equal("!ls", t.title)
    assert.equal("a\nb\n" .. T.pal_sh_exit:format(0), t.text)
    assert.is_false(t.critical)
  end)

  it("caps the lines and counts the rest", function()
    local lines = {}
    for i = 1, excmd.TOAST_LINES + 3 do lines[i] = tostring(i) end
    local t = excmd.toast("seq", lines, 5, "exit", 0, T)
    assert.truthy(t.text:find(T.pal_sh_more:format(8), 1, true))
  end)

  it("is critical on a failure or a signal, quiet output says so", function()
    local t = excmd.toast("false", {}, 0, "exit", 1, T)
    assert.is_true(t.critical)
    assert.equal(T.pal_sh_quiet .. "\n" .. T.pal_sh_exit:format(1), t.text)
    assert.truthy(excmd.toast("x", {}, 0, "signal", 9, T).text:find(T.pal_sh_signal:format(9), 1, true))
  end)

  it("cuts a long line without splitting a codepoint", function()
    local t = excmd.toast("x", { ("é"):rep(150) }, 0, "exit", 0, T)
    local first = t.text:match("^[^\n]+")
    assert.truthy(require("vimado.luacompat").utf8.len(first))
  end)
end)
