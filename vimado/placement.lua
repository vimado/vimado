-- vimado/placement.lua — where the insert keys (a A I o O, #192, ADR 0012) put the
-- client they launch, over a vimado/document snapshot. Pure: vimado/insert.lua
-- holds the manage hook and moves the client.
--
-- target(doc, cur, kind) -> { line, after?, insert? }
--   line  the tag index the new client goes on
--   after the id of the word it follows, nil for the line's first place
--   a after the cursor's word (first place off the words: an empty line,
--     a sticky client focused)  A after the line's last word  I first place
--   o / O the line below / above the cursor line, reusing that neighbour
--     when it is empty, else { line, insert = true }: a new line made there
--     when the client appears (vimado/lines.open, ADR 0015)
-- Words are the visible ones (vimado/document.words): hidden and sticky
-- clients keep their own places.
--
-- put(doc, cur, kind, id) -> { line, insert?, order? }: the same place for an
-- existing client `id` the insert keys' picker moves or copies (#282)
--
-- anchor(doc, cur) -> cur, or with a sticky client focused (no word) the
-- line's last focused visible word as the word: where unpin (#737) lands
local document = require("vimado.document")
local lines = require("vimado.lines")
local operators = require("vimado.operators")

local M = {}

-- how long a launch stays armed after the pick (or a launcher_cmd start):
-- apps map fast; a slow one gets normal routing
M.WINDOW = 5

M.KINDS = { a = true, A = true, I = true, o = true, O = true }

function M.target(doc, cur, kind)
  if kind == "o" or kind == "O" then
    local p = lines.open(doc, cur, kind == "o" and 1 or -1)
    return p.insert and p or { line = p.line }
  end
  if not M.KINDS[kind] then error("placement: unknown kind " .. tostring(kind), 2) end
  local list = document.words(doc, cur.line)
  local after
  if kind == "A" then
    after = list[#list] and list[#list].id
  elseif kind == "a" then
    after = cur.word
  end
  return { line = cur.line, after = after }
end

-- an existing client `id` put at kind's place: target()'s line and insert,
-- plus `order`, the line's visible ids once it is there (nil on a new line,
-- or when it would follow itself: it stays where it is)
function M.put(doc, cur, kind, id)
  local t = M.target(doc, cur, kind)
  if t.insert then return { line = t.line, insert = true } end
  local ids = {}
  for _, w in ipairs(document.words(doc, t.line)) do ids[#ids + 1] = w.id end
  return { line = t.line, order = operators.order(ids, { id }, t.after, t.after ~= nil and "after" or "start") }
end

-- the cursor unpin places after (#737): a focused sticky client leaves the
-- cursor off the words, so the line's last focused word (`last`) stands in
-- while it is still a visible word there
function M.anchor(doc, cur)
  if cur.word ~= nil then return cur end
  local line = doc.lines[cur.line]
  local last = line and line.last
  for _, w in ipairs(document.words(doc, cur.line)) do
    if w.id == last then return { line = cur.line, word = last } end
  end
  return cur
end

-- where a launch makes its line once the client appears: `off` lines from
-- the anchor (the cursor line at launch), which lines made or deleted since
-- may have moved (`anchor` its index now, nil when it went); without it the
-- index taken at launch, clamped to the `count` lines there are now
function M.insert_at(line, off, anchor, count)
  local at = anchor and anchor + off or line
  return math.max(1, math.min(at, count + 1))
end

-- ids (the visible words of the line in order, the new client `id` among
-- them), the place `after` names -> the ids `id` swaps with, one after the
-- other, to get there. `after` no longer a word (closed since): no swaps.
function M.swaps(order, id, after)
  local from, rest = nil, {}
  for i, w in ipairs(order) do
    if w == id then from = i else rest[#rest + 1] = w end
  end
  if not from then return {} end
  local to = 1
  if after ~= nil then
    to = nil
    for i, w in ipairs(rest) do if w == after then to = i + 1 end end
    if not to then return {} end
  end
  local out, step = {}, to > from and 1 or -1
  for i = from + step, to, step do out[#out + 1] = order[i] end
  return out
end

-- field 4 of /proc/<pid>/stat, the parent pid; nil when the text isn't a
-- stat line. The command name (field 2) may hold spaces and parens: parse
-- from the last ")".
function M.parse_ppid(stat)
  local ppid = type(stat) == "string" and stat:match("^.*%)%s+%S+%s+(%d+)")
  return ppid and tonumber(ppid) or nil
end

-- does a new client belong to the launch? st = { pid?, snid?, launcher? }:
-- what vimado/launcher spawned (awful.spawn's pid and startup id); neither for
-- a launcher_cmd, whose app vimado doesn't start: it claims the first client
-- that isn't the launcher_cmd's own process (`launcher`, its pid: a rofi
-- with -normal-window maps a managed window of its own).
-- info = { pid?, startup_id?, ancestors? (pids, nearest first) }: the
-- spawned process, a child of it (apps that fork), or the startup id it
-- answered with. Anything else keeps normal routing. After a hand-off
-- (st.handoff, see exited) the window belongs to another process: the
-- first app client claims.
function M.claims(st, info)
  if st.handoff then return true end
  if not st.pid and not st.snid then return not (st.launcher and info.pid == st.launcher) end
  if st.snid and info.startup_id == st.snid then return true end
  if not (st.pid and info.pid) then return false end
  if info.pid == st.pid then return true end
  for _, p in ipairs(info.ancestors or {}) do
    if p == st.pid then return true end
  end
  return false
end

-- the launch's process exited (reason "exit" | "signal", code): what the
-- armed launch does now. st as claims'.
--   "handoff" the app exited 0 before its window mapped: a single-instance
--             app (Firefox, kitty --single-instance, Electron) passed the
--             request to its running process, or a daemonizing one forked
--             (its child's parent is gone): claim the first app client
--   "start"   a launcher_cmd exited 0 (a pick): the window starts now, so a
--             slow pick is still placed
--   "cancel"  a launcher_cmd quit otherwise (rofi's Escape): nothing to place
--   nil       nothing changes (a crash: no window will come)
function M.exited(st, reason, code)
  local ok = reason == "exit" and code == 0
  if st.pid then return ok and "handoff" or nil end
  if st.launcher then return ok and "start" or "cancel" end
  return nil
end

-- a client the launch should claim: a kind of window that tiles or floats
-- as an app, and not rofi (a launcher_cmd's window, whatever its pid: sh -c
-- may fork it). info = { type, class }
local APP_TYPES = { normal = true, dialog = true, utility = true }
function M.eligible(info)
  if (info.class or ""):lower() == "rofi" then return false end
  return APP_TYPES[info.type or "normal"] == true
end

return M
