local utf8 = require("vimado.luacompat").utf8
local lineedit = require("vimado.lineedit")

-- "ab|c": the text with the caret at "|"
local function at(s)
  local i = s:find("|", 1, true)
  return lineedit.new(s:sub(1, i - 1) .. s:sub(i + 1), i - 1)
end
local function show(st) return st.text:sub(1, st.cursor) .. "|" .. st.text:sub(st.cursor + 1) end

local C, S, M, CS = { "Control" }, { "Shift" }, { "Mod1" }, { "Control", "Shift" }

-- feed one key to "ab|c" -> the shown result and the action
local function key(s, mods, k)
  local st, act = lineedit.feed(at(s), mods, k)
  return show(st), act
end

describe("lineedit", function()
  it("starts with the caret at the end", function()
    assert.are.equal("rename |", show(lineedit.new("rename ")))
    assert.are.equal("|", show(lineedit.new()))
  end)

  it("inserts typed chars at the caret, mid-query and on kana", function()
    assert.are.equal("abX|c", (key("ab|c", {}, "X")))
    assert.are.equal("開|発", (key("|発", {}, "開")))
    assert.are.equal("ab |c", (key("ab|c", {}, "space")))
    assert.are.equal("A|", (key("|", S, "A")))
  end)

  it("moves to the start (C-b, Home, C-a) and the end (C-e, End)", function()
    for _, k in ipairs({ { C, "b" }, { {}, "Home" }, { C, "a" } }) do
      assert.are.equal("|かなabc", (key("かな|abc", k[1], k[2])))
    end
    for _, k in ipairs({ { C, "e" }, { {}, "End" } }) do
      assert.are.equal("かなabc|", (key("か|なabc", k[1], k[2])))
    end
  end)

  it("moves by codepoint with Left / Right, clamped at the ends", function()
    assert.are.equal("か|なa", (key("かな|a", {}, "Left")))
    assert.are.equal("かな|a", (key("か|なa", {}, "Right")))
    assert.are.equal("|かな", (key("|かな", {}, "Left")))
    assert.are.equal("かな|", (key("かな|", {}, "Right")))
  end)

  it("moves by word: S-Left / M-b / C-Left back to a word's start", function()
    for _, k in ipairs({ { S, "Left" }, { M, "b" }, { C, "Left" } }) do
      assert.are.equal("foo |bar baz", (key("foo bar| baz", k[1], k[2])))
      assert.are.equal("foo |bar baz", (key("foo bar |baz", k[1], k[2])))
    end
    assert.are.equal("|foo", (key("|foo", S, "Left")))
  end)

  it("moves by word: S-Right / M-f / C-Right to the next word's start", function()
    for _, k in ipairs({ { S, "Right" }, { M, "f" }, { C, "Right" } }) do
      assert.are.equal("foo |bar", (key("f|oo bar", k[1], k[2])))
      assert.are.equal("foo bar|", (key("foo b|ar", k[1], k[2])))
    end
  end)

  it("splits words by class, as vim's utf_class: kanji, katakana, punctuation", function()
    assert.are.equal("rename 開発|ターミナル", (key("rename 開発ターミ|ナル", S, "Left")))
    assert.are.equal("rename |開発ターミナル", (key("rename 開発|ターミナル", M, "b")))
    assert.are.equal("rename 開発|ターミナル", (key("rename 開|発ターミナル", M, "f")))
    assert.are.equal("kill.|htop", (key("kill.h|top", S, "Left")))
    assert.are.equal("kill|.htop", (key("kill.|htop", S, "Left")))
    assert.are.equal("café_2|", (key("|café_2", M, "f")))
    assert.are.equal("a、|b", (key("a、b|", M, "b")))
  end)

  it("deletes the char before: BackSpace / C-h, a whole codepoint", function()
    assert.are.equal("か|a", (key("かな|a", {}, "BackSpace")))
    assert.are.equal("か|a", (key("かな|a", C, "h")))
    assert.are.equal("|a", (key("|a", {}, "BackSpace")))
  end)

  it("deletes the char under: Delete / C-d", function()
    assert.are.equal("か|a", (key("か|なa", {}, "Delete")))
    assert.are.equal("か|a", (key("か|なa", C, "d")))
    assert.are.equal("か|", (key("か|", C, "d")))
  end)

  it("deletes the word before: C-w, C-BackSpace, M-BackSpace", function()
    for _, k in ipairs({ { C, "w" }, { C, "BackSpace" }, { M, "BackSpace" } }) do
      assert.are.equal("rename |x", (key("rename 開発|x", k[1], k[2])))
      assert.are.equal("rename |", (key("rename ター  |", k[1], k[2])))
    end
  end)

  it("deletes the word after: M-d", function()
    assert.are.equal("foo |", (key("foo |  bar", M, "d")))
    assert.are.equal("rename |ターミナル", (key("rename |開発ターミナル", M, "d")))
  end)

  it("deletes to the start (C-u) and to the end (C-k)", function()
    assert.are.equal("|ナル", (key("ターミ|ナル", C, "u")))
    assert.are.equal("ターミ|", (key("ターミ|ナル", C, "k")))
  end)

  it("accepts on Enter, keypad Enter, C-j, C-m; cancels on Escape, C-c, C-g", function()
    for _, k in ipairs({ { {}, "Return" }, { {}, "KP_Enter" }, { C, "j" }, { C, "m" }, { S, "Return" } }) do
      assert.are.same({ "ab|", "accept" }, { key("ab|", k[1], k[2]) })
      assert.is_true(lineedit.accepts(k[1], k[2]))
    end
    assert.is_false(lineedit.accepts({}, "j"))
    for _, k in ipairs({ { {}, "Escape" }, { C, "c" }, { C, "g" } }) do
      assert.are.same({ "ab|", "cancel" }, { key("ab|", k[1], k[2]) })
    end
  end)

  it("C-f hands the line to normal mode, unchanged (#251)", function()
    assert.are.same({ "ab|c", "normal" }, { key("ab|c", C, "f") })
  end)

  it("C-r {reg} asks for that register; insert() puts its text at the caret", function()
    local st, act = lineedit.feed(at("a|b"), C, "r")
    assert.is_nil(act)
    assert.are.equal("register", st.pending)
    st, act = lineedit.feed(st, S, '"')
    assert.are.same({ register = '"' }, act)
    assert.is_nil(st.pending)
    assert.are.equal("aイ ン|b", show(lineedit.insert(st, "イ ン")))
    -- a key that names no register drops the C-r and is not typed
    st = lineedit.feed(at("a|"), C, "r")
    st, act = lineedit.feed(st, {}, "Escape")
    assert.are.same({ "a|", nil }, { show(st), act })
    assert.is_nil(st.pending)
  end)

  it("Shift+Insert asks for the primary selection; a pasted newline becomes a space", function()
    assert.are.same({ "a|", "primary" }, { key("a|", S, "Insert") })
    assert.are.equal("ax y|", show(lineedit.insert(at("a|"), "x\ny")))
  end)

  it("passes keys it does not edit with", function()
    for _, k in ipairs({ { C, "n" }, { C, "p" }, { {}, "Up" }, { {}, "Down" }, { {}, "Tab" }, { CS, "x" } }) do
      assert.are.same({ "a|b", "pass" }, { key("a|b", k[1], k[2]) })
    end
  end)

  it("keeps offsets valid on broken UTF-8", function()
    local st = lineedit.new("a\xffb")
    st = lineedit.feed(st, {}, "Left")
    st = lineedit.feed(st, {}, "BackSpace")
    assert.are.equal("a|b", show(st))
  end)
end)

