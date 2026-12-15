-- vimado/scratchpad.lua — scratchpads (#287) at runtime: toggle(name) spawns
-- the entry's window, shows and focuses it on the focused screen, or hides
-- it when it is shown and focused there, or (hide_on_unfocus, #459) when
-- another client takes the focus from it. A claimed client carries
-- c.vimado_scratch (its instance key): the document snapshot, the minimap,
-- operators and line titles skip it, so it is never a word. Rules live in
-- vimado/scratch.lua (pure).
local awful = require("awful")
local T = require("vimado.skin").t
local gears = require("gears")
local beautiful = require("beautiful")
local aux = require("vimado.aux")
local palette = require("vimado.palette")
local scratch = require("vimado.scratch")
local spawn = require("vimado.spawn")
local compat = require("vimado.compat")

local M = {}

-- how long a spawn waits for its window: a tmux attach or a cold app can
-- take longer than the insert keys' launch window
M.WINDOW = 10

local instances = {}  -- instance key -> client
local pending = {}    -- { key, entry, pid?, snid?, timer }
local connected = false
-- scratch clients that have had the focus since they were last shown: only
-- those hide on unfocus, so one still waiting for it (spawn, restart) stays
local armed = setmetatable({}, { __mode = "k" })
local queued = false
-- a persisted awful property reads "" on every other client, so it can't be
-- the vimado_scratch field itself (the word filters test that for truth)
local PERSIST = "vimado_scratch_key"
-- c.hidden, which awesome.restart() drops (#476)
local HIDDEN = "vimado_scratch_hidden"

local function entry_of(name)
  local e = (require("vimado.config").scratch or {})[name]
  return e and scratch.entry(e)
end

local function place(c, e, s)
  local g = scratch.geometry(e, s.workarea, palette.px, c.border_width or beautiful.border_width or 0)
  c:geometry(g)
end

local function show(c, e, s)
  if c.screen ~= s then c:move_to_screen(s) end
  local t = aux.primary_tag(s)
  if not e.sticky and t then c:move_to_tag(t) end
  c.hidden, c.minimized = false, false
  place(c, e, s)
  c:emit_signal("request::activate", "vimado.scratch", { raise = true })
  -- already focused (shown on another screen): no focus signal comes
  if client.focus == c then armed[c] = true end
end

local function drop(p)
  for i, q in ipairs(pending) do
    if q == p then table.remove(pending, i); break end
  end
end

-- what a claim sets on the window, and a restart sets again
local function apply(c, e)
  c.floating, c.ontop, c.sticky, c.skip_taskbar = true, e.ontop, e.sticky, true
  if e.opacity then c.opacity = e.opacity end
end

local function adopt(c, p, s)
  local e = p.entry
  instances[p.key] = c
  -- the field the word filters read, and PERSIST to keep it across
  -- awesome.restart()
  c.vimado_scratch = p.key
  apply(c, e)
  awful.client.property.set(c, PERSIST, p.key)
  c:emit_signal("property::vimado_scratch")
  show(c, e, s.valid and s or c.screen)
end

local function on_manage(c)
  -- a scratch window of the last run (awesome.restart() remanages them)
  local kept = awful.client.property.get(c, PERSIST)
  if kept and kept ~= "" then
    c.vimado_scratch, instances[kept] = kept, c
    -- awesome.restart() keeps floating but not ontop / sticky / opacity
    local e = entry_of(kept:match("^[^@]*"))
    if e then apply(c, e) end
    if awful.client.property.get(c, HIDDEN) then c.hidden = true end
    -- one focused across the restart gets no focus signal as a scratch
    gears.timer.delayed_call(function()
      if c.valid and client.focus == c then armed[c] = true end
    end)
    return
  end
  for _, p in ipairs(pending) do
    local info = { pid = c.pid, startup_id = c.startup_id, class = c.class, instance = c.instance,
                   ancestors = spawn.ancestors(c.pid) }
    if scratch.claims(p.entry, p, info) then
      drop(p)
      p.timer:stop()
      adopt(c, p, p.screen)
      return
    end
  end
end

local function on_unmanage(c)
  if c.vimado_scratch and instances[c.vimado_scratch] == c then instances[c.vimado_scratch] = nil end
end

local function hide(c)
  armed[c] = nil
  c.hidden = true
end

-- on the next main loop turn, against the focus as it is then: a focus that
-- only flickered away is back by now
local function check()
  queued = false
  local to, mode = client.focus, require("vimado.modes").info() ~= nil
  for key, c in pairs(instances) do
    local e = c.valid and armed[c] and entry_of(key:match("^[^@]+"))
    if e and scratch.hides(e, c, to, mode) then hide(c) end
  end
end

local function on_focus(c)
  if c.vimado_scratch then armed[c] = true end
  if queued or not next(armed) then return end
  queued = true
  gears.timer.delayed_call(check)
end

-- kept as it changes, whoever changes it
local function on_hidden(c)
  if c.vimado_scratch then awful.client.property.set(c, HIDDEN, c.hidden) end
end

local function connect()
  if connected then return end
  connected = true
  client.connect_signal(compat.signal("manage"), on_manage)
  client.connect_signal(compat.signal("unmanage"), on_unmanage)
  client.connect_signal("focus", on_focus)
  client.connect_signal("property::hidden", on_hidden)
end

-- at startup, before clients are managed: vimado_scratch and hidden survive
-- awesome.restart() as X properties, so the last run's scratch windows
-- stay scratch (and off the words), and the hidden ones stay hidden
function M.init()
  awful.client.property.persist(PERSIST, "string")
  awful.client.property.persist(HIDDEN, "boolean")
  connect()
end

-- name: an entry of the `scratch` knob
function M.toggle(name)
  local e = entry_of(name)
  if not e then return end
  connect()
  local s = awful.screen.focused()
  local t = aux.primary_tag(s)
  local label = scratch.label(t and t.index or 1, t and t.vimado_name)
  local key = scratch.instance_key(name, e, label)
  local c = instances[key]
  if c and not c.valid then instances[key], c = nil, nil end
  local st = c and { visible = not c.hidden and not c.minimized and c:isvisible(),
                     focused = client.focus == c, here = c.screen == s }
  local what = scratch.action(st)
  if what == "hide" then
    hide(c)
  elseif what == "show" then
    show(c, e, s)
  else
    for _, p in ipairs(pending) do if p.key == key then return end end  -- already starting
    local pid, snid = spawn.spawn(scratch.command(e, label))
    if type(pid) ~= "number" then
      require("vimado.compat").notify({ title = T("t_scratch"):format(name), text = tostring(pid) })
      return
    end
    local p = { key = key, entry = e, pid = pid, snid = snid, screen = s }
    p.timer = gears.timer { timeout = M.WINDOW, single_shot = true, callback = function() drop(p) end }
    p.timer:start()
    pending[#pending + 1] = p
  end
end

return M
