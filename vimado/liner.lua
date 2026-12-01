-- vimado/liner.lua — dynamic lines at runtime (#223, #224, ADR 0015): makes and
-- deletes a screen's lines (tags), deletes a line its last client left (vimado's
-- volatility: deferred, never the last line), keeps each line's title
-- (t.name) on its name or master, and signals vimado::lines (s, at, delta)
-- when lines come or go. vimado/lines holds the rules. Runtime.
--
-- t.vimado_name: the user's name for a line (:rename), nil when unnamed.
-- t.vimado_line = true marks the tags this module made (all of them).
local awful = require("awful")
local gears = require("gears")
local lines = require("vimado.lines")

local M = {}

local function config() return require("vimado.config") end

local function portrait(s)
  return require("vimado.aux").mode(s.geometry.width, s.geometry.height).orient == "horizontal"
end

-- the master's class on t: awful.client.getmaster sees the visible tiled
-- clients of the screen's selected tags, so a line out of view (or viewed
-- alongside another) falls back to its first focusable client in mod+j order
local function master_class(t)
  local s = t.screen
  if t.selected and #s.selected_tags == 1 then
    local m = awful.client.getmaster(s)
    if m and m.valid and not m.vimado_cut then return m.class end
  end
  for _, c in ipairs(client.get(s)) do
    if not c.vimado_cut and not c.sticky and awful.client.focus.filter(c) then
      for _, ct in ipairs(c:tags()) do if ct == t then return c.class end end
    end
  end
  return nil
end

-- t's title (no number): its name, else its master's class, else ""
function M.title(t)
  return lines.title(t.vimado_name, master_class(t))
end

-- t's label where it is printed alone: "2 firefox"
function M.label(t)
  return lines.label(t.index, t.vimado_name, master_class(t))
end

local function retitle(t)
  if not (t and t.activated) then return end
  local title = M.title(t)
  -- awesome keeps "" as nil: compare as strings, or every refresh rewrites it
  if (t.name or "") ~= title then t.name = title end
end

-- every line of s (a title that changes repaints the taglists: property::name)
function M.refresh(s)
  if not (s and s.valid) then return end
  for _, t in ipairs(s.tags) do retitle(t) end
end

local refreshing = {}
local function refresh_later(s)
  if not s or refreshing[s] then return end
  refreshing[s] = true
  gears.timer.delayed_call(function()
    refreshing[s] = nil
    M.refresh(s)
  end)
end

-- a toast: the line cap was reached (vimado has no beep)
local function refuse(s)
  require("naughty").notify { screen = s, title = "lines",
    text = ("%d lines is the cap (max_lines)"):format(config().max_lines) }
end