describe("lineedit.view", function()
  -- the shown slice of "ab|c" in `cols` columns, caret marked "|", and left
  local function win(s, cols, caret, left)
    local st = at(s)
    local v = lineedit.view(st, cols, caret, left)
    return st.text:sub(v.from, st.cursor) .. "|" .. st.text:sub(st.cursor + 1, v.to), v.left
  end
  -- columns the slice takes on screen, the caret included
  local function width(st, v, caret)
    local n = caret == "bar" and 1 or 0
    for _, c in ipairs(lineedit.chars(st.text:sub(v.from, v.to))) do n = n + lineedit.width(c.cp) end
    if caret == "block" and st.cursor == #st.text then n = n + 1 end
    return n
  end

  it("measures wide chars as two columns", function()
    assert.are.equal(1, lineedit.width(("a"):byte()))
    assert.are.equal(2, lineedit.width(utf8.codepoint("あ")))
    assert.are.equal(2, lineedit.width(utf8.codepoint("ア")))
    assert.are.equal(2, lineedit.width(utf8.codepoint("開")))
    assert.are.equal(2, lineedit.width(utf8.codepoint("Ａ")))
    assert.are.equal(0, lineedit.width(0x301))
  end)

  it("shows a short line whole", function()
    assert.are.same({ "ab|c", 0 }, { win("ab|c", 10, "bar") })
    assert.are.same({ "abc|", 0 }, { win("abc|", 4, "bar") })
    assert.are.same({ "abc|", 0 }, { win("abc|", 4, "block") })
  end)

  it("scrolls left to keep the caret at the end in view", function()
    -- "abcdef" + bar = 7 columns into 4: "def|"
    assert.are.same({ "def|", 3 }, { win("abcdef|", 4, "bar") })
    -- block past the end takes a column too
    assert.are.same({ "def|", 3 }, { win("abcdef|", 4, "block") })
  end)

  it("keeps the last offset until the caret leaves the view", function()
    assert.are.same({ "de|f", 3 }, { win("abcde|f", 4, "bar", 3) })
    assert.are.same({ "|def", 3 }, { win("abc|def", 4, "bar", 3) })
    assert.are.same({ "|cde", 2 }, { win("ab|cdef", 4, "bar", 3) })
    assert.are.same({ "|abc", 0 }, { win("|abcdef", 4, "bar", 3) })
  end)

  it("pulls back when the line shrinks under the offset", function()
    assert.are.same({ "abc|", 0 }, { win("abc|", 4, "bar", 3) })
  end)

  it("never shows half a wide char", function()
    -- あいう| = 7 columns into 4: left 3 lands inside い, snaps to う
    assert.are.same({ "う|", 4 }, { win("あいう|", 4, "bar") })
    -- the right edge drops a wide char that would not fit
    assert.are.same({ "|あ", 0 }, { win("|あいう", 4, "bar") })
    -- block on a wide char takes its two columns
    assert.are.same({ "|あい", 0 }, { win("|あいう", 4, "block") })
  end)

  it("keeps the caret in view walking a long mixed line", function()
    local text = ("vimado 開発ターミナル term ") :rep(6)
    for _, caret in ipairs({ "bar", "block" }) do
      for _, cols in ipairs({ 5, 9, 20 }) do
        local st, left = lineedit.new(text), nil
        local keys = { "Home" }
        for _ = 1, 40 do keys[#keys + 1] = "Right" end
        keys[#keys + 1] = "End"
        for _ = 1, 40 do keys[#keys + 1] = "Left" end
        for _, k in ipairs(keys) do
          st = lineedit.feed(st, {}, k)
          local v = lineedit.view(st, cols, caret, left)
          left = v.left
          assert.is_true(v.from - 1 <= st.cursor and st.cursor <= v.to)
          assert.is_true(width(st, v, caret) <= cols, caret .. " " .. cols .. " " .. k)
          -- slices start and end on char boundaries
          assert.is_truthy(utf8.len(st.text:sub(v.from, v.to)))
        end
      end
    end
  end)
end)
