-- vimado/insert.lua — the insert keys' runtime (#192, ADR 0012): open the launcher,
-- then place the next client that appears where vimado/placement says. One
-- launch is armed at a time: a one-shot `manage` hook that claims the first
-- app client. It lives as long as the launcher: rofi cancelled (exit 1) or
-- the next mode entry disarms it, rofi done (exit 0) leaves placement.WINDOW
-- seconds, and a launcher with no process to watch (launcher_cmd, the native
-- menu) gets that window at once. Runtime: requires awful.
local awful = require("awful")
local gears = require("gears")
local naughty = require("naughty")
local document = require("vimado.document")
local placement = require("vimado.placement")

local M = {}

local pending  -- { target = { line, after? }, screen, timer }
local on_manage, on_modal

local function disarm()
  if not pending then return end
  client.disconnect_signal("manage", on_manage)
  awesome.disconnect_signal("vimado::modal", on_modal)
  -- stop() raises on a timer that never started (rofi cancelled)
  if pending.timer.started then pending.timer:stop() end
  pending = nil
end

-- cmd: vimado/modes/cmd (its snapshot)
local function place(cmd, c, p)
  local s, target = p.screen, p.target
  if c.screen ~= s then c.screen = s end
  local t = s.tags[target.line]
  if not t then return end
  c:tags({ t })
  -- an empty line (o / O) comes into view; a multi-tag view stays as it is
  if not t.selected then t:view_only() end
  local doc, _, by_id = cmd.snapshot(s)
  local order = {}
  for _, w in ipairs(document.words(doc, target.line)) do order[#order + 1] = w.id end
  for _, id in ipairs(placement.swaps(order, c.window, target.after)) do
    if by_id[id] then c:swap(by_id[id]) end
  end
  c:emit_signal("request::activate", "vimado.insert", { raise = true })
end

-- kind: a A I o O. Arms the placement, then opens the launcher; the caller's
-- mode has left (exit = true) so rofi can grab the keyboard.
function M.launch(cmd, kind)
  local s = client.focus and client.focus.screen or awful.screen.focused()
  local doc, cur = cmd.snapshot(s)
  local target = placement.target(doc, cur, kind)
  if not target then
    naughty.notify { title = "insert", text = "no empty line " .. (kind == "o" and "below" or "above") }
    return
  end
  disarm()
  local p = { target = target, screen = s }
  -- started when the launcher is done, not now
  p.timer = gears.timer { timeout = placement.WINDOW, single_shot = true, callback = disarm }
  pending = p
  on_modal = function(event) if event == "enter" then disarm() end end
  awesome.connect_signal("vimado::modal", on_modal)
  on_manage = function(c)
    if pending ~= p then return end
    if not placement.eligible({ class = c.class, type = c.type }) then return end
    disarm()
    if s.valid then place(cmd, c, p) end
  end
  client.connect_signal("manage", on_manage)
  require("vimado.launcher").open(function(event, ok)
    if pending ~= p then return end
    if placement.on_launcher(event, ok) == "disarm" then disarm() else p.timer:again() end
  end)
end

return M
