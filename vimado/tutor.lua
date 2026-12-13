-- vimado/tutor.lua — vimado tutor (#271, ADR 0018): vimtutor for the desktop.
-- Lessons are data: a setup of lines of word titles (one xterm per word) and
-- steps, each a goal over the document (vimado/document.lua) compared by
-- window title, never by id. Pure; vimado/tutorrun.lua runs a lesson in a
-- nested vimado (bin/vimado-tutor).
--
-- lesson = { id, title, setup = { { "the", "fox" }, { "jumps" } }, cursor = "the", steps = { step, ... } }
-- step   = { text, goal = { lines = { {titles}, ... }?, cursor = title? }, par, hints = { ... },
--            solution = { keynames }, calls = { { "motion", "l" }, ... } }
-- Steps chain: each starts where the previous goal left. A goal without
-- `lines` keeps the last lines a setup or step named, so a motion step also
-- fails when the words were moved. In goal lines "*" is any window that isn't
-- a lesson word (an app the user opened). Empty lines and hidden words (cut
-- into a register) don't count: vimado deletes an empty line, deferred.
-- `solution` and `calls` are for spec/tutor_spec.lua: the keys must reach the
-- actions named, through the live normal keytable, so a rebinding fails the
-- build instead of the tutor teaching a stale key.
local M = {}

local function step(text, goal, par, solution, calls, hints)
  return { text = text, goal = goal, par = par, solution = solution, calls = calls, hints = hints or {} }
end
local function at(word) return { cursor = word } end
local function mo(...)
  local out = {}
  for i, k in ipairs({ ... }) do out[i] = { "motion", k } end
  return out
end

M.LESSONS = {
  {
    id = "words", title = "1 · moving between words",
    setup = { { "the", "quick", "brown", "fox" }, { "jumps", "over" } }, cursor = "the",
    steps = {
      step("Each window is a word, each line (tag) a line of text. `l` moves to the next word, "
        .. "`h` to the previous one. Go to brown.", at("brown"), 2, { "l", "l" }, mo("l", "l"),
        { "`l` twice" }),
      step("`h` goes back one word. Go to quick.", at("quick"), 1, { "h" }, mo("h")),
      step("`$` jumps to the last word of the line. Go to fox.", at("fox"), 1, { "$" }, mo("$")),
      step("`0` jumps to the first word of the line. Go to the.", at("the"), 1, { "0" }, mo("0")),
      step("`e` goes to the end of the line. Go to fox.", at("fox"), 1, { "e" }, mo("e")),
      step("`w` goes to the next word, across lines. Go to jumps.", at("jumps"), 1, { "w" }, mo("w")),
      step("`b` goes to the previous word, across lines. Back to fox.", at("fox"), 1, { "b" }, mo("b")),
      step("At a line's end, `e` goes on to the next line's end. Go to over.", at("over"), 1, { "e" }, mo("e")),
    },
  },
  {
    id = "lines", title = "2 · moving between lines",
    setup = { { "one" }, { "two" }, { "three" }, { "four" }, { "five" } }, cursor = "one",
    steps = {
      step("Each line is a tag. `j` moves down a line, `k` up. Go to two.", at("two"), 1, { "j" }, mo("j")),
      step("Go down to four.", at("four"), 2, { "j", "j" }, mo("j", "j"), { "`j` twice" }),
      step("`k` goes up a line. Go to three.", at("three"), 1, { "k" }, mo("k")),
      step("`G` goes to the last line. Go to five.", at("five"), 1, { "G" }, mo("G")),
      step("`gg` goes to the first line. Go to one.", at("one"), 2, { "g", "g" }, mo("gg")),
      step("A number before `G` goes to that line: `3G`. Go to three.", at("three"), 2, { "3", "G" }, mo("G"),
        { "type 3, then G" }),
    },
  },
  {
    id = "apps", title = "3 · opening apps",
    setup = { { "left", "right" } }, cursor = "left",
    steps = {
      step("`a` launches an app after the cursor; pick any one in the list (xterm will do). "
        .. "It leaves normal mode: come back with the mode key. Open an app between left and right.",
        { lines = { { "left", "*", "right" } } }, 1, { "a" }, { { "insert", "a" } }),
      step("`A` launches at the end of the line. Open one after right.",
        { lines = { { "left", "*", "right", "*" } } }, 1, { "A" }, { { "insert", "A" } }),
      step("`I` launches as the line's master, its first word. Open one before left.",
        { lines = { { "*", "left", "*", "right", "*" } } }, 1, { "I" }, { { "insert", "I" } }),
      step("`o` launches onto a new line below. Open one there.",
        { lines = { { "*", "left", "*", "right", "*" }, { "*" } } }, 1, { "o" }, { { "insert", "o" } }),
      step("`O` launches onto a new line above the cursor's. Open one above the new line.",
        { lines = { { "*", "left", "*", "right", "*" }, { "*" }, { "*" } } }, 1, { "O" }, { { "insert", "O" } }),
    },
  },
  {
    id = "operators", title = "4 · operators: cut, copy, put",
    setup = { { "a", "bad", "cat" }, { "sat" }, { "on", "mat" } }, cursor = "a",
    steps = {
      step("`x` cuts the word under the cursor: it hides in a register, never closed. "
        .. "Go to bad and cut it.", { lines = { { "a", "cat" }, { "sat" }, { "on", "mat" } } }, 2,
        { "l", "x" }, { { "motion", "l" }, { "operate", "cut" } }, { "`l`, then `x`" }),
      step("`p` puts after the cursor, `P` before it. Put bad back between a and cat.",
        { lines = { { "a", "bad", "cat" }, { "sat" }, { "on", "mat" } } }, 1, { "P" }, { { "operate", "put" } },
        { "the cursor is on cat: `P`", "on a: `p`" }),
      step("`dd` cuts the whole line. Go down to sat and cut its line.",
        { lines = { { "a", "bad", "cat" }, { "on", "mat" } } }, 3, { "j", "d", "d" },
        { { "motion", "j" }, { "operate", "cut" } }, { "`j`, then `dd`" }),
      step("After a line cut, `p` puts it back as a new line below the cursor's line. The cursor went up "
        .. "to the line above the cut: go down to on mat and put sat under it.",
        { lines = { { "a", "bad", "cat" }, { "on", "mat" }, { "sat" } } }, 2, { "j", "p" },
        { { "motion", "j" }, { "operate", "put" } }, { "`j`, then `p`" }),
      step("`yy` copies a line; a put shows the same windows on a second line. Copy sat's line "
        .. "and put the copy above it with `P`.",
        { lines = { { "a", "bad", "cat" }, { "on", "mat" }, { "sat" }, { "sat" } } }, 3, { "y", "y", "P" },
        { { "operate", "yank" }, { "operate", "put" } }),
      step("`c` changes: it cuts, then launches an app into the gap. Go to bad (`gg` lands on the line's "
        .. "last focused word: then `0`, `l`) and change it with `ciw` (pick any app).",
        { lines = { { "a", "*", "cat" }, { "on", "mat" }, { "sat" }, { "sat" } } }, 7,
        { "g", "g", "0", "l", "c", "i", "w" },
        { { "motion", "gg" }, { "motion", "0" }, { "motion", "l" }, { "operate", "change" } }),
    },
  },
  {
    id = "counts", title = "5 · counts, repeat and undo",
    setup = { { "one", "two", "three", "four", "five", "six" } }, cursor = "one",
    steps = {
      step("A count repeats a motion: `3l` moves three words. Go to four.", at("four"), 2, { "3", "l" },
        mo("l"), { "type 3, then l" }),
      step("Counts work on operators too: `2x` cuts two words. Cut four and five.",
        { lines = { { "one", "two", "three", "six" } } }, 2, { "2", "x" }, { { "operate", "cut" } }),
      step("`u` undoes the last change. Bring four and five back.",
        { lines = { { "one", "two", "three", "four", "five", "six" } } }, 1, { "u" }, { { "undo" } }),
      step("`.` repeats the last change. Go to the first word, cut it with `x`, then cut the next one with `.`.",
        { lines = { { "three", "four", "five", "six" } } }, 3, { "0", "x", "." },
        { { "motion", "0" }, { "operate", "cut" }, { "repeat_change" } }),
      step("A count works on `u` too: `2u` undoes the last two changes. Bring one and two back.",
        { lines = { { "one", "two", "three", "four", "five", "six" } } }, 2, { "2", "u" }, { { "undo" }, { "undo" } }),
    },
  },
}

-- lesson id or 1-based number (string) -> lesson, index; nil when unknown
function M.find(id)
  local n = tonumber(id)
  if n and M.LESSONS[n] then return M.LESSONS[n], n end
  for i, l in ipairs(M.LESSONS) do
    if l.id == id then return l, i end
  end
  return nil
end

-- every lesson word, as a set
function M.words(lesson)
  local set = {}
  for _, line in ipairs(lesson.setup) do
    for _, w in ipairs(line) do set[w] = true end
  end
  return set
end

-- the lines step i must keep: its own, else the last a step before it (or the setup) named
function M.expected(lesson, i)
  for j = i, 1, -1 do
    local g = lesson.steps[j].goal
    if g.lines then return g.lines end
  end
  return lesson.setup
end

-- a vimado/document snapshot -> { lines = { {titles} } (empty lines and hidden
-- words dropped), cursor = title or nil, inks = { ink }, folds = { { id, closed } | false }
-- (both per kept line), props = { title = { floating, ... } } }; props: the
-- runner's client state by window id (tutorrun), the document has none
function M.view(doc, cur, props)
  local lines, cursor, inks, folds, by_title = {}, nil, {}, {}, {}
  for i, line in ipairs(doc.lines) do
    local titles = {}
    for _, w in ipairs(line.words) do
      if not (w.hidden or w.sticky) then
        titles[#titles + 1] = w.name or ""
        if cur and i == cur.line and w.id == cur.word then cursor = w.name end
      end
      if props and props[w.id] and w.name then by_title[w.name] = props[w.id] end
    end
    if #titles > 0 then
      lines[#lines + 1] = titles
      inks[#lines] = line.ink or false
      folds[#lines] = line.fold and { id = line.fold, closed = line.closed and true or false } or false
    end
  end
  return { lines = lines, cursor = cursor, inks = inks, folds = folds, props = by_title }
end

local function same_lines(want, got, words)
  local w = {}
  for _, l in ipairs(want) do if #l > 0 then w[#w + 1] = l end end
  if #w ~= #got then return false end
  for i, line in ipairs(w) do
    if #line ~= #got[i] then return false end
    for j, title in ipairs(line) do
      local g = got[i][j]
      if title == "*" then
        if words[g] then return false end
      elseif title ~= g then
        return false
      end
    end
  end
  return true
end

-- is step i of lesson met by view v?
function M.check(lesson, i, v)
  local goal = lesson.steps[i].goal
  if not same_lines(M.expected(lesson, i), v.lines, M.words(lesson)) then return false end
  if goal.test and not goal.test(v) then return false end
  return goal.cursor == nil or goal.cursor == v.cursor
end

local function count(v)
  local n = 0
  for _, l in ipairs(v.lines) do n = n + #l end
  return n
end

local function where(v, title)
  for i, l in ipairs(v.lines) do
    for _, t in ipairs(l) do if t == title then return i end end
  end
end

local function key(v)
  local out = {}
  for i, l in ipairs(v.lines) do out[i] = table.concat(l, " ") end
  return table.concat(out, "\n")
end

-- what changed from view a to view b, as a hint, or nil when only the cursor
-- moved (or nothing did); words: the lesson's (M.words), told from new windows
function M.explain(a, b, words)
  if key(a) == key(b) then return nil end
  local na, nb = #a.lines, #b.lines
  local wa, wb = count(a), count(b)
  local gone, came = {}, {}
  for _, l in ipairs(a.lines) do for _, t in ipairs(l) do if not where(b, t) then gone[#gone + 1] = t end end end
  for _, l in ipairs(b.lines) do for _, t in ipairs(l) do if not where(a, t) then came[#came + 1] = t end end end
  if nb < na and wb == wa then
    return ("lines were joined (%d -> %d): `u` undoes"):format(na, nb)
  end
  if #gone > 0 and wb < wa then
    return table.concat(gone, ", ") .. " was cut: `u` undoes, `p` puts it back"
  end
  if wb > wa and #came == 0 then return "a word now shows on two lines: `u` undoes" end
  words = words or {}
  for _, t in ipairs(came) do
    if words[t] then return t .. " came back: `u` undoes" end
  end
  if #came > 0 then return "a new window opened: `u` doesn't close it; `x` cuts it" end
  if nb ~= na then return ("the lines changed (%d -> %d): `u` undoes"):format(na, nb) end
  return "words moved: `u` undoes"
end

-- "done in 4 keys (par 3)"
function M.score(keys, par)
  return ("done in %d key%s (par %d)"):format(keys, keys == 1 and "" or "s", par)
end

-- the hint to show after `keys` keys on step st, or nil: from twice par on, in order
function M.hint(st, keys)
  if keys < 2 * st.par or #st.hints == 0 then return nil end
  return st.hints[math.min(#st.hints, keys - 2 * st.par + 1)]
end

-- a lesson word's xterm argv: the word in figlet's big type when figlet is
-- installed, else in a large font; class: its WM_CLASS class (lesson.classes,
-- for `f` and `*`), else XTerm's. Words are [a-z]+ (spec), safe in sh -c.
function M.argv(word, figlet, class)
  local argv = { "xterm", "-T", word }
  if class then argv[#argv + 1] = "-class"; argv[#argv + 1] = class end
  local tail = figlet and { "-e", "sh", "-c", "figlet " .. word .. "; exec sleep infinity" }
    or { "-fa", "Monospace", "-fs", "40", "-e", "sh", "-c", "printf '\\n  %s' " .. word .. "; exec sleep infinity" }
  for _, a in ipairs(tail) do argv[#argv + 1] = a end
  return argv
end

return M
