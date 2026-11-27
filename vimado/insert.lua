-- vimado/insert.lua — the insert keys' runtime (#192, ADR 0012): open the launcher,
-- then place the next client that appears where vimado/placement says. One
-- launch is armed at a time: a one-shot `manage` hook that claims the first
-- app client and gives up after placement.TIMEOUT (a cancelled rofi leaves
-- nothing armed for long). Runtime: requires awful.
local awful = require("awful")
local gears = require("gears")
local document = require("vimado.document")
local placement = require("vimado.placement")

local M = {}

local pending  -- { target = { line, after? }, screen, timer }
local on_manage

local function disarm()
  if not pending then return end
  client.disconnect_signal("manage", on_manage)
  pending.timer:stop()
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
  if not target then return end
  disarm()
  local p = { target = target, screen = s }
  p.timer = gears.timer { timeout = placement.TIMEOUT, single_shot = true, callback = disarm }
  p.timer:start()
  pending = p
  on_manage = function(c)
    if pending ~= p then return end
    if not placement.eligible({ class = c.class, type = c.type }) then return end
    disarm()
    if s.valid then place(cmd, c, p) end
  end
  client.connect_signal("manage", on_manage)
  require("vimado.launcher").open()
end

return M
