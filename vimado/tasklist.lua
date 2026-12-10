-- vimado/tasklist.lua — the manga bar tasklist's labels and overflow (#322,
-- design Tasklist). Pure: no awful/wibox/gears/beautiful; vimado/wibar.lua
-- measures the tasks and places what plan() returns.
local M = {}

local ELLIPSIS = "\u{2026}"

-- utf8.* is Lua 5.3+; awesome runs 5.3, busted may run newer: both have it.
-- An invalid sequence (a broken title) counts bytes instead of failing.
local function cut(s, n)
  local ok, len = pcall(utf8.len, s)
  if not ok or not len then
    return #s > n and s:sub(1, n - 1) .. ELLIPSIS or s
  end
  if len <= n then return s end
  local stop = utf8.offset(s, n) -- byte where codepoint n starts: keep n - 1
  return s:sub(1, stop - 1):gsub("%s+$", "") .. ELLIPSIS
end

-- shorten(s, n) -> s cut to n codepoints, the last one an ellipsis. Counts
-- codepoints, not display columns: a wide CJK title takes up to twice the room,
-- which the task's width cap and Pango's ellipsis still bound.
function M.shorten(s, n)
  s = (s or ""):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
  if n < 1 then return "" end
  return cut(s, n)
end

-- label(c, focused, max_chars) -> the task's text. c: { class, name }.
-- Focused: the class alone, lower-case (the titlebar already shows the title).
-- Others: the name, or the class without one, cut to max_chars.
function M.label(c, focused, max_chars)
  local class = (c.class and c.class ~= "") and c.class:lower() or "?"
  if focused then return class end
  local name = M.shorten(c.name, max_chars)
  if name == "" then return M.shorten(class, max_chars) end
  return name
end

-- water-fill: the widest tasks give up room first, down to `min`, until the
-- total fits `avail` (flex-shrink by width would squeeze short names too)
local function fill(want, avail, min)
  local n = #want
  local total = 0
  for i = 1, n do total = total + want[i] end
  if total <= avail then return want end
  local sorted = {}
  for i = 1, n do sorted[i] = want[i] end
  table.sort(sorted)
  local cap, used = min, 0
  for i = 1, n do
    local rest = n - i + 1
    local c = (avail - used) / rest
    if c <= sorted[i] then cap = math.max(min, math.floor(c)); break end
    used = used + sorted[i]
    cap = sorted[i]
  end
  local out = {}
  for i = 1, n do out[i] = math.min(want[i], cap) end
  return out
end

-- plan(widths, avail, min, more_w, focus) -> { widths, shown, hidden, cursor }
-- widths: each task's natural width (already under the task_max cap); a task
-- is never narrower than `min`. Fits: natural widths. Too many: shrink the
-- widest. Even `min` each won't fit: show the first `shown`, fold the rest
-- into a `+hidden` task `more_w` wide. cursor: the focused task (index
-- `focus`, may be nil) is among the folded ones.
function M.plan(widths, avail, min, more_w, focus)
  local n = #widths
  local want = {}
  for i = 1, n do want[i] = math.max(min, widths[i]) end
  local shown = n
  if n * min > avail then
    shown = math.max(0, math.min(n, math.floor((avail - more_w) / min)))
  end
  local room = shown < n and avail - more_w or avail
  local head = {}
  for i = 1, shown do head[i] = want[i] end
  return {
    widths = fill(head, room, min),
    shown = shown,
    hidden = n - shown,
    cursor = focus ~= nil and focus > shown,
  }
end

function M.more_text(hidden) return "+" .. hidden end

return M
