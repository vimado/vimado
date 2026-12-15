-- vimado/insert.lua — the insert keys' runtime (#192, ADR 0012): open the launcher,
-- then place the client the pick starts where vimado/placement says. One
-- launch is armed at a time: a one-shot `manage` hook. The launcher spawns
-- the app itself (#248), so the hook claims only that pid, a child of it or
-- its startup id (placement.claims), for placement.WINDOW seconds after the
-- pick; once the app exits 0 (a hand-off to its running instance, #264), the
-- first app client. Escape (or the next mode entry) disarms it. A
-- launcher_cmd has no pid to give: its window claims the first app client
-- while it runs and for placement.WINDOW seconds after it exits 0; any other
-- exit disarms. The launcher also
-- lists the windows (#282): a picked one is placed at once
-- (vimado/modes/operate's place). A role launched without an insert key
-- (s{role}, #265) arms the claim with no place: routing is normal's, but a
-- macro replay (#281) still waits for it. Each armed launch ends with
-- awesome "vimado::launch" ("placed" | "cancel"), and M.busy() is true until
-- then. Runtime: requires awful.
local awful = require("awful")
local gears = require("gears")
local document = require("vimado.document")
local placement = require("vimado.placement")
local compat = require("vimado.compat")

local M = {}

local pending  -- { target = { line, after?, insert? }, screen, timer }
local on_manage, on_modal

local ancestors = require("vimado.spawn").ancestors

-- outcome: "placed" (its client came) or "cancel" (the default)
local function disarm(outcome, from_timer)
  if not pending then return end
  client.disconnect_signal(compat.signal("manage"), on_manage)
  awesome.disconnect_signal("vimado::modal", on_modal)
  -- stop() raises on a timer that never started (cancelled before a pick); a single_shot
  -- timer stops itself after its callback, so stopping it there logs "timer not started"
  if not from_timer and pending.timer.started then pending.timer:stop() end
  pending = nil
  awesome.emit_signal("vimado::launch", outcome or "cancel")
end

-- is a launch armed, its client not yet come? (a macro replay waits, #281)
function M.busy() return pending ~= nil end

-- cmd: vimado/modes/cmd (its snapshot)
local function place(cmd, c, p)
  local s, target = p.screen, p.target
  if c.screen ~= s then c.screen = s end
  -- o / O open their line once the client is there: a cancelled launch
  -- leaves no empty line behind (ADR 0015)
  -- lines may have come or gone while the launcher was open: the target is
  -- the tag kept at launch, else a line made where it was
  local t = not target.insert and p.tag and p.tag.activated and p.tag or nil
  if not t then
    local liner = require("vimado.liner")
    local live = p.anchor and p.anchor.activated and p.anchor or nil
    -- o / O join the cursor line's paragraph (#229)
    t = liner.insert(s, placement.insert_at(target.line, p.off, live and live.index, #s.tags),
      { ink = live and liner.ink(live) or nil })
  end
  if not t then return end
  target.line = t.index
  c:tags({ t })
  -- an empty line (o / O) comes into view; a multi-tag view stays as it is
  if not t.selected then t:view_only() end
  local doc, _, by_id = cmd.snapshot(s)
  local order = {}
  for _, w in ipairs(document.words(doc, target.line)) do order[#order + 1] = w.id end
  for _, id in ipairs(placement.swaps(order, compat.client_id(c), target.after)) do
    if by_id[id] then c:swap(by_id[id]) end
  end
  c:emit_signal("request::activate", "vimado.insert", { raise = true })
end

-- kind: a A I o O, or nil (a role's launch: claim only, no place). Arms the placement, then opens the launcher; the caller's
-- mode has left (exit = true) so the palette gets the keys. start(opts)
-- replaces the launcher (the launch substate's role, #265): it takes
-- vimado/launcher.open's on_spawn / on_cancel (on_window it may ignore).
function M.launch(cmd, kind, start)
  local s = client.focus and client.focus.screen or awful.screen.focused()
  disarm()
  local p = { screen = s }
  if kind then
    local doc, cur = cmd.snapshot(s)
    local target = placement.target(doc, cur, kind)
    p.target, p.tag, p.anchor, p.off = target, s.tags[target.line], s.tags[cur.line], target.line - cur.line
  end
  -- started at the pick, not now
  p.timer = gears.timer { timeout = placement.WINDOW, single_shot = true, callback = function() disarm(nil, true) end }
  pending = p
  -- the launcher's own query normal mode (C-f, #251) is still this launch
  on_modal = function(event, info)
    if event == "enter" and not (info and info.mode == require("vimado.linenormal").MODE) then disarm() end
  end
  awesome.connect_signal("vimado::modal", on_modal)
  on_manage = function(c)
    -- nothing is launched before the pick
    if pending ~= p or not p.launched then return end
    if not placement.eligible({ type = c.type, class = c.class }) then return end
    if not placement.claims(p, { pid = c.pid, startup_id = c.startup_id, ancestors = ancestors(c.pid) }) then
      return
    end
    disarm("placed")
    if p.target and s.valid then place(cmd, c, p) end
  end
  client.connect_signal(compat.signal("manage"), on_manage)
  start = start or require("vimado.launcher").open
  start{
    on_spawn = function(pid, snid, launcher)
      if pending ~= p then return end
      p.launched, p.pid, p.snid, p.launcher = true, pid, snid, launcher
      -- a launcher_cmd's window starts at its exit (a pick takes its time)
      if not launcher then p.timer:again() end
      -- a hand-off, or a launcher_cmd's pick or quit (#264)
      require("vimado.spawn").on_exit(pid or launcher, function(reason, code)
        if pending ~= p then return end
        local what = placement.exited(p, reason, code)
        if what == "handoff" then p.handoff = true
        elseif what == "start" then p.timer:again()
        elseif what == "cancel" then disarm() end
      end)
    end,
    on_cancel = function() if pending == p then disarm() end end,
    -- a window picked instead (#282): it goes to the same place now, with
    -- an undo on normal's stack; a no-op records nothing
    on_window = function(c, copy)
      if pending ~= p then return end
      disarm("placed")
      if not s.valid then return end
      local undo = cmd.operate("place", { kind = kind, id = compat.client_id(c), copy = copy or nil })
      if undo then require("vimado.modes").record_undo(undo) end
    end,
  }
end

return M
