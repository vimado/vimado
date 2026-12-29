-- vimado/excmd.lua — vim's shell ex commands in the command palette (#709, ADR 0031):
-- ":!cmd" runs a shell line detached and toasts its output, ":term cmd" runs it in a
-- new `terminal`. Parsing, argv, $PATH and history completion, the toast's text.
-- Pure: vimado/exrun.lua spawns, scans $PATH and keeps the history file.
--
-- A shell line is only ever one argv entry: `sh -c <line>` (or `$1` of a fixed
-- script), never spliced into another command string.
local M = {}

M.SH = "/bin/sh"
-- rows the palette shows under the run row
M.MAX_HISTORY_ROWS = 5
M.MAX_PATH_ROWS = 8
-- history entries kept on disk
M.HISTORY = 200
-- lines of output a toast shows
M.TOAST_LINES = 10
-- an output line longer than this is cut (a minified file must not fill the toast)
M.LINE_CHARS = 200

local function trim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
local function words(s)
  local w = {}
  for x in s:gmatch("%S+") do w[#w + 1] = x end
  return w
end

-- query -> nil (not an ex command) or { kind = "sh" | "term", line, prefix }.
-- "!" alone is a command (vim's :! with nothing yet); "term" and "terminal" are
-- prefixes only with a space after them: bare "term" stays a search for the
-- palette's own "terminal" row. `line` is the rest, ends trimmed, control
-- characters as spaces. `prefix` + line is the entry's canonical form (history).
function M.parse(query)
  local q = (query or ""):gsub("%c", " "):gsub("^%s+", "")
  local rest = q:match("^!(.*)$")
  if rest then return { kind = "sh", line = trim(rest), prefix = "!" } end
  rest = q:match("^term%s(.*)$") or q:match("^terminal%s(.*)$")
  if rest then return { kind = "term", line = trim(rest), prefix = "term " } end
  return nil
end

-- the entry's canonical text: what the history keeps and a completion writes back
function M.text(p) return p.prefix .. p.line end

-- `sh -c <line>`: the line is one argv entry
function M.sh_argv(line) return { M.SH, "-c", line } end

-- the terminal's argv: `terminal -e sh -c HOLD vimado-term <line>`. HOLD runs the line
-- as `$1` and keeps the window open on its exit status until Enter, as vim's
-- :terminal keeps the buffer. An empty line is the terminal alone (its shell).
M.HOLD = 'eval "$1"; s=$?; printf "\\n[exit %d] enter closes " "$s"; read -r _'
function M.term_argv(terminal, line)
  local argv = words(terminal or "")
  if line == nil or line == "" then return argv end
  for _, w in ipairs({ "-e", M.SH, "-c", M.HOLD, "vimado-term", line }) do argv[#argv + 1] = w end
  return argv
end

-- $PATH -> its directories in order, each once; empty entries (the cwd) dropped:
-- awesome's cwd is no place to look up a command
function M.path_dirs(path)
  local out, seen = {}, {}
  for d in ((path or "") .. ":"):gmatch("([^:]*):") do
    if d:sub(1, 1) == "/" and not seen[d] then
      seen[d] = true
      out[#out + 1] = d
    end
  end
  return out
end

-- the find argv listing executables in `dirs`, one name a line (-L: a symlink
-- counts by its target; a missing dir only warns on stderr)
function M.scan_argv(dirs)
  local argv = { "find", "-L" }
  for _, d in ipairs(dirs) do argv[#argv + 1] = d end
  for _, w in ipairs({ "-maxdepth", "1", "-mindepth", "1", "-type", "f", "-perm", "/111", "-printf", "%f\\n" }) do
    argv[#argv + 1] = w
  end
  return argv
end

-- find's output -> sorted names, each once
function M.parse_names(out)
  local seen, names = {}, {}
  for n in (out or ""):gmatch("[^\n]+") do
    if not n:find("[/%s%c]") and not seen[n] then
      seen[n] = true
      names[#names + 1] = n
    end
  end
  table.sort(names)
  return names
end

-- history file text -> entries, oldest first; lines that are no ex command drop
function M.parse_history(text)
  local out = {}
  for l in (text or ""):gmatch("[^\n]+") do
    local p = M.parse(l)
    if p and p.line ~= "" then out[#out + 1] = M.text(p) end
  end
  return out
end

function M.format_history(list)
  return #list > 0 and table.concat(list, "\n") .. "\n" or ""
end

-- a new list with `entry` newest (an earlier copy moves up), at most `limit`
function M.push(list, entry, limit)
  limit = limit or M.HISTORY
  local out = {}
  for _, e in ipairs(list or {}) do
    if e ~= entry then out[#out + 1] = e end
  end
  out[#out + 1] = entry
  while #out > limit do table.remove(out, 1) end
  return out
end

-- the word being typed when it is the command (no space in the line yet), else nil
local function command_word(p)
  if p.line ~= "" and not p.line:find("%s") then return p.line end
  return nil
end

local function starts(s, pre) return s:sub(1, #pre) == pre end

-- history entries of p's kind that extend its line, newest first, at most `max`
function M.history_matches(p, history, max)
  local out, want = {}, M.text(p)
  for i = #(history or {}), 1, -1 do
    local e = history[i]
    if e ~= want and starts(e, want) then
      out[#out + 1] = M.parse(e).line
      if #out >= (max or M.MAX_HISTORY_ROWS) then break end
    end
  end
  return out
end

-- $PATH names starting with p's command word, at most `max` (nil: all)
function M.path_matches(p, names, max)
  local word, out = command_word(p), {}
  if not word then return out end
  for _, n in ipairs(names or {}) do
    if starts(n, word) then
      out[#out + 1] = n
      if max and #out >= max then break end
    end
  end
  return out
end

local function common_prefix(list)
  local pre = list[1]
  for i = 2, #list do
    local s = list[i]
    local n = 0
    while n < #pre and n < #s and pre:byte(n + 1) == s:byte(n + 1) do n = n + 1 end
    pre = pre:sub(1, n)
  end
  return pre
end

-- Tab: the query completed, or nil when nothing extends it. The command word
-- completes from $PATH (a single match gets its space, as a shell's); with no
-- $PATH match, or past the command word, the history's lines of the same kind
-- complete it. Several matches: their longest common prefix.
function M.complete(query, names, history)
  local p = M.parse(query)
  if not p then return nil end
  local hits = M.path_matches(p, names)
  local single_suffix = " "
  if #hits == 0 then
    hits = M.history_matches(p, history, math.huge)
    single_suffix = ""
  end
  if #hits == 0 then return nil end
  local pre = common_prefix(hits)
  if #hits == 1 then pre = pre .. single_suffix end
  if pre == p.line or #pre < #p.line then return nil end
  return p.prefix .. pre
end

-- the palette's rows for an ex command query (vimado/cmdpalette.lua shows them
-- instead of every other row), nil for any other query. ctx = { names = $PATH
-- names, history = entries }. Rows carry `op` = { kind = "sh" | "term", line }
-- and, for completions, `complete` (the query Tab writes back).
function M.rows(query, ctx, T)
  local p = M.parse(query)
  if not p then return nil end
  ctx = ctx or {}
  local sh = p.kind == "sh"
  local glyph = sh and "!" or "▸"
  local items = {}
  if p.line == "" and sh then
    items[1] = { glyph = glyph, icon = "terminal", label = T.pal_sh_hint, keys = {} }
  elseif p.line == "" then
    items[1] = { glyph = glyph, icon = "terminal", label = T.pal_term_open, keys = {}, op = { kind = "term", line = "" } }
  else
    items[1] = { glyph = glyph, icon = "terminal", label = (sh and T.pal_sh_run or T.pal_term_run):format(p.line),
      hint = sh and T.pal_sh_note or nil, keys = {}, op = { kind = p.kind, line = p.line } }
  end
  for _, line in ipairs(M.history_matches(p, ctx.history, M.MAX_HISTORY_ROWS)) do
    items[#items + 1] = { glyph = glyph, icon = "terminal", label = line, hint = T.pal_ex_history, keys = {},
      op = { kind = p.kind, line = line }, complete = p.prefix .. line }
  end
  for _, n in ipairs(M.path_matches(p, ctx.names, M.MAX_PATH_ROWS)) do
    if n ~= p.line then
      items[#items + 1] = { glyph = glyph, icon = "terminal", label = n, hint = "$PATH", keys = {},
        op = { kind = p.kind, line = n }, complete = p.prefix .. n .. " " }
    end
  end
  return { { title = sh and T.pal_sh or T.pal_term, note = T.pal_ex_note, items = items } }
end

-- the launcher's unmatched Enter (`palette.launcher_run`): the typed text as a
-- shell line, nil when blank
function M.launcher_line(query)
  local l = trim((query or ""):gsub("%c", " "))
  return l ~= "" and l or nil
end

local function cut(s, n)
  if #s <= n then return s end
  -- back off continuation bytes so a cut never splits a codepoint
  local i = n
  while i > 0 and s:byte(i + 1) and s:byte(i + 1) >= 0x80 and s:byte(i + 1) < 0xC0 do i = i - 1 end
  return s:sub(1, i) .. "…"
end

-- the toast for a finished `:!` line: { title, text, critical }. lines: the
-- output lines (stdout, then stderr) as the runtime kept them, more = how many
-- it dropped past M.TOAST_LINES; reason / code as awesome's exit callback
-- ("exit" | "signal"). Plain text: the runtime escapes it.
function M.toast(line, lines, more, reason, code, T)
  local out = {}
  for i, l in ipairs(lines or {}) do
    if i > M.TOAST_LINES then break end
    out[#out + 1] = cut(l, M.LINE_CHARS)
  end
  more = (more or 0) + math.max(0, #(lines or {}) - M.TOAST_LINES)
  if more > 0 then out[#out + 1] = T.pal_sh_more:format(more) end
  local status
  if reason == "signal" then status = T.pal_sh_signal:format(code)
  else status = T.pal_sh_exit:format(code or 0) end
  if #out == 0 then out[1] = T.pal_sh_quiet end
  out[#out + 1] = status
  return { title = "!" .. cut(line, 60), text = table.concat(out, "\n"),
    critical = not (reason == "exit" and code == 0) }
end

return M
