-- vimado/zenmode.lua — zen mode at runtime (#331, vimado/zen.lua): holds the
-- state, answers on(s), and signals vimado::zen (s, on) for each screen whose
-- zen changed: Zz, or a line switch in scope `line`. vimado/revealer.lua hides
-- and reveals the bars, vimado/init.lua sizes the client strips, the keyhint
-- and the wallpaper follow. The flags survive awesome.restart() through
-- vimado/liner.lua's document (vimado/docstate.lua): t.vimado_zen per line, the
-- global flag on every screen.
local awful = require("awful")
local gears = require("gears")
local config = require("vimado.config")
local zen = require("vimado.zen")
local aux = require("vimado.aux")

local M = {}

local st
local last = setmetatable({}, { __mode = "k" })  -- screen -> its zen as last signalled
local queued = false

function M.on(s)
  if not st or not (s and s.valid) then return false end
  local t = aux.primary_tag(s)
  return zen.on(st, t and t.vimado_zen)
end

-- the global flag, for vimado/liner.lua's save
function M.global() return st and st.global end

local function sync()
  queued = false
  for s in screen do
    local on = M.on(s)
    if (last[s] or false) ~= on then
      last[s] = on
      awesome.emit_signal("vimado::zen", s, on)
    end
  end
end

-- a line switch lands mid tag change: look once it settled
local function queue()
  if queued then return end
  queued = true
  gears.timer.delayed_call(sync)
end

-- Zz: flip zen on s (the focused screen): the global flag, or s's primary line's
function M.toggle(s)
  if not st then return end
  s = s or awful.screen.focused()
  local t = s and aux.primary_tag(s)
  local flag = zen.toggle(st, t and t.vimado_zen)
  if flag ~= nil and t then t.vimado_zen = flag end
  sync()
end

-- restored: the global flag a restart kept (vimado/liner.lua), or nil
function M.setup(restored)
  if st then return end
  st = zen.new(config.zen, restored)
  if st.scope == "line" then
    tag.connect_signal("property::selected", queue)
    tag.connect_signal("property::index", queue)
  end
  screen.connect_signal("added", queue)
  queue()
end

return M
