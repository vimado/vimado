-- vimado/rowsrc.lua — the command palette's query-driven row sources (#167, from
-- vivid's flunky): jump to a window or line, kill a process, name a line.
-- Pure: no AwesomeWM requires. The runtime (vimado/cmdpalette.lua) gathers the
-- data (clients, tags, `ps` output) and runs the `op` a row carries; nothing
-- here spawns anything or evaluates typed text: `lua` only parses the
-- :lua / := query into a chunk, which the runtime load()s and pcall()s (#270).
--
-- Rows are vimado.menus palette rows ({ glyph, label, hint?, keys, danger? })
-- plus `op`: { kind = "jump", client = ref } | { kind = "view", tag = ref }
-- | { kind = "place", client = ref } (the insert keys' picker, #282)
-- | { kind = "ask", name, count } | { kind = "kill", name, argv } | { kind = "rename", name }
-- | { kind = "lua", chunk, show } | { kind = "global", cmd, register?, lines } (#231)
-- | { kind = "ask", count, global } (g/pat/close over several clients, #595)
-- | { kind = "put", register } (the `reg` rows, #596)
-- | { kind = "delmarks", letters?, all? } (the `delm`/`delmarks` rows, #807).
-- Matching is plain, case-insensitive substring: a typed query is never a Lua
-- pattern (flunky's case_insensitive_pattern let one through).
local luacompat = require("vimado.luacompat")
local utf8 = luacompat.utf8
local lines = require("vimado.lines")
local marks = require("vimado.marks")
local glyphs = require("vimado.glyphs")

local M = {}

-- a candidate shows only once the query has this many characters
M.MIN_WINDOWS = 1
M.MIN_KILL = 2
-- longest line name `rename` accepts; the bars clip, this only stops a paste
M.MAX_NAME = 32

local function lower(s) return (s or ""):lower() end
local function has(hay, q) return lower(hay):find(q, 1, true) ~= nil end

-- score of a client against a query: class match first (2), name second (1),
-- both 3, none nil. An empty query matches everything at 0. app: a
-- terminal's program (#710), matched as its class.
function M.score(query, class, name, app)
  local q = lower(query)
  if q == "" then return 0 end
  local s = ((has(class, q) or (app and has(app, q))) and 2 or 0) + (has(name, q) and 1 or 0)
  return s > 0 and s or nil
end

local function trim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end

-- a sticky client's row (#737): the sticky property glyph (vimado/skin
-- prop_glyphs), its hint "sticky · class"
local PIN, PINNED = "\u{25AA}", "%s · %s"

-- Windows and tags. `data` = { clients = { { name, class, app?, label?, tag = index?, sticky?, ref } },
-- tags = { { name, index, ref } } } in the order the runtime lists them; a
-- tag's name is its line title (vimado/lines.title: the user's name or the
-- master's class, "" when empty), shown and matched as its label "2 firefox".
-- Clients sort by score (desc), then name, then input order; tags keep their
-- order. Sections drop when empty. A terminal (vimado/termname, #710): app its
-- program, matched as the class; label its row ("ssh garden", the cwd).
-- A sticky client is marked (glyph, hint) and has no mod+n keys.
function M.windows(data, query, T)
  local q = trim(query or "")
  if #q < M.MIN_WINDOWS then return {} end
  local ranked = {}
  for i, c in ipairs(data.clients or {}) do
    local s = M.score(q, c.class, c.name, c.app)
    if s then ranked[#ranked + 1] = { c = c, s = s, i = i } end
  end
  table.sort(ranked, function(a, b)
    if a.s ~= b.s then return a.s > b.s end
    local an, bn = lower(a.c.label or a.c.name), lower(b.c.label or b.c.name)
    if an ~= bn then return an < bn end
    return a.i < b.i
  end)
  local out = {}
  if #ranked > 0 then
    local items = {}
    for _, r in ipairs(ranked) do
      local c = r.c
      -- a sticky client (#737) is on every line: no mod+n reaches it
      local keys = (not c.sticky and c.tag and c.tag >= 1 and c.tag <= 9) and { "mod", tostring(c.tag) } or {}
      local hint = c.sticky and PINNED:format(T.prop_sticky or "sticky", c.class or "?") or c.class
      items[#items + 1] = { glyph = c.sticky and PIN or "▢", icon = c.sticky and "sticky" or "client",
        label = (c.label and c.label ~= "" and c.label) or (c.name ~= "" and c.name) or (c.class or "?"),
        hint = hint, keys = keys, op = { kind = "jump", client = c.ref } }
    end
    out[#out + 1] = { title = T.pal_windows, note = T.pal_note_jump, items = items }
  end
  local tags = {}
  for _, t in ipairs(data.tags or {}) do
    local label = lines.label(t.index, t.name)
    if has(label, lower(q)) then
      tags[#tags + 1] = { glyph = "#", icon = "line", label = label, hint = T.pal_line_hint:format(t.index),
        keys = t.index <= 9 and { "mod", tostring(t.index) } or {}, op = { kind = "view", tag = t.ref } }
    end
  end
  if #tags > 0 then out[#out + 1] = { title = T.pal_tags, items = tags } end
  return out
end

-- the windows section alone, for the modal `/` search (#193): no tags
function M.clients(data, query, T)
  local first = M.windows(data, query, T)[1]
  return (first and first.title == T.pal_windows) and { first } or {}
end

-- the insert keys' picker (#282): the windows section with Enter moving the
-- picked one to the insert place. Cut clients (`cut`) are left out (p puts
-- them); `focus` (a ref) ranks last: it is where the cursor is.
function M.insert_windows(data, query, T, focus)
  local kept = {}
  for _, c in ipairs(data.clients or {}) do if not c.cut then kept[#kept + 1] = c end end
  local sec = M.clients({ clients = kept }, query, T)[1]
  if not sec then return {} end
  local items, last = {}, nil
  for _, it in ipairs(sec.items) do
    local row = { glyph = it.glyph, icon = it.icon, label = it.label, hint = it.hint, keys = it.keys,
      op = { kind = "place", client = it.op.client } }
    if it.op.client == focus then last = row else items[#items + 1] = row end
  end
  items[#items + 1] = last
  return { { title = sec.title, note = T.pal_note_move, items = items } }
end

-- `ps -eo comm=` output -> { { name, count } } sorted by name. Lines with
-- control bytes or a leading "-" drop: a name is only ever an argv element.
function M.parse_ps(out)
  local counts, names = {}, {}
  for line in (out or ""):gmatch("[^\n]+") do
    -- not trimmed: pkill -x compares the name exactly
    local name = line
    if not name:find("^%s*$") and not name:find("%c") and name:sub(1, 1) ~= "-" then
      if not counts[name] then names[#names + 1] = name; counts[name] = 0 end
      counts[name] = counts[name] + 1
    end
  end
  table.sort(names)
  local procs = {}
  for _, n in ipairs(names) do procs[#procs + 1] = { name = n, count = counts[n] } end
  return procs
end

-- a trial window's `ps -o pid=,comm=` output -> the names (as `comm=` prints
-- them, for parse_ps) and { [name] = pids } of the processes mine(pid) accepts
function M.own_procs(out, mine)
  local names, pids = {}, {}
  for line in (out or ""):gmatch("[^\n]+") do
    local pid, name = line:match("^%s*(%d+) (.+)$")
    pid = luacompat.tointeger(tonumber(pid))
    if pid and mine(pid) then
      names[#names + 1] = name
      pids[name] = pids[name] or {}
      table.insert(pids[name], pid)
    end
  end
  return table.concat(names, "\n"), pids
end

-- "kill <name>": processes matching <name> (>= MIN_KILL chars): prefix matches
-- first, then the rest, each alphabetical. Only behind the explicit prefix, so
-- a habitual double Enter on a plain query can never reach a kill. Enter asks
-- first (kind "ask"). No `user`: no rows (the confirm scopes pkill with -u).
local function kill_arg(query)
  local q = lower(trim((query or ""):match("^%s*kill(%s.*)$") or ""))
  return #q >= M.MIN_KILL and q or nil
end

-- whether the query shows process rows: the palette re-renders on the ps
-- reply only then (#579), an ordinary open would draw the same rows again
function M.wants_procs(query) return kill_arg(query) ~= nil end

function M.kill(procs, query, T, user)
  if not user or user == "" then return {} end
  local q = kill_arg(query)
  if not q then return {} end
  local pre, rest = {}, {}
  for _, p in ipairs(procs or {}) do
    local l = lower(p.name)
    local row = { glyph = "×", icon = "close", label = p.name, hint = p.count > 1 and ("×" .. p.count) or nil,
      keys = {}, danger = true, op = { kind = "ask", name = p.name, count = p.count } }
    if l:sub(1, #q) == q then pre[#pre + 1] = row
    elseif l:find(q, 1, true) then rest[#rest + 1] = row end
  end
  for _, r in ipairs(rest) do pre[#pre + 1] = r end
  if #pre == 0 then return {} end
  return { { title = T.pal_procs, note = T.pal_note_ask, items = pre } }
end

-- pkill reads its pattern as an extended regex: escape every metacharacter so
-- the name matches itself and nothing else ("a.b" is not "axb", ".*" is not all)
function M.ere_escape(name)
  return (name:gsub("[%\\.%[%]%(%)%*%+%?{}|%^%$]", "\\%0"))
end

-- the one danger row that follows an "ask". argv for pkill: exact name (-x,
-- escaped), this user's processes (-u), "--" so a name can't read as an option.
function M.confirm(op, T, user)
  if op.global then
    -- g/pat/close (#595): the one row that closes them
    return { { title = T.pal_tags, note = T.pal_note_cancel, items = {
      { glyph = "×", icon = "close", label = T.close_ask:format(op.count), hint = T.pal_confirm_close, keys = {}, danger = true,
        op = op.global },
    } } }
  end
  local label = op.count > 1 and T.pal_kill_n:format(op.name, op.count) or T.pal_kill_1:format(op.name)
  return { { title = T.pal_procs, note = T.pal_note_cancel, items = {
    { glyph = "×", icon = "close", label = label, hint = T.pal_confirm, keys = {}, danger = true,
      op = { kind = "kill", name = op.name,
        argv = { "pkill", "-x", "-u", user, "--", M.ere_escape(op.name) } } },
  } } }
end

-- a tag name: trimmed, no control characters, MAX_NAME characters at most.
-- nil when nothing usable is left.
function M.clean_name(s)
  s = trim((s or ""):gsub("%c", " "))
  if s == "" then return nil end
  if utf8.len(s) == nil then return nil end
  if utf8.len(s) > M.MAX_NAME then s = s:sub(1, utf8.offset(s, M.MAX_NAME + 1) - 1) end
  return s
end

-- Neovim's Lua command lines (#270), typed after the palette's `:`:
-- "lua <chunk>" runs a chunk, "= <expr>" (or "lua =<expr>") is "return <expr>"
-- and shows what it returns. nil for any other query (the fuzzy rows keep
-- it); a prefix without a chunk gets an inert hint row. The chunk is the
-- typed text, ends trimmed: nothing here compiles or runs it.
function M.lua(query, T)
  -- the tail stays until the prefix matched: "lua " is a prefix, "lua" a query
  local q = (query or ""):gsub("^%s+", "")
  local rest = q:match("^lua%s(.*)$") or q:match("^=.*$")
  if not rest then return nil end
  rest = trim(rest)
  local show = rest:sub(1, 1) == "="
  local chunk = trim(show and rest:sub(2) or rest)
  local row
  if chunk == "" then
    row = { glyph = "λ", icon = "palette", label = T.pal_lua_hint, keys = {} }
  else
    row = { glyph = "λ", icon = "palette", label = (show and T.pal_lua_eval or T.pal_lua_run):format(chunk), keys = {},
      op = { kind = "lua", chunk = show and "return " .. chunk or chunk, show = show } }
  end
  return { { title = T.pal_lua, items = { row } } }
end

-- "ask <q>" / "ai <q>" (#31): one row sending q to the vimado AI chat; a prefix
-- without a question gets an inert hint row. nil for any other query. Not
-- "/": on vim's command line that starts a search address (:/pat/).
function M.ai(query, T)
  local q = (query or ""):gsub("^%s+", "")
  local rest = q:match("^ask%s(.*)$") or q:match("^ai%s(.*)$")
  if not rest then return nil end
  rest = trim(rest)
  local row
  if rest == "" then
    row = { glyph = "✦", label = T.pal_ai_hint, keys = {}, ai = true }
  else
    row = { glyph = "✦", label = T.pal_ai_ask:format(rest), keys = {}, ai = true, op = { kind = "ai", text = rest } }
  end
  return { { title = T.pal_ai, items = { row } } }
end

-- "rename <name>" names the cursor line (ADR 0015). Bare "rename" clears a
-- named line's name, else shows an inert hint row. `current` is the line's
-- name ("" when unnamed; nil without a line: no row).
function M.rename(query, current, T)
  if not current then return {} end
  local arg = (query or ""):match("^%s*rename(%s.*)$")
  if not arg and trim(query or "") == "rename" then arg = "" end
  if not arg then return {} end
  local name = M.clean_name(arg)
  local row
  if name then
    row = { glyph = "✎", icon = "editor", label = T.pal_rename:format(name), hint = current ~= "" and current or nil, keys = {},
      op = { kind = "rename", name = name } }
  elseif current ~= "" and trim(arg) == "" then
    row = { glyph = "✎", icon = "editor", label = T.pal_rename_clear, hint = current, keys = {},
      op = { kind = "rename", name = "" } }
  else
    row = { glyph = "✎", icon = "editor", label = T.pal_rename_hint, keys = {} }
  end
  return { { title = T.pal_tags, items = { row } } }
end

-- Fuzzy match and ranking (#248): the launcher's apps, pick-mode lists (media
-- `/`, #249's dmenu). The query is split into UTF-8 characters (stray bytes
-- drop), both sides are lowered in ASCII only.
local CHAR = "[%z\1-\127\194-\244][\128-\191]*"
local function chars(s)
  local out = {}
  for c in s:gmatch(CHAR) do out[#out + 1] = c end
  return out
end

local function is_word(c) return c:find("^[%w\128-\255]") ~= nil end

-- query, text -> tier, sub or nil. Tiers: 5 prefix, 4 at a word start, 3
-- substring, 1 the query's characters in order (scattered), 0 empty query
-- (rank gives 2 to a substring of a row's other text).
-- sub orders within a tier: earlier and tighter is higher.
-- q and t lowered already (rank's caches)
local function match(q, t)
  if q == "" then return 0, 0 end
  local at = t:find(q, 1, true)
  -- a byte match must start on a character: "\x81" is not inside "ま"
  while at and at > 1 and t:byte(at) >= 0x80 and t:byte(at) < 0xC0 do at = t:find(q, at + 1, true) end
  if at == 1 then return 5, 0 end
  if at then
    -- a later word-start occurrence beats the first plain one
    local from = at
    while from do
      if not is_word(t:sub(from - 1, from - 1)) then return 4, -from end
      from = t:find(q, from + 1, true)
    end
    return 3, -at
  end
  -- greedy, one plain find per query character (C speed on 30k rows); a whole
  -- UTF-8 sequence can't match mid-character in valid text
  local qc = chars(q)
  if #qc == 0 then return nil end  -- stray bytes only: no character to find
  local first, from = nil, 1
  for _, c in ipairs(qc) do
    local j = t:find(c, from, true)
    if not j then return nil end
    first = first or j
    from = j + #c
  end
  return 1, -(from - first) - first / 1000
end

function M.fuzzy(query, text) return match(lower(trim(query or "")), lower(text)) end

-- the other text a row is found by: its hint and `search` text (an app's
-- category word, GenericName and Keywords, vimado/apps.lua)
local function extra(r)
  return lower((r.hint or "") .. "\n" .. (r.search or ""))
end

-- rows ({ label, hint?, search?, count? }), query -> the matching rows, best
-- first, and their tiers (a parallel list): tier (label matches; 2 a
-- substring of the other text, above a scattered label), then launch count
-- (the row's `count`, else opts.counts by label), then sub, then input
-- order (opts.pos: row -> its index in the full list, when `rows` is a
-- narrowed subset); lists come sorted (apps by name, mpd by path), so no label
-- compare. Empty query: every row, by count, then input order.
-- Lowered texts are cached per row (weak keys): a pick list may be 30k rows.
local lowered = setmetatable({}, { __mode = "k" })
function M.rank(rows, query, opts)
  local counts = opts and opts.counts or {}
  local pos = opts and opts.pos
  local q = lower(trim(query or ""))
  local hits = {}
  for i, r in ipairs(rows) do
    local l = lowered[r]
    if not l then l = { lower(r.label) }; lowered[r] = l end
    local tier, sub = match(q, l[1])
    if (not tier or tier < 2) and q ~= "" then
      l[2] = l[2] or extra(r)
      if l[2]:find(q, 1, true) then tier, sub = 2, 0 end
    end
    if tier then
      -- one number for tier > count > sub (integer tiers; sub in (-1e6, 0],
      -- count < 1e6): a two-field compare keeps the sort fast on a 30k list
      local c = r.count or counts[r.label] or 0
      local k = tier * 1e12 + math.min(c, 999999) * 1e6 + math.max(sub, -999999)
      hits[#hits + 1] = { r = r, k = k, t = tier, i = pos and pos[r] or i }
    end
  end
  table.sort(hits, function(a, b)
    if a.k ~= b.k then return a.k > b.k end
    return a.i < b.i
  end)
  local out, tiers = {}, {}
  for k, h in ipairs(hits) do out[k], tiers[k] = h.r, h.t end
  return out, tiers
end

-- rank, from the previous matches when the query only grew (extends): they hold
-- every match of the longer one, so a 30k list is ranked once and then only
-- its hits. `prev` = { q, hits, rows } from the last call (nil: from scratch);
-- it is a cache of one rows list, dropped when `rows` is another one. Returns
-- hits, tiers and the new prev. `pos` (row -> index in `rows`) keeps the input
-- order tie-break exact on the narrowed pool.
function M.rank_from(prev, rows, query, opts)
  local q = query or ""
  if prev and prev.rows == rows and prev.q == q then return prev.hits, prev.tiers, prev end
  local pool, o, pos = rows, opts, prev and prev.pos
  if prev and prev.rows == rows and M.extends(prev.q, q) then
    pool = prev.hits
    if not (opts and opts.pos) then
      -- without a position map the input index is the pool's: build it once
      if not pos then
        pos = {}
        for i, r in ipairs(rows) do pos[r] = i end
      end
      o = { counts = opts and opts.counts, pos = pos }
    end
  end
  local hits, tiers = M.rank(pool, q, o)
  return hits, tiers, { q = q, rows = rows, hits = hits, tiers = tiers, pos = pos }
end

-- the palette's applications for a query: items (shown above the commands)
-- and loose (shown after them). Before a query: the pinned rows, then the
-- `top` most launched. A query ranks them all; a scattered match (tier 1:
-- "ctl" in "Control Center") is loose when a command matches too
-- (`commands`), so Enter on the first row never launches one by accident.
-- `prev`: the last call's third result (rank_from's cache), for a query that grew.
function M.split_apps(rows, query, commands, top, prev)
  local items, loose = {}, {}
  if trim(query or "") == "" then
    local scanned = {}
    for _, it in ipairs(rows) do
      if it.pinned then items[#items + 1] = it else scanned[#scanned + 1] = it end
    end
    local ranked = M.rank(scanned, "")
    for k = 1, math.min(top, #ranked) do items[#items + 1] = ranked[k] end
    return items, loose
  end
  local ranked, tiers, cache = M.rank_from(prev, rows, query)
  for k, it in ipairs(ranked) do
    if commands and tiers[k] <= 1 then loose[#loose + 1] = it else items[#items + 1] = it end
  end
  return items, loose, cache
end

-- does `new` only add characters to `old`? Then its matches are a subset of
-- old's (every tier implies the shorter query matches too), so a long list
-- can be ranked from the previous matches instead of from scratch.
function M.extends(old, new)
  local o, n = lower(trim(old or "")), lower(trim(new or ""))
  return o ~= "" and #n >= #o and n:sub(1, #o) == o
end

-- ":m <address>" (vim's :m, #230): moves the cursor line, line `cur` of
-- `count`, below the address's line (vimado/lines ex_move). nil for any other
-- query or without a line; an address that leaves it in place gets an inert row.
function M.line_move(query, cur, count, T)
  local addr = cur and lines.parse_move(query)
  if not addr then return nil end
  local to = lines.ex_move(cur, count, addr)
  local row
  if to then
    row = { glyph = "↕", icon = "line", label = T.pal_line_move:format(cur, to), keys = {}, op = { kind = "line_move", to = to } }
  else
    row = { glyph = "↕", icon = "line", label = T.pal_line_stays:format(cur), keys = {} }
  end
  return { { title = T.pal_tags, items = { row } } }
end

-- line numbers as the :g row prints them: "2, 5, 7", the first 8 then "… (n)"
local function line_list(list)
  local shown = {}
  for i = 1, math.min(#list, 8) do shown[i] = tostring(list[i]) end
  local text = table.concat(shown, ", ")
  if #list > 8 then text = ("%s, … (%d)"):format(text, #list) end
  return text
end

-- the clients g/pat/close would close (#595): the shown words of `hit`'s
-- lines, each once (a client on two lines closes once)
function M.close_count(doc_lines, hit)
  local seen, n = {}, 0
  for _, i in ipairs(hit) do
    for _, w in ipairs((doc_lines[i] or {}).words or {}) do
      local id = w.id or w
      if not (w.hidden or w.sticky or seen[id]) then seen[id], n = true, n + 1 end
    end
  end
  return n
end

-- "g/pat/cmd" (vim's :g, #231, vimado/lines parse_global) over the document's
-- lines (`doc_lines`, vimado/document's) -> one row running the command over
-- the matched lines, or an inert row (no command yet: the match count; an
-- unknown command; no match). nil for any other query.
function M.global(query, doc_lines, T)
  local g = lines.parse_global(query)
  if not g then return nil end
  local hit = lines.global_match(doc_lines, g.pat, g.invert)
  local row
  if g.bad then
    row = { glyph = "g", icon = "line", label = T.pal_global_bad:format(g.bad), keys = {} }
  elseif not g.cmd then
    row = { glyph = "g", icon = "line", label = T.pal_global_hint:format(#hit), keys = {} }
  elseif #hit == 0 then
    row = { glyph = "g", icon = "line", label = T.pal_global_none, keys = {} }
  else
    local op = { kind = "global", cmd = g.cmd, register = g.register, lines = hit }
    row = { glyph = "g", icon = "line", label = T["pal_global_" .. g.cmd]:format(line_list(hit)), keys = {}, op = op }
    if g.cmd == "close" then
      -- closing can't be undone: more than one client asks first (#595)
      local n = M.close_count(doc_lines, hit)
      row.danger = true
      if n > 1 then row.op, row.hint = { kind = "ask", count = n, global = op }, T.pal_note_ask end
    end
  end
  return { { title = T.pal_tags, items = { row } } }
end

-- "help adr [what]" (#821): the ADR rows, one per vimado/adr.match hit. No list (or
-- an empty one): nothing, not even a no-match row. A miss with a list: the usual
-- "no doc" row. The label carries the number, title and, when the branch has
-- front matter, the status.
function M.adr_rows(p, adrs, T)
  if not adrs or #adrs == 0 then return {} end
  local hits = require("vimado.adr").match(adrs, p.section)
  if #hits == 0 then
    return { { title = T.pal_docs, items = { { glyph = "?", icon = "notes", keys = {},
      label = T.pal_help_none:format(p.section ~= "" and ("adr " .. p.section) or "adr") } } } }
  end
  local items = {}
  for _, a in ipairs(hits) do
    local label = "ADR " .. a.num .. " — " .. (a.title or a.slug or a.file)
    if a.status then label = label .. " (" .. a.status .. ")" end
    items[#items + 1] = { glyph = "?", icon = "notes", keys = {}, hint = "docs/adr/" .. a.file,
      label = T.pal_help_open:format(label), op = { kind = "adr", file = a.file, num = a.num } }
  end
  return { { title = T.pal_docs, items = items } }
end

-- "help [doc [section]]" (#509): the docs as rows, `docs` = vimado/help.list. One doc
-- named (exact, or the only prefix match) with a section that matches a heading: the row opens
-- there. `read(path)` -> text|nil, for the headings (only for the one doc).
-- "help adr [n|words]" (#821): the ADRs from `adrs` (vimado/adrscan, vimado/adr.match) instead;
-- no rows at all when that list is empty or nil (no git, no repo, no branch).
function M.help(query, docs, T, read, adrs)
  local help = require("vimado.help")
  local p = help.parse(query)
  if not p then return {} end
  if p.doc == "adr" then return M.adr_rows(p, adrs, T) end
  local hits = help.match(docs, p)
  if #hits == 0 then
    return { { title = T.pal_docs, items = { { glyph = "?", icon = "notes", label = T.pal_help_none:format(p.doc), keys = {} } } } }
  end
  local items = {}
  for _, d in ipairs(hits) do
    local heading = #hits == 1 and p.section ~= "" and read and help.heading(read(d.path) or "", p.section)
    items[#items + 1] = { glyph = "?", icon = "notes", keys = {}, hint = d.file,
      label = heading and T.pal_help_at:format(d.label, heading) or T.pal_help_open:format(d.label),
      op = { kind = "help", path = d.path, heading = heading or nil } }
  end
  return { { title = T.pal_docs, items = items } }
end

-- "reg [names]" / "registers [names]" (vim's :registers, #596) -> the
-- names to show ("" for all; vim's `:reg a1` lists "a and "1), or nil
function M.parse_registers(query)
  local q = query or ""
  local rest = q:match("^%s*reg$") or q:match("^%s*registers$")
  rest = rest and "" or q:match("^%s*reg%s+(.*)$") or q:match("^%s*registers%s+(.*)$")
  if not rest then return nil end
  return (rest:gsub("%s", ""):lower())
end

-- the `reg` rows: one per register that holds clients, `list` as
-- vimado/registers list() gives it ({ { name, entry } }, in :registers order),
-- `clients` id -> { class, name }. A row is `"` (its glyph), the register's
-- name, then each client's class glyph and title (the palette cuts the line
-- to fit); Enter puts it after the cursor (`"{r}p`). nil for any other query.
function M.registers(query, list, clients, T)
  local want = M.parse_registers(query)
  if not want then return nil end
  local items = {}
  for _, r in ipairs(list or {}) do
    if want == "" or want:find(r.name, 1, true) then
      local e, words, cut = r.entry, {}, 0
      for _, id in ipairs(e.ids) do
        local c = clients[id]
        if c then
          local title = (c.name and c.name ~= "") and c.name or (c.class or "?")
          words[#words + 1] = glyphs.app(c.class) .. " " .. title
        end
        if e.cut[id] then cut = cut + 1 end
      end
      if #words > 0 then
        local hint = cut > 0 and T.pal_reg_cut:format(cut) or T.pal_reg_copied:format(#e.ids)
        if e.linewise then hint = hint .. " · " .. T.pal_reg_lines end
        items[#items + 1] = { glyph = '"', icon = "client", label = r.name .. "  " .. table.concat(words, " · "),
          hint = hint, keys = {}, op = { kind = "put", register = r.name } }
      end
    end
  end
  if #items == 0 then
    return { { title = T.pal_registers, items = { { glyph = '"', icon = "client", label = T.pal_reg_none, keys = {} } } } }
  end
  return { { title = T.pal_registers, note = T.pal_note_put, items = items } }
end

-- "delm[arks] {letters}" / "delm[arks]!" (#807, marks.parse_delmarks): vim's
-- :delmarks. `set` = the session's marks (vimado/modes/cmd mark_rows: { letter,
-- line, label }), so the bare command lists what is set to pick from. nil for
-- any other query.
function M.delmarks(query, set, T)
  local target = marks.parse_delmarks(query)
  if not target then return nil end
  local items = {}
  if target == true then
    items[1] = { glyph = "'", icon = "marked", label = T.pal_delm_all, keys = {}, op = { kind = "delmarks", all = true } }
  elseif #target > 0 then
    items[1] = { glyph = "'", icon = "marked", label = T.pal_delm:format(table.concat(target)), keys = {},
      op = { kind = "delmarks", letters = target } }
  else
    for _, r in ipairs(set or {}) do
      items[#items + 1] = { glyph = "'", icon = "marked", label = T.pal_delm:format(r.letter), hint = T.pal_line_hint:format(r.line),
        keys = {}, op = { kind = "delmarks", letters = { r.letter } } }
    end
    if #items == 0 then items[1] = { glyph = "'", icon = "marked", label = T.pal_delm_none, keys = {} } end
  end
  return { { title = T.pal_marks, note = T.pal_note_delm, items = items } }
end

-- is the query a command of its own (":m", ":g", "kill ...", "rename ...", "reg ...")?
-- Then its rows are the only ones (vimado/cmdpalette.lua): an app matching the
-- text ("Bulk Rename") must not take its Enter (#507). A bare "rename" is one
-- on a named line alone (it clears the name; `current` as M.rename's), else it
-- may be a search.
function M.explicit(query, current)
  local q = query or ""
  if lines.parse_move(q) or lines.parse_global(q) then return true end
  if q:match("^%s*kill%s") or q:match("^%s*rename%s") or q:match("^%s*help%s") then return true end
  -- `reg` alone too: it is vim's :registers, never the start of a search
  if M.parse_registers(q) then return true end
  -- `delm`/`delmarks` too (#807): never the start of a search
  if marks.parse_delmarks(q) then return true end
  return trim(q) == "rename" and (current or "") ~= ""
end

-- the index in `all` of `keep`, the selected row before a rebuild: the same
-- table, else (the dynamic rows are made anew) the same label, glyph and
-- target, else the same label and glyph; nil when it is gone. Labels repeat
-- (two windows of one name, "undo" in three modes), so they come last.
function M.find_row(all, keep)
  local by_label
  local op = keep.op or {}
  for i, it in ipairs(all) do if it == keep then return i end end
  for i, it in ipairs(all) do
    if it.label == keep.label and it.glyph == keep.glyph then
      local o = it.op or {}
      if o.kind == op.kind and o.client == op.client and o.tag == op.tag and it.mode == keep.mode then return i end
      by_label = by_label or i
    end
  end
  return by_label
end

-- all dynamic sections for a query, in palette order. `ctx` = { windows =
-- data, procs = list, current_tag = name, user = name }. The caller appends
-- them AFTER menus.filter's static rows (the first row stays a harmless one),
-- which an explicit command drops (M.explicit).
-- "rename ...", "kill ...", ":m" and ":g" are explicit commands: they hide the windows.
-- ctx.current_line / ctx.lines: the cursor line's index and the screen's count;
-- ctx.doc_lines: vimado/document's lines, for :g (#231); ctx.registers /
-- ctx.reg_clients: M.registers' list and clients, for `reg` (#596).
function M.sections(ctx, query, T)
  local move = M.line_move(query, ctx.current_line, ctx.lines, T) or M.global(query, ctx.doc_lines, T)
    or M.registers(query, ctx.registers, ctx.reg_clients or {}, T)
  local delm = M.delmarks(query, ctx.mark_rows, T)
  local explicit = move or delm or (query or ""):match("^%s*rename%f[%s]") or (query or ""):match("^%s*kill%f[%s]")
    or (query or ""):match("^%s*help%f[%s]")
  local out = {}
  for _, list in ipairs({
    move or {},
    delm or {},
    M.rename(query, ctx.current_tag, T),
    M.help(query, ctx.docs or {}, T, ctx.read, ctx.adrs),
    explicit and {} or M.windows(ctx.windows or {}, query, T),
    M.kill(ctx.procs, query, T, ctx.user),
  }) do
    for _, s in ipairs(list) do out[#out + 1] = s end
  end
  return out
end

return M
