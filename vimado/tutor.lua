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
-- text typed into the palette or the pick list after the step's keys, then
-- Enter (make test-integration-tutor types it; par counts only the keys)
local function input(st, text) st.input = text; return st end
-- goal predicates over tutor.view
local function prop(title, k, v)
  return function(view)
    local p = view.props[title]
    return p ~= nil and (p[k] or false) == v
  end
end
-- lines in paragraphs: groups[i] is line i's paragraph number
local function inks(groups)
  return function(view)
    for i = 1, #groups do
      for j = i + 1, #groups do
        if (groups[i] == groups[j]) ~= (view.inks[i] == view.inks[j]) then return false end
      end
    end
    return true
  end
end
-- the lines `at` and no other in one fold, closed or open; folded({}): none
local function folded(at, closed)
  return function(view)
    local want = {}
    for _, i in ipairs(at) do want[i] = true end
    local id
    for i = 1, #view.lines do
      local f = view.folds[i]
      if want[i] then
        if not f or f.closed ~= closed or (id and f.id ~= id) then return false end
        id = f.id
      elseif f then
        return false
      end
    end
    return true
  end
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
      step("After a line cut the cursor sits on the line that moved up into its place, as in vim. "
        .. "`p` puts the cut line back as a new line below the cursor's: put sat under on mat.",
        { lines = { { "a", "bad", "cat" }, { "on", "mat" }, { "sat" } } }, 1, { "p" },
        { { "operate", "put" } }),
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
  {
    id = "visual", title = "6 · visual mode",
    setup = { { "one", "two", "three", "four" }, { "five" }, { "six", "seven" } }, cursor = "one",
    steps = {
      step("`v` starts a selection at the cursor; motions grow it, an operator acts on it. "
        .. "Go to two, select two and three with `vl`, cut them with `d`.",
        { lines = { { "one", "four" }, { "five" }, { "six", "seven" } } }, 4, { "l", "v", "l", "d" },
        { { "motion", "l" }, { "visual", "v" }, { "motion", "l" }, { "operate", "cut" } }, { "`l`, `v`, `l`, `d`" }),
      step("`u` undoes it. Bring two and three back.",
        { lines = { { "one", "two", "three", "four" }, { "five" }, { "six", "seven" } } }, 1, { "u" }, { { "undo" } }),
      step("`V` selects whole lines. From the first line, cut it and the next with `Vjd`.",
        { lines = { { "six", "seven" } } }, 5, { "g", "g", "V", "j", "d" },
        { { "motion", "gg" }, { "visual", "V" }, { "motion", "j" }, { "operate", "cut" } }, { "`gg`, then `Vjd`" }),
      step("A put brings lines back as lines. Put them below six seven with `p`.",
        { lines = { { "six", "seven" }, { "one", "two", "three", "four" }, { "five" } } }, 1, { "p" },
        { { "operate", "put" } }),
    },
  },
  {
    id = "find", title = "7 · finding and searching",
    -- f, * and # go by class: each word has its own
    setup = { { "ant", "bee", "cat", "dog", "emu" }, { "fox", "gnu" } }, cursor = "ant",
    classes = { ant = "Insect", bee = "Insect", cat = "Mammal", dog = "Mammal", emu = "Bird", fox = "Mammal",
                gnu = "Mammal" },
    steps = {
      step("`f{c}` goes to the next word on the line whose class starts with c (the gutter shows "
        .. "class initials: ant is an Insect, cat a Mammal). Go to cat with `fm`.", at("cat"), 2, { "f", "m" },
        mo("f")),
      step("`;` repeats the find. Go to dog.", at("dog"), 1, { ";" }, mo("f")),
      step("`,` repeats it backwards. Back to cat.", at("cat"), 1, { "," }, mo("F")),
      step("`*` goes to the next word of the cursor's class, across lines; `#` back. Go to fox.",
        at("fox"), 2, { "*", "*" }, mo("*", "*"), { "`*` twice" }),
      input(step("`/` searches the windows in the palette: type a name, then Enter. Search for emu.",
        at("emu"), 1, { "/" }, { { "search" } }), "emu"),
    },
  },
  {
    id = "marks", title = "8 · marks and the jumplist",
    setup = { { "home", "desk" }, { "mail" }, { "web", "code" } }, cursor = "home",
    steps = {
      step("`m{a}` marks the word under the cursor with a letter; its title bar shows it. "
        .. "Go to desk and mark it a.", { test = prop("desk", "mark", "a") }, 3, { "l", "m", "a" },
        { { "motion", "l" }, { "mark_set", "a" } }, { "`l`, then `ma`" }),
      step("`G` goes to the last line, onto the word focused last there. Go there.", at("code"), 1, { "G" }, mo("G")),
      step("`'{a}` jumps to the word marked a, from anywhere.", at("desk"), 2, { "'", "a" }, { { "mark_jump", "a" } }),
      step("`''` jumps back to where you were before the jump.", at("code"), 2, { "'", "'" },
        { { "jump_previous" } }),
      step("Jumps (`G`, `gg`, marks, `*`, searches) go on a jumplist: `^O` goes back along it, `^I` "
        .. "forward. Go back to desk with `^O`.", at("desk"), 1, { "Control+o" }, { { "jump_back" } }),
    },
  },
  {
    id = "window", title = "9 · the ^W keys",
    setup = { { "left", "top", "bottom" } }, cursor = "left",
    steps = {
      step("`^W` + `h j k l` moves the focus by direction, as between vim's windows. "
        .. "Go to top, right of left.", at("top"), 2, { "Control+w", "l" }, { { "focus", "right" } }),
      step("Go down to bottom.", at("bottom"), 2, { "Control+w", "j" }, { { "focus", "down" } }),
      step("`^W Enter` swaps the cursor's word with the master, the line's first.",
        { lines = { { "bottom", "top", "left" } } }, 2, { "Control+w", "Return" }, { { "swap_master" } }),
      step("`^W x` swaps it with the next word.",
        { lines = { { "top", "bottom", "left" } } }, 2, { "Control+w", "x" }, { { "swap_idx" } }),
      step("`^W o` maximizes the word; again restores it. Maximize bottom.",
        { test = prop("bottom", "maximized", true) }, 2, { "Control+w", "o" }, { { "maximize" } }),
    },
  },
  {
    id = "tags", title = "10 · lines: send, join, move",
    setup = { { "red", "blue" }, { "green" }, { "gold" } }, cursor = "red",
    steps = {
      step("`>{n}` sends the word under the cursor to line n, as its first word. Send red to line 2.",
        { lines = { { "blue" }, { "red", "green" }, { "gold" } } }, 2, { ">", "2" }, { { "move_to_tag" } }),
      step("`J` joins the next line onto the cursor's.",
        { lines = { { "blue", "red", "green" }, { "gold" } } }, 1, { "J" }, { { "operate", "join" } }),
      step("`>o` sends the word to a new line below its own. Send blue down.",
        { lines = { { "red", "green" }, { "blue" }, { "gold" } } }, 2, { ">", "o" }, { { "send_new_line" } }),
      step("`t i j` moves the cursor's line down, `t i k` up. Move blue's line below gold.",
        { lines = { { "red", "green" }, { "gold" }, { "blue" } } }, 3, { "t", "i", "j" }, { { "line_move", "down" } }),
    },
  },
  {
    id = "paragraphs", title = "11 · paragraphs",
    setup = { { "one" }, { "two" }, { "three" }, { "four" } }, cursor = "one",
    steps = {
      step("Runs of lines in one ink are paragraphs (the gutter's colour). `t p` starts a paragraph at "
        .. "the cursor's line. Go to three and start one there.",
        { test = inks({ 1, 1, 2, 2 }) }, 4, { "j", "j", "t", "p" },
        { { "motion", "j" }, { "motion", "j" }, { "paragraph_toggle" } }, { "`jj`, then `tp`" }),
      step("`t a{ink}` inks the cursor's paragraph: `r g y b m c`. Make it green.",
        { test = function(v) return v.inks[3] == "green" and v.inks[4] == "green" end }, 3, { "t", "a", "g" },
        { { "paragraph_ink", "green" } }),
      step("`}` goes to the paragraph's last line. Go to four.", at("four"), 1, { "}" }, mo("}")),
      step("`{` goes to its first line, then to the previous paragraph's. Go to one.", at("one"), 2,
        { "{", "{" }, mo("{", "{"), { "`{` twice" }),
    },
  },
  {
    id = "folds", title = "12 · folds",
    setup = { { "one" }, { "two" }, { "three" }, { "four" }, { "five" } }, cursor = "one",
    steps = {
      step("`t z f{motion}` folds the lines a motion covers, closed: they show as one line. "
        .. "Fold one and two with `tzfj`.", { test = folded({ 1, 2 }, true) }, 4, { "t", "z", "f", "j" },
        { { "fold_range" } }),
      step("`j` steps over a closed fold. Go to three.", at("three"), 1, { "j" }, mo("j")),
      step("`t z o` opens the fold under the cursor, `t z c` closes it. Go back up and open it.",
        { test = folded({ 1, 2 }, false) }, 4, { "k", "t", "z", "o" },
        { { "motion", "k" }, { "fold", "open" } }, { "`k`, then `tzo`" }),
      step("`t z E` deletes every fold; the lines stay.", { test = folded({}) }, 3, { "t", "z", "E" },
        { { "fold_erase" } }),
      input(step("`:g/{pattern}/fold` folds the lines whose windows match. In the palette (`:`), fold "
        .. "every line with an f: `g/f/fold`, Enter.", { test = folded({ 4, 5 }, true) }, 1, { ":" },
        { { "palette" } }), "g/f/fold"),
    },
  },
  {
    id = "client", title = "13 · client mode",
    setup = { { "one", "two" } }, cursor = "one",
    steps = {
      step("`z` enters client mode, for the window under the cursor; Escape leaves it. `f` floats it.",
        { test = prop("one", "floating", true) }, 2, { "z", "f" }, { { "client_mode" }, { "float" } }),
      step("`t` keeps it on top.", { test = prop("one", "ontop", true) }, 1, { "t" }, { { "toggle", "ontop" } }),
      step("`f` again tiles it.", { test = prop("one", "floating", false) }, 1, { "f" }, { { "float" } }),
      step("`n` minimizes it: it leaves the line.", { lines = { { "two" } } }, 1, { "n" }, { { "minimize" } }),
    },
  },
  {
    id = "palette", title = "14 · the palette",
    setup = { { "one" }, { "two" }, { "three" } }, cursor = "one",
    steps = {
      input(step("`:` opens the palette, with ex commands: `m{n}` moves the cursor's line after line n. "
        .. "Go to three and move it to the top with `m0`.",
        { lines = { { "three" }, { "one" }, { "two" } } }, 2, { "G", ":" }, { { "motion", "G" }, { "palette" } }),
        "m0"),
      input(step("`g/{pattern}/d` cuts every line whose window matches. Cut the lines with an o: `g/o/d`.",
        { lines = { { "three" } } }, 1, { ":" }, { { "palette" } }), "g/o/d"),
      input(step("`lua {chunk}` runs Lua in vimado (`= {expr}` shows a value). Keep three on top: "
        .. "`lua client.focus.ontop = true`.", { test = prop("three", "ontop", true) }, 1, { ":" },
        { { "palette" } }), "lua client.focus.ontop = true"),
    },
  },
  {
    id = "vanilla", title = "15 · coming from vanilla awesome",
    -- insert mode throughout: the keys are globals, mod + the normal key
    setup = { { "one", "two" }, { "three" } }, cursor = "one", insert = true,
    steps = {
      step("No `mod+;` here: every normal key has a global, mod + the key. Vanilla's `mod+j` focuses "
        .. "the next window; vimado's goes down a line. Go to three.", at("three"), 1, { "mod+j" }, mo("j")),
      step("`mod+k` goes up a line.", at("one"), 1, { "mod+k" }, mo("k")),
      step("Vanilla's `mod+l` widens the master; vimado's goes to the next word. Go to two.", at("two"), 1,
        { "mod+l" }, mo("l")),
      step("Vanilla's `mod+shift+j` swaps windows; vimado's is `J`, join. Go to one and join three's line on.",
        { lines = { { "one", "two", "three" } } }, 2, { "mod+h", "mod+Shift+j" },
        { { "motion", "h" }, { "operate", "join" } }),
      step("Vanilla's `mod+u` jumps to an urgent window; vimado's undoes. Undo the join.",
        { lines = { { "one", "two" }, { "three" } } }, 1, { "mod+u" }, { { "undo" } }),
      step("Vanilla's `mod+x` is a Lua prompt; vimado's cuts the window (it hides, never closes). Cut one.",
        { lines = { { "two" }, { "three" } } }, 1, { "mod+x" }, { { "operate", "cut" } }),
      step("Vanilla's `mod+p` is the menubar; vimado's puts. Put one back after two.",
        { lines = { { "two", "one" }, { "three" } } }, 1, { "mod+p" }, { { "operate", "put" } }),
      step("Vanilla's `mod+shift+j` swap is `mod+w x` here (`mod+w` is `^W`). Swap one with two.",
        { lines = { { "one", "two" }, { "three" } } }, 2, { "mod+w", "x" }, { { "swap_idx" } }),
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

-- does Xephyr hold the host's keyboard? From its window title, which says what
-- Ctrl+Shift would do next: true, false, or nil (no such title)
function M.grabbed(title)
  if title:find("ctrl+shift releases", 1, true) then return true end
  if title:find("ctrl+shift grabs", 1, true) then return false end
end

-- the host WM's own key grabs win until Xephyr holds the keyboard, so a
-- lesson's keys could act on the user's real windows. grab: M.grabbed's last
-- answer (nil: can't tell); heard: did a key reach the lesson? held: was the
-- grab ever held? -> ask for the grab, hold the step back. Where it never was, a
-- key that came through shows the step: that host may not give the grab at all
function M.gate(grab, heard, held)
  return grab ~= true, grab == false and (held or not heard)
end

-- must the mode key come before the step's keys? While no mode runs they type
-- into the lesson's window. mode: vimado.modes.info().mode or nil; palette: is
-- it open (it has the keys then). A lesson in insert mode needs no mode
function M.mode_first(lesson, state, mode, palette)
  return state == "step" and not lesson.insert and mode == nil and not palette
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
