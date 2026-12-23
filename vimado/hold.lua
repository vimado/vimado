-- vimado/hold.lua — long press on the chrome (#575): a held button 1 runs the
-- target's right- (or middle-) click action. Runtime; the timing is
-- vimado/longpress.lua. With long press off (`long_press`, "auto" = touch and
-- tv densities) every target keeps its plain awful.button, run on press.
-- With it on, a press grabs the pointer until it ends: a release runs the
-- click, a still hold past longpress.DELAY the long action, a move past the
-- slop the drag (if any; otherwise nothing, so a finger can slide off).
local awful = require("awful")
local gears = require("gears")
local config = require("vimado.config")
local palette = require("vimado.palette")
local longpress = require("vimado.longpress")
local luacompat = require("vimado.luacompat")

local H = {}

-- the press being held: { click, long, opts, args }. Nested targets (a
-- minimap cell in its tag row) get one press each, outermost first; while
-- `fresh` (the same event), an inner one takes the press over
local held

function H.on() return longpress.enabled(config.long_press, config.density) end

-- track one press of button 1 from now. click, long and opts.drag get the
-- extra args (the tag, the client); opts.now: click already ran on press.
-- Every outcome runs after the grab ends, so it may start its own (a move).
function H.press(click, long, opts, ...)
  opts = opts or {}
  local this = { click = click, long = long, opts = opts, args = luacompat.pack(...) }
  if held and held.fresh then
    this.fresh = true
    held = this
    return
  end
  local function call(f, h)
    if f then f(luacompat.unpack(h.args, 1, h.args.n)) end
  end
  -- another grab holds the pointer (a drag in progress): a plain click
  if mousegrabber.isrunning() then
    if not opts.now then call(click, this) end
    return
  end
  this.fresh = true
  held = this
  gears.timer.delayed_call(function() if held then held.fresh = false end end)
  local at = mouse.coords()
  local st = longpress.feed(longpress.IDLE, { "press", at.x, at.y }, longpress.slop(palette.metrics.hit_min))
  local timer
  -- `fired`: gears' single_shot handler stops the timer after this callback, so a
  -- stop here would make that one log "timer not started" (#752)
  local function settle(outcome, fired)
    if timer and not fired and timer.started then timer:stop() end
    local h = held
    held = nil
    if not h then return end
    h.fresh = false
    if outcome == "click" and not h.opts.now then call(h.click, h)
    elseif outcome == "long" then call(h.long, h)
    elseif outcome == "drag" then call(h.opts.drag, h) end
    awesome.emit_signal("vimado::long_press", outcome)
  end
  timer = gears.timer{ timeout = longpress.DELAY / 1000, single_shot = true, autostart = true,
    callback = function()
      local outcome
      st, outcome = longpress.feed(st, { "timeout" })
      if outcome then
        mousegrabber.stop()
        settle(outcome, true)
      end
    end }
  mousegrabber.run(function(m)
    local outcome
    if not m.buttons[1] then
      st, outcome = longpress.feed(st, { "release", m.x, m.y })
    else
      st, outcome = longpress.feed(st, { "move", m.x, m.y })
    end
    if not outcome then return true end
    -- ending a grab from inside its own callback: return false, then act
    gears.timer.delayed_call(settle, outcome)
    return false
  end, "left_ptr")
end

-- button 1 for a target whose button 3 (or 2) runs `long`: off, exactly
-- awful.button({}, 1, click); on, click moves to the release (or stays on
-- the press with opts.now) and a long press runs `long`
function H.button(click, long, opts)
  if not H.on() then return awful.button({}, 1, click) end
  opts = opts or {}
  return awful.button({}, 1, function(...)
    if opts.now then click(...) end
    H.press(click, long, opts, ...)
  end)
end

return H
