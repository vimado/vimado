-- vimado/lineedit.lua — vim's command-line editing (`:help cmdline-editing`)
-- for a one-line text field: the palette's search box (#250), #249's dmenu
-- and #251's command-line window. readline fills in where vim's key means
-- nothing in a picker (C-a, C-d, C-k, M-d). Pure: no AwesomeWM requires.
--
-- A state is { text, cursor, pending? }: `cursor` is the byte offset before
-- the caret, always on a codepoint boundary; `pending` = "register" after
-- C-r. feed() returns a new state and an action:
--   nil                    edited (or only moved)
--   "accept" / "cancel"    Enter / Escape and their ctrl keys
--   "primary"              Shift+Insert: insert() the primary selection
--   { register = name }    C-r {name}: insert() that register's text
--   "normal"               C-f: edit the line in normal mode (vimado/linenormal.lua, #251)
--   "pass"                 not an editing key (the caller's: C-n, Up, ...)
local M = {}

function M.new(text, cursor)
  text = text or ""
  return { text = text, cursor = cursor or #text }
end

-- the text as codepoints: { { at = byte start, s = bytes, cp } }. Walks
-- lead + continuation bytes; a stray byte is a char of its own, so offsets
-- stay valid on broken UTF-8.
local function chars(s)
  local out, i = {}, 1
  while i <= #s do
    local j = i + 1
    if s:byte(i) >= 0xC0 then
      while j <= #s and j - i < 4 and s:byte(j) >= 0x80 and s:byte(j) < 0xC0 do j = j + 1 end
    end
    local bytes = s:sub(i, j - 1)
    local ok, cp = pcall(utf8.codepoint, bytes)
    out[#out + 1] = { at = i, s = bytes, cp = ok and cp or s:byte(i) }
    i = j
  end
  return out
end

-- a codepoint's word class, after vim's utf_class() over the default
-- iskeyword (@,48-57,_,192-255): 0 blank, 1 punctuation, 2 a keyword char;
-- emoji, hiragana, katakana and CJK ideographs are words of their own, so a
-- motion stops between 開発 and ターミナル as vim's `w` does.
local CLASSES = {
  { 0x2000, 0x206f, 1 }, { 0x2190, 0x2bff, 1 },     -- general punctuation, arrows .. symbols
  { 0x3001, 0x303f, 1 },                             -- CJK punctuation
  { 0x3040, 0x309f, 0x3040 }, { 0x30a0, 0x30ff, 0x30a0 },
  { 0x3400, 0x4dbf, 0x4e00 }, { 0x4e00, 0x9fff, 0x4e00 }, { 0xf900, 0xfaff, 0x4e00 },
  { 0xff01, 0xff0f, 1 }, { 0xff1a, 0xff20, 1 }, { 0xff3b, 0xff40, 1 }, { 0xff5b, 0xff65, 1 },
  { 0x1f000, 0x1faff, 3 },                           -- emoji
}

function M.class(cp)
  if cp == 0x20 or cp == 0x09 or cp == 0xa0 or cp == 0x3000 then return 0 end
  if cp < 0x100 then
    local c = string.char(cp)
    return (c:match("[%w_]") or cp >= 192) and 2 or 1
  end
  for _, r in ipairs(CLASSES) do
    if cp >= r[1] and cp <= r[2] then return r[3] end
  end
  return 2
end

-- the char index (chars before the caret) of byte offset `cursor`
local function index(cs, cursor)
  for k, c in ipairs(cs) do
    if c.at > cursor then return k - 1 end
  end
  return #cs
end

local function offset(cs, k)
  return k < #cs and cs[k + 1].at - 1 or (cs[#cs] and cs[#cs].at + #cs[#cs].s - 1 or 0)
end

-- word motions over char indices; cls[k] is char k's class
local function word_left(cls, k)
  while k > 0 and cls[k] == 0 do k = k - 1 end
  local c = cls[k]
  while k > 0 and cls[k] == c do k = k - 1 end
  return k
end

-- vim c_S-Right: the start of the next word (the end of the line after the last)
local function word_right(cls, k)
  local c = cls[k + 1]
  if c and c ~= 0 then
    while cls[k + 1] == c do k = k + 1 end
  end
  while cls[k + 1] == 0 do k = k + 1 end
  return k
end

-- readline M-d: past the blanks, then to the end of that word
local function word_end(cls, k)
  while cls[k + 1] == 0 do k = k + 1 end
  local c = cls[k + 1]
  while c and cls[k + 1] == c do k = k + 1 end
  return k
end

-- the state with chars a+1 .. b removed (or the caret moved to a)
local function cut(st, cs, a, b)
  local from, to = offset(cs, a), offset(cs, b)
  return M.new(st.text:sub(1, from) .. st.text:sub(to + 1), from)
end

-- `s` typed or pasted at the caret; control chars (a pasted newline) become
-- spaces: the field is one line
function M.insert(st, s)
  s = (s or ""):gsub("[%c]+", " ")
  return M.new(st.text:sub(1, st.cursor) .. s .. st.text:sub(st.cursor + 1), st.cursor + #s)
end

-- vimado/linenormal.lua walks the same codepoints
M.chars, M.index, M.offset = chars, index, offset

local function flags(mods)
  local f = {}
  for _, m in ipairs(mods or {}) do f[m] = true end
  return f.Control, f.Shift, f.Mod1
end

-- whether this key accepts the line (the caller's kill confirmation lets
-- Enter through but backs out on anything else)
function M.accepts(mods, key)
  local ctrl = flags(mods)
  return key == "Return" or key == "KP_Enter" or (ctrl and (key == "j" or key == "m")) or false
end

local function cancels(ctrl, key)
  return key == "Escape" or (ctrl and (key == "c" or key == "g"))
end

function M.feed(st, mods, key)
  local ctrl, shift, alt = flags(mods)
  if st.pending == "register" then
    -- C-r {name}: a one-char key names the register; anything else drops it
    local done = M.new(st.text, st.cursor)
    if not ctrl and not alt and #key > 0 and utf8.len(key) == 1 then return done, { register = key } end
    return done, nil
  end
  if M.accepts(mods, key) then return st, "accept" end
  if cancels(ctrl, key) then return st, "cancel" end
  if ctrl and key == "f" then return st, "normal" end
  if ctrl and key == "r" then return { text = st.text, cursor = st.cursor, pending = "register" }, nil end
  if shift and not ctrl and not alt and key == "Insert" then return st, "primary" end
  if key == "space" then key = " " end
  if not ctrl and not alt and #key > 0 and utf8.len(key) == 1 then return M.insert(st, key), nil end

  local cs = chars(st.text)
  local k, n = index(cs, st.cursor), #cs
  local cls = {}
  for i, c in ipairs(cs) do cls[i] = M.class(c.cp) end
  local function move(to) return M.new(st.text, offset(cs, to)), nil end

  if (ctrl and (key == "b" or key == "a")) or key == "Home" then return move(0) end
  if (ctrl and key == "e") or key == "End" then return move(n) end
  if key == "Left" then return move((shift or ctrl) and word_left(cls, k) or math.max(0, k - 1)) end
  if key == "Right" then return move((shift or ctrl) and word_right(cls, k) or math.min(n, k + 1)) end
  if alt and key == "b" then return move(word_left(cls, k)) end
  if alt and key == "f" then return move(word_right(cls, k)) end
  if key == "BackSpace" and (ctrl or alt) or (ctrl and key == "w") then
    return cut(st, cs, word_left(cls, k), k), nil
  end
  if key == "BackSpace" or (ctrl and key == "h") then return cut(st, cs, math.max(0, k - 1), k), nil end
  if key == "Delete" or (ctrl and key == "d") then return cut(st, cs, k, math.min(n, k + 1)), nil end
  if alt and key == "d" then return cut(st, cs, k, word_end(cls, k)), nil end
  if ctrl and key == "u" then return cut(st, cs, 0, k), nil end
  if ctrl and key == "k" then return cut(st, cs, k, n), nil end
  return st, "pass"
end

return M
