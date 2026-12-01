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
local document = require("vimado.document")
local lines = require("vimado.lines")

local M = {}

-- how long a launch stays armed once the launcher is done (rofi exited 0,
-- or nothing to watch): apps map fast; a slow one gets normal routing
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

-- What a launcher event (vimado/launcher.lua) does to an armed launch:
-- "disarm" when rofi failed (non-zero), else "window": keep it armed for
-- M.WINDOW more seconds. In drun mode Escape exits 0 too, so a cancel is told
-- from a pick by claims(): the app rofi starts is a process born just before
-- rofi exits, a window that comes after Escape is not.
function M.on_launcher(event, ok)
  if event == "exit" and not ok then return "disarm" end
  return "window"
end

-- field 22 of /proc/<pid>/stat, the process's start in seconds since boot
-- (hz: clock ticks per second); nil when the text isn't a stat line. The
-- command name (field 2) may hold spaces and parens: parse from the last ")".
function M.parse_start(stat, hz)
  local rest = type(stat) == "string" and stat:match("^.*%)%s+(.*)$")
  if not rest then return nil end
  local n = 0
  for field in rest:gmatch("%S+") do
    n = n + 1
    if n == 20 then  -- fields 3.. : state is 1, starttime is 20
      local ticks = tonumber(field)
      return ticks and ticks / hz or nil
    end
  end
  return nil
end

-- a launch whose process started at most this long after rofi exited counts
-- as rofi's (a pick starts the app just before rofi exits)
M.GRACE = 0.5

-- does a client whose process started at `start` (seconds since boot, nil
-- unknown) belong to the launch? st = { tracked, t0, t1? }: t0 is the uptime
-- at arming, t1 when rofi exited. An untracked launcher (a custom
-- launcher_cmd, the native menu) claims the first client. A tracked one claims
-- only a process born between arming and rofi's exit, so Escape followed by an
-- unrelated window places nothing; no start (a daemonizing or re-exec'ing
-- app, unreadable /proc) places nothing either: normal routing applies.
function M.claims(st, start)
  if not st.tracked then return true end
  if not (st.t1 and start) then return false end
  return start >= st.t0 - 0.05 and start <= st.t1 + M.GRACE
end

-- a client the launch should claim: not rofi itself (the launcher's own
-- window, which awesome may manage) and a kind of window that tiles or
-- floats as an app. info = { class, type }
local APP_TYPES = { normal = true, dialog = true, utility = true }
function M.eligible(info)
  if (info.class or ""):lower() == "rofi" then return false end
  return APP_TYPES[info.type or "normal"] == true
end

return M
