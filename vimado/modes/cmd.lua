-- vimado/modes/cmd.lua — the commands behind the modal keytables (#157):
-- focus, tag and screen moves on the focused screen. Written fresh, not
-- ported (vivid's cmd.moon had undefined globals). Runtime: requires awful.
local awful = require("awful")
local aux = require("vimado.aux")

local M = {}

local function activate(c)
  if c then c:emit_signal("request::activate", "vimado.modal", { raise = true }) end
end

-- the focused client's screen, like mod+j; else the mouse's
local function screen_of() return client.focus and client.focus.screen or awful.screen.focused() end

-- max stacks every client on one geometry, so there is no direction: j / k
-- step through them in mod+j order instead
local STACKED = { max = true, fullscreen = true }
local IDX = { down = 1, up = -1 }

-- n steps towards dir ("left", "down", "up", "right"); stops at the edge
function M.focus(dir, n)
  local stacked = STACKED[awful.layout.getname(awful.layout.get(screen_of()))]
  for _ = 1, n do
    local before = client.focus
    if stacked and IDX[dir] then
      awful.client.focus.byidx(IDX[dir])
    else
      awful.client.focus.bydirection(dir)
    end
    if client.focus == before then break end
  end
  activate(client.focus)
end

-- the focusable clients on the focused screen, in mod+j order
local function clients()
  local out = {}
  for _, c in ipairs(client.get(screen_of())) do
    if c:isvisible() and awful.client.focus.filter(c) then out[#out + 1] = c end
  end
  return out
end

-- the i-th client (1-based; -1 = the last); out of range clamps
function M.client(i)
  local list = clients()
  if #list == 0 then return end
  if i < 0 then i = #list + 1 + i end
  activate(list[math.max(1, math.min(i, #list))])
end

-- view tag i alone on the focused screen
function M.tag(i)
  local t = screen_of().tags[i]
  if t then t:view_only() end
end

function M.close()
  if client.focus then client.focus:kill() end
end

-- the tag the t… keys tune; nil when none is selected (then they do nothing)
local function tag() return aux.primary_tag(screen_of()) end

local function clamp(v, lo, hi) return math.max(lo, math.min(hi, v)) end

-- awful drops an out-of-range value instead of clamping it (11t. would do
-- nothing), so set the property clamped
function M.mwfact(steps)
  local t = tag()
  if t then t.master_width_factor = clamp(t.master_width_factor + 0.05 * steps, 0.05, 0.95) end
end
function M.nmaster(d)
  local t = tag()
  if t then t.master_count = math.max(0, t.master_count + d) end
end
function M.ncol(d)
  local t = tag()
  if t then t.column_count = math.max(1, t.column_count + d) end
end
function M.layout(d) awful.layout.inc(d, screen_of()) end
function M.screen(d) awful.screen.focus_relative(d) end

function M.client_to_screen()
  if client.focus then client.focus:move_to_screen() end
end

local function on_tag(c, t)
  if c.sticky then return true end
  for _, ct in ipairs(c:tags()) do if ct == t then return true end end
  return false
end

-- screen s (default: the focused one) as a vimado/document snapshot (#189):
-- tags are lines (with `selected`), focusable clients in mod+j order are
-- words. -> doc, cursor, { [id] = client }. The cursor's word is the focused
-- client only when it is a visible word on the cursor line (the primary
-- tag); a sticky, minimized or other-tag focus leaves it off the words.
function M.snapshot(s)
  s = s or screen_of()
  local order, lines, by_id = client.get(s), {}, {}
  for i, t in ipairs(s.tags) do
    local words, last = {}, nil
    for _, c in ipairs(order) do
      if awful.client.focus.filter(c) and on_tag(c, t) then
        words[#words + 1] = { id = c.window, class = c.class, name = c.name,
                              hidden = c.minimized or c.hidden, sticky = c.sticky }
        by_id[c.window] = c
      end
    end
    for _, c in ipairs(awful.client.focus.history.list) do
      if c.valid and not c.sticky and c.screen == s and on_tag(c, t) then last = c.window; break end
    end
    lines[i] = { words = words, last = last, selected = t.selected }
  end
  local t, c = aux.primary_tag(s), client.focus
  local word
  if t and c and c.screen == s and not (c.sticky or c.minimized or c.hidden) and on_tag(c, t) then
    word = c.window
  end
  return { lines = lines }, { line = t and t.index or 1, word = word }, by_id
end

-- required lazily: these build their wiboxes on first use
function M.palette() require("vimado.cmdpalette").open() end
function M.launcher() require("vimado.launcher").open() end
function M.session() require("vimado.power").open() end
-- from an action: vimado.modes leaves normal mode first (media's parent)
function M.media() require("vimado.modes").enter("media") end
function M.pointer() require("vimado.modes").enter("pointer") end

return M
