-- vimado/floater.lua — the float layer's keys at runtime (#736): records of
-- the screen's clients for vimado/floatlayer.lua, then focus, geometry and
-- hiding. The layer's hidden clients carry c.vimado_stashed; vimado/liner.lua
-- keeps them across awesome.restart() in the document (docstate `stashed`).
-- Runtime: requires awful.
local awful = require("awful")
local compat = require("vimado.compat")
local floatlayer = require("vimado.floatlayer")
local modal = require("vimado.modal")

local M = {}

local function screen_of() return client.focus and client.focus.screen or awful.screen.focused() end

local function record(c, s)
  return { id = compat.client_id(c), c = c, floating = c.floating, sticky = c.sticky,
           scratch = c.vimado_scratch, dock = require("vimado.docker").of(c) ~= nil,
           minimized = c.minimized, hidden = c.hidden, stashed = c.vimado_stashed,
           geo = c:geometry(), bw = c.border_width, here = s ~= nil and c.screen == s }
end

-- the screen's shown, focusable clients in mod+j order
local function shown(s)
  local out = {}
  for _, c in ipairs(client.get(s)) do
    if c:isvisible() and awful.client.focus.filter(c) then out[#out + 1] = record(c) end
  end
  return out
end

local function activate(c)
  c:emit_signal("request::activate", "vimado.float", { raise = true })
end

-- ^W f / F, ^W s / S: n steps through the floating / sticky clients
local function cycle(pred, n)
  local r = floatlayer.cycle(shown(screen_of()), client.focus and compat.client_id(client.focus), n, pred)
  if not r then return modal.FAIL end
  activate(r.c)
end
function M.cycle(n) return cycle(floatlayer.floating, n) end
function M.pin_cycle(n) return cycle(floatlayer.pinned, n) end

-- ^W tab: the other layer's last focused client (focus history first, then
-- mod+j order for one never focused)
function M.toggle()
  local s = screen_of()
  local recent, seen = {}, {}
  local function add(c)
    if c.valid and not seen[c] and c.screen == s and c:isvisible() and awful.client.focus.filter(c) then
      seen[c] = true
      recent[#recent + 1] = record(c)
    end
  end
  for _, c in ipairs(awful.client.focus.history.list or {}) do add(c) end
  for _, c in ipairs(client.get(s)) do add(c) end
  local r = floatlayer.toggle(recent, client.focus and record(client.focus))
  if not r then return modal.FAIL end
  activate(r.c)
end

-- ctrl+hjkl / alt+hjkl: client mode's move and resize, for a floating client
-- (or any in the floating layout, as client mode) only: a tiled one fails
local effects
local function geometry(how, dir, n)
  local c = client.focus
  if not (c and (c.floating or awful.layout.getname(awful.layout.get(c.screen)) == "floating")) then
    return modal.FAIL
  end
  effects = effects or require("vimado.clientmode").effects(require("vimado.modes.cmd"))
  effects[how](dir, n)
end
function M.move(dir, n) return geometry("move", dir, n) end
function M.resize(dir, n) return geometry("resize", dir, n) end

-- ^W g: the line's floating clients back into the workarea; ^W G (all) also
-- the other screens' shown floating clients, onto this line
function M.gather(all)
  local s = screen_of()
  local list = {}
  for _, c in ipairs(client.get()) do
    if c:isvisible() and (all or c.screen == s) then list[#list + 1] = record(c, s) end
  end
  local moves = floatlayer.gather(list, s.workarea)
  if #moves == 0 then return modal.FAIL end
  local by = {}
  for _, r in ipairs(list) do by[r.id] = r.c end
  for _, m in ipairs(moves) do
    local c = by[m.id]
    if m.move then c:move_to_screen(s) end
    c:geometry(m.geo)
    c:raise()
  end
end

-- ^W z: hide the line's floating clients, or show the hidden ones again
function M.stash()
  local t = require("vimado.aux").primary_tag(screen_of())
  if not t then return modal.FAIL end
  local list = {}
  for _, c in ipairs(t:clients()) do list[#list + 1] = record(c) end
  local action, ids = floatlayer.stash(list)
  if not action then return modal.FAIL end
  local want = {}
  for _, id in ipairs(ids) do want[id] = true end
  local first
  for _, r in ipairs(list) do
    if want[r.id] then
      local c = r.c
      if action == "hide" then
        c.vimado_stashed = true
        c.hidden = true
      else
        c.vimado_stashed = nil
        c.hidden = false
        first = first or c
      end
    end
  end
  if first then activate(first) end
  -- awful's taglist doesn't watch c.hidden (as vimado/modes/operate.lua)
  t:emit_signal("property::urgent")
end

-- a client the restart kept stashed (vimado/liner.lua restore)
function M.restash(c)
  c.vimado_stashed = true
  c.hidden = true
end

return M
