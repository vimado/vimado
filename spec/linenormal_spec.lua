local lineedit = require("vimado.lineedit")
local linenormal = require("vimado.linenormal")
local modal = require("vimado.modal")

-- "ab|c": the block on c (in normal mode), or the caret before it (editing)
local function at(s)
  local i = s:find("|", 1, true)
  return lineedit.new(s:sub(1, i - 1) .. s:sub(i + 1), i - 1)
end
local function show(st) return st.text:sub(1, st.cursor) .. "|" .. st.text:sub(st.cursor + 1) end

-- an editor on a fake host; run(keys) feeds key names through modal as the
-- palette does. h.mode: "normal" or "insert"; h.yanks: { { text, op } }
local function editor(s, reg)
  local h = { line = at(s), mode = "normal", yanks = {}, reg = reg or "" }
  h.ed = linenormal.new({
    get = function() return h.line end,
    set = function(st) h.line = st end,
    insert = function(st) h.line, h.mode = st, "insert" end,
    accept = function() h.accepted = true end,
    cancel = function() h.cancelled = true end,
    yank = function(text, op) h.yanks[#h.yanks + 1] = { text, op }; h.reg = text end,
    put = function() return h.reg end,
  })
  h.st = modal.start(h.ed.keytable, { name = "cmdline" })
  function h.run(...)
    local names = {}
    for _, arg in ipairs({ ... }) do
      for k in arg:gmatch("%S+") do names[#names + 1] = k end
    end
    for _, name in ipairs(names) do
      local acts
      h.st, acts = modal.feed_keys(h.st, { name })
      for _, a in ipairs(acts) do
        if a.kind == "run" then h.st = modal.record(h.st, a.fn(a.ctx))
        elseif a.kind == "undo" then a.fn() end
      end
    end
    return show(h.line)
  end
  -- C-f again after editing: the line as typed
  function h.back(typed)
    local line, undo = h.ed.enter(at(typed))
    h.line, h.mode = line, "normal"
    h.st = modal.record(h.st, undo)
    return show(h.line)
  end
  return h
end

local function keys(s) local t = {} for k in s:gmatch("%S+") do t[#t + 1] = k end return t end
local function run(s, ks, reg) local h = editor(s, reg); return h.run(table.unpack(keys(ks))), h end

describe("linenormal", function()
  it("enters with the block on the char before the caret", function()
    local ed = linenormal.new({})
    assert.are.equal("rename fo|o", show((ed.enter(lineedit.new("rename foo")))))
    assert.are.equal("|ab", show((ed.enter(at("|ab")))))
    assert.are.equal("|ab", show((ed.enter(at("a|b")))))
    assert.are.equal("開|発", show((ed.enter(at("開発|")))))
    assert.are.equal("|", show((ed.enter(at("|")))))
  end)

  it("moves by char with h l, clamped to the line, with counts", function()
    assert.are.equal("a|bc", (run("ab|c", "h")))
    assert.are.equal("|abc", (run("a|bc", "5 h")))
    assert.are.equal("ab|c", (run("a|bc", "9 l")))
    assert.are.equal("か|な", (run("|かな", "l")))
  end)

  it("moves by word with w b e, stopping between ASCII, punctuation and kana", function()
    local s = "|open 開発ターミナル foo.bar"
    assert.are.equal("open |開発ターミナル foo.bar", (run(s, "w")))
    assert.are.equal("open 開発|ターミナル foo.bar", (run(s, "w w")))
    assert.are.equal("open 開発ターミナル |foo.bar", (run(s, "3 w")))
    assert.are.equal("open 開発ターミナル foo|.bar", (run(s, "4 w")))
    assert.are.equal("ope|n 開発ターミナル foo.bar", (run(s, "e")))
    assert.are.equal("open 開|発ターミナル foo.bar", (run(s, "e e")))
    assert.are.equal("open 開発ターミナル foo.ba|r", (run(s, "9 w")))
    assert.are.equal("open 開発|ターミナル foo.bar", (run("open 開発ターミナル| foo.bar", "b")))
    assert.are.equal("|open 開発ターミナル foo.bar", (run("open 開発ターミナル| foo.bar", "3 b")))
  end)

  it("moves by WORD with W B E over punctuation and kana alike", function()
    local s = "|foo.bar 開発ターミナル x"
    assert.are.equal("foo.bar |開発ターミナル x", (run(s, "W")))
    assert.are.equal("foo.ba|r 開発ターミナル x", (run(s, "E")))
    assert.are.equal("foo.bar 開発ターミナ|ル x", (run(s, "E E")))
    assert.are.equal("foo.bar |開発ターミナル x", (run("foo.bar 開発ターミナル |x", "B")))
  end)

  it("moves to 0 ^ $", function()
    assert.are.equal("|  ab cd", (run("  ab c|d", "0")))
    assert.are.equal("  |ab cd", (run("  ab c|d", "^")))
    assert.are.equal("  ab c|d", (run("|  ab cd", "$")))
  end)

  it("finds chars with f F t T, counts, ; and ,", function()
    local s = "|a-b-c-ど-e"
    assert.are.equal("a|-b-c-ど-e", (run(s, "f -")))
    assert.are.equal("a-b-c|-ど-e", (run(s, "3 f -")))
    assert.are.equal("a-b-c-|ど-e", (run(s, "f ど")))
    assert.are.equal("|a-b-c-ど-e", (run(s, "f z")))
    assert.are.equal("|a-b-c-ど-e", (run(s, "t -")))
    assert.are.equal("a-b-|c-ど-e", (run(s, "t - ; ;")))
    assert.are.equal("a-b|-c-ど-e", (run(s, "f - ; ; ,")))
    assert.are.equal("a-b-c-ど|-e", (run("a-b-c-ど-|e", "F -")))
    assert.are.equal("a-b-c-ど-|e", (run("a-b-c-ど-|e", "T -")))
    assert.are.equal("a-b-c-|ど-e", (run("a-b-c-ど-|e", "2 T -")))
    assert.are.equal("a| b", (run("|a b", "f space")))
  end)

  it("deletes with x X D and d{motion}, into the register as a cut", function()
    local out, h = run("ab|cd", "x")
    assert.are.equal("ab|d", out)
    assert.are.same({ { "c", "cut" } }, h.yanks)
    assert.are.equal("a|cd", (run("ab|cd", "X")))
    assert.are.equal("a|b", (run("ab|cd", "3 x")))
    assert.are.equal("|a", (run("a|bcd", "D")))
    assert.are.equal("foo |baz", (run("foo |bar baz", "d w")))
    assert.are.equal("|baz", (run("|foo bar baz", "2 d w")))
    assert.are.equal("foo | baz", (run("foo |bar baz", "d e")))
    assert.are.equal("|bar baz", (run("foo |bar baz", "d b")))
    assert.are.equal("a-|d", (run("a-|b-c-d", "d t d")))
    assert.are.equal("a|-", (run("a-|b-c-d", "d $")))
    assert.are.equal("|", (run("a-b|-c", "d d")))
    assert.are.equal("開|ターミナル", (run("開|発ターミナル", "d w")))
  end)

  it("deletes the iw / aw objects", function()
    assert.are.equal("foo | baz", (run("foo b|ar baz", "d i w")))
    assert.are.equal("foo |baz", (run("foo b|ar baz", "d a w")))
    assert.are.equal("fo|o", (run("foo b|ar", "d a w")))
    assert.are.equal("開|発", (run("開発 ター|ミナル", "d a w")))
    assert.are.equal("|baz", (run("f|oo bar baz", "2 d a w")))
  end)

  it("changes with c, C, s, S and leaves for editing at the change", function()
    local out, h = run("foo b|ar baz", "c w")
    assert.are.equal("foo b| baz", out)
    assert.are.equal("insert", h.mode)
    assert.are.equal("foo b|", (run("foo b|ar", "C")))
    assert.are.equal("foo |x", (run("foo |arx", "2 s")))
    assert.are.equal("|", (run("foo b|ar", "S")))
    assert.are.equal("foo b| baz", (run("foo b|ar baz", "c e")))
    assert.are.equal("| baz", (run("|foo bar baz", "2 c w")))
    assert.are.equal("|", (run("foo |bar", "c c")))
  end)

  it("yanks without moving the text and puts with p / P", function()
    local out, h = run("foo |bar", "y w")
    assert.are.equal("foo |bar", out)
    assert.are.same({ { "bar", "yank" } }, h.yanks)
    assert.are.equal("foo |bar", (run("foo b|ar", "y b")))
    assert.are.equal("ab|Xc", (run("a|bc", "p", "X")))
    assert.are.equal("a|Xbc", (run("a|bc", "P", "X")))
    assert.are.equal("abXYXYX|Yc", (run("a|bc", "3 p", "XY")))
    assert.are.equal("a|b", (run("|", "p", "ab")))
    local h2 = editor("|foo bar")
    h2.run("y w")
    assert.are.equal("foo foo| bar", h2.run("w", "P"))
  end)

  it("replaces with r and toggles case with ~", function()
    assert.are.equal("a|Xc", (run("a|bc", "r X")))
    assert.are.equal("aX|X", (run("a|bc", "2 r X")))
    assert.are.equal("a|bc", (run("a|bc", "5 r X")))
    assert.are.equal("aBC|d", (run("a|bcd", "2 ~")))
    assert.are.equal("か|な", (run("|かな", "~")))
  end)

  it("undoes with u, counts included", function()
    local h = editor("foo |bar baz")
    h.run("d w")
    h.run("x")
    assert.are.equal("foo |az", show(h.line))
    assert.are.equal("foo |baz", h.run("u"))
    assert.are.equal("foo |bar baz", h.run("u"))
    local h2 = editor("ab|cd")
    h2.run("x", "x")
    assert.are.equal("ab|cd", h2.run("2 u"))
  end)

  it("repeats the last change with ., a new count replacing the old", function()
    local h = editor("|a b c d e")
    h.run("d w")
    assert.are.equal("|c d e", h.run("."))
    assert.are.equal("|e", h.run("2 ."))
    local h2 = editor("|abcdef")
    h2.run("2 x")
    h2.run("l")
    assert.are.equal("c|f", h2.run("."))
  end)

  it("repeats a change with the text typed after it", function()
    local h = editor("|foo foo foo")
    h.run("c w")
    assert.are.equal("ba|r foo foo", h.back("bar| foo foo"))
    h.run("w")
    assert.are.equal("bar ba|r foo", h.run("."))
    assert.are.equal("bar |foo foo", h.run("u"))
  end)

  it("makes what was typed after i / a / I / A one undo step", function()
    local h = editor("a|c")
    h.run("i")
    assert.are.equal("insert", h.mode)
    assert.are.equal("a|c", show(h.line))
    assert.are.equal("a|bc", h.back("ab|c"))
    assert.are.equal("a|c", h.run("u"))
    assert.are.equal("ab|c", (run("a|bc", "a")))
    assert.are.equal("  |ab", (run("  a|b", "I")))
    assert.are.equal("ab|", (run("|ab", "A")))
  end)

  it("accepts on Return and cancels on Escape; Escape drops a pending operator", function()
    local _, h = run("a|b", "Return")
    assert.is_true(h.accepted)
    local h2 = editor("a|b")
    assert.are.equal("|a", h2.run("d", "Escape", "x"))
    assert.is_nil(h2.cancelled)
    h2.run("Escape")
    assert.is_true(h2.cancelled)
  end)

  it("leaves an empty line alone", function()
    for _, k in ipairs({ "x", "d w", "d i w", "~", "r a", "w", "$", "D" }) do
      assert.are.equal("|", (run("|", k)))
    end
  end)
end)