-- make an empty line at index `at` on s (1 .. #s.tags + 1) -> the tag, or nil
-- past max_lines (toasts). opts: { name?, layout? (a suit) }
function M.insert(s, at, opts)
  opts = opts or {}
  local n = #s.tags
  if not lines.can_create(n, config().max_lines) then
    refuse(s)
    return nil
  end
  at = math.max(1, math.min(at, n + 1))
  local layout = opts.layout
    or require("vimado.layouts").resolve(require("vimado.settings").tag_layout({}, portrait(s)))
  local t = awful.tag.add("", { screen = s, layout = layout })
  t.vimado_line, t.vimado_name = true, opts.name
  t.manga_sfx = config().wallpaper_sfx
  if at <= n then t.index = at end
  retitle(t)
  awesome.emit_signal("vimado::lines", s, at, 1)
  return t
end

-- delete line t, which must hold no client but cut ones (held in a register:
-- they leave it too) -> true, or false for the screen's last line
function M.delete(t)
  if not (t and t.activated) then return false end
  local s, at = t.screen, t.index
  local fallback = s.tags[lines.fallback(#s.tags, at) or 0]
  if not fallback then return false end
  for _, c in ipairs(t:clients()) do
    if not c.vimado_cut then return false end
    local keep = {}
    for _, ct in ipairs(c:tags()) do if ct ~= t then keep[#keep + 1] = ct end end
    -- never no line: a client on none is lost once the register lets it go
    c:tags(#keep > 0 and keep or { fallback })
  end
  if not t:delete(fallback, true) then return false end
  awesome.emit_signal("vimado::lines", s, at, -1)
  return true
end

-- whether line t holds a client that counts (not one cut into a register)
local function holds(t)
  for _, c in ipairs(t:clients()) do
    if c.valid and not c.vimado_cut then return true end
  end
  return false
end

-- volatility: lines a client left, checked once the retag in flight is done
local candidates = setmetatable({}, { __mode = "k" })
local sweeping = false

local function sweep()
  sweeping = false
  local by_screen = {}
  for t in pairs(candidates) do
    if t.activated and t.screen then
      by_screen[t.screen] = by_screen[t.screen] or {}
      by_screen[t.screen][t] = true
    end
  end
  candidates = setmetatable({}, { __mode = "k" })
  for s, cand in pairs(by_screen) do
    local counts = {}
    for i, t in ipairs(s.tags) do
      -- a line nobody left (a new empty line) counts as full: it stays
      counts[i] = (cand[t] and not holds(t)) and 0 or 1
    end
    local tags = s.tags
    for _, i in ipairs(lines.sweep(counts)) do M.delete(tags[i]) end
    refresh_later(s)
  end
end

-- the marked lines, checked now: an operator ends with this, so a key the
-- same main-loop pass handles next (a batched dddd, send_keys) reads the
-- lines as they are; signals alone wait for the deferred sweep
function M.sweep_now()
  if next(candidates) then sweep() end
end

-- line t lost a client (or an operator emptied it): check it soon
function M.mark(t)
  if not (t and t.activated and t.vimado_line) then return end
  candidates[t] = true
  if not sweeping then
    sweeping = true
    gears.timer.delayed_call(sweep)
  end
end

-- the tag the line number `i` of s names, or nil
function M.at(s, i) return s.tags[i] end

-- name line t (`name` "" or nil clears it: the master labels it again)
function M.rename(t, name)
  if not t then return end
  t.vimado_name = (name and name ~= "") and name or nil
  retitle(t)
end

-- a screen's first line, selected
function M.setup(s)
  if #s.tags > 0 then return end
  local t = M.insert(s, 1)
  if t then t.selected = true end
end

-- signals, once per session
local wired = false
function M.wire()
  if wired then return end
  wired = true
  client.connect_signal("untagged", function(_, t) M.mark(t); refresh_later(t.screen) end)
  client.connect_signal("tagged", function(_, t) refresh_later(t.screen) end)
  client.connect_signal("unmanage", function(c)
    for _, t in ipairs(c:tags()) do M.mark(t) end
    refresh_later(c.screen)
  end)
  for _, sig in ipairs({ "swapped", "property::class", "property::minimized", "property::hidden" }) do
    client.connect_signal(sig, function(c) refresh_later(c.screen) end)
  end
  tag.connect_signal("property::selected", function(t) refresh_later(t.screen) end)
  -- a launch with no rule lands on the cursor line, not on every viewed
  -- line (awful's default); tags a rule set, and a transient's (it follows
  -- its parent), stay
  client.connect_signal("manage", function(c)
    if awesome.startup or c.sticky or c.transient_for then return end
    local ts, viewed = c:tags(), c.screen.selected_tags
    if #ts < 2 or #ts ~= #viewed then return end
    local set = {}
    for _, t in ipairs(viewed) do set[t] = true end
    for _, t in ipairs(ts) do if not set[t] then return end end
    local primary = require("vimado.aux").primary_tag(c.screen)
    if not set[primary] then return end
    c:tags({ primary })
    -- the other viewed lines only lent it a place: an empty one stays
    for _, t in ipairs(ts) do if t ~= primary then candidates[t] = nil end end
  end)
end

return M
