-- vimado/tasklist.lua — the manga bar tasklist's labels and overflow (#322,
-- design Tasklist). Pure: no awful/wibox/gears/beautiful; vimado/wibar.lua
-- measures the tasks and places what plan() returns.
local utf8 = require("vimado.luacompat").utf8
local termname = require("vimado.termname")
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

-- label(c, focused, max_chars, n) -> the task's text. c: { class, name }; n:
-- a terminal's vimado/termname name or nil (#710).
-- Focused: the class alone, lower-case (the titlebar already shows the title),
-- a terminal's program ("nvim", "ssh garden").
-- Others: the name, or the class without one, cut to max_chars; a
-- terminal's program and the rest of its line.
function M.label(c, focused, max_chars, n)
  local class = (c.class and c.class ~= "") and c.class:lower() or "?"
  if focused then return (n and n.app) or class end
  local name = M.shorten(termname.chip(n, c.name), max_chars)
  if name == "" then return M.shorten(class, max_chars) end
  return name
end

-- water-fill: the widest tasks give up room first, none below its own
-- floor, until the total fits `avail` (flex-shrink by width would squeeze
-- short names too). The cap is the largest whole px that fits.
local function fill(want, floor, avail)
  local function total(cap)
    local t = 0
    for i = 1, #want do t = t + math.max(floor[i], math.min(want[i], cap)) end
    return t
  end
  local hi = 0
  for i = 1, #want do hi = math.max(hi, want[i]) end
  if total(hi) <= avail then return want end
  local lo = 0
  while lo < hi do
    local mid = math.ceil((lo + hi) / 2)
    if total(mid) <= avail then lo = mid else hi = mid - 1 end
  end
  local out = {}
  for i = 1, #want do out[i] = math.max(floor[i], math.min(want[i], lo)) end
  return out
end

-- plan(widths, avail, min, more_w, focus) -> { widths, shown, hidden, cursor }
-- widths: each task's natural width (already under the task_max cap). min:
-- the narrowest a task may get, a number or one per task (a titlebar-less
-- task keeps room for its glyphs and close button). Fits: natural widths.
-- Too wide: shrink the widest. Even the minimums won't fit: show the longest
-- head that does beside a `+hidden` task `more_w` wide. cursor: the focused
-- task (index `focus`, may be nil) is among the folded ones.
function M.plan(widths, avail, min, more_w, focus)
  local n = #widths
  local floor, want = {}, {}
  for i = 1, n do
    floor[i] = type(min) == "table" and min[i] or min
    want[i] = math.max(floor[i], widths[i])
  end
  local need = 0
  for i = 1, n do need = need + floor[i] end
  local shown, room = n, avail
  if need > avail then
    room = avail - more_w
    shown, need = 0, 0
    while shown < n and need + floor[shown + 1] <= room do
      shown = shown + 1
      need = need + floor[shown]
    end
  end
  local head, hfloor = {}, {}
  for i = 1, shown do head[i], hfloor[i] = want[i], floor[i] end
  return {
    widths = fill(head, hfloor, room),
    shown = shown,
    hidden = n - shown,
    cursor = focus ~= nil and focus > shown,
  }
end

function M.more_text(hidden) return "+" .. hidden end

-- the focused client's window controls (#517, design Bar V1 `wm-task-ctls`):
-- maximize then close, always both. manga draws the glyph, nahui the line
-- pictogram (vimado/lineicons.lua). `id` is the vimado/modes/cmd.lua action each
-- runs, so the bar adds no action of its own.
M.CONTROLS = {
  { id = "maximize", glyph = "\u{25A1}", icon = "ctl_maximize" },
  { id = "close", glyph = "\u{00D7}", icon = "ctl_close", danger = true },
}

-- controls(focus, s) -> the controls screen s's bar shows: all of them while
-- the focused client (focus, nil without one) is on s; none on the other
-- screens' bars. The bar sets their width aside before the tasklist's room,
-- so plan() never shrinks or folds them.
function M.controls(focus, s)
  if focus ~= nil and focus.screen == s then return M.CONTROLS end
  return {}
end

-- a titlebar-less task carries its own close; the focused one drops it, as
-- the controls carry it (design Tasklist)
function M.task_close(bare, focused) return bare and not focused end

return M
