-- vimado/widgets/usercell.lua — a `cells` entry (#655) drawn in the top bar
-- or the gutter, polled on a timer of its own. The runner (vimado/usercells.lua)
-- reports every run to vimado/widgets/watchers and runs the user's fn / parse
-- guarded (vimado/guard.lua): a raise keeps the last value, logged each time,
-- toasted once per site. Runtime.
local awful = require("awful")
local gears = require("gears")
local wibox = require("wibox")
local draw = require("vimado.draw")
local guard = require("vimado.guard")
local palette = require("vimado.palette")
local parse = require("vimado.widgets.parse")
local sysmon = require("vimado.widgets.sysmon")
local ui = require("vimado.ui")
local usercells = require("vimado.usercells")
local watchers = require("vimado.widgets.watchers")

local M = {}

local function esc(s) return gears.string.xml_escape(s) end
local function span(col, s) return "<span foreground='" .. col .. "'>" .. s .. "</span>" end

-- spec, where ("wibar" | "sidebar"), s, show -> control { pause, resume, stop }
local function start(spec, where, s, show)
  -- "cells.mpd.parse (/home/me/.config/vimado/config.lua:12)": the toast's and the log's site
  local sites = {}
  for _, field in ipairs{ "fn", "parse" } do
    if spec[field] then sites[field] = guard.site(spec[field], ("cells.%s.%s"):format(spec.name, field)) end
  end
  local h = watchers.add{ name = spec.name, bar = where, screen = s,
    command = usercells.what(spec, sites.fn),
    interval = spec.interval or usercells.DEFAULT_INTERVAL,
    -- the user's output may be theirs (a track, a mail count): MCP's private tier
    private = true }
  local r = usercells.runner(spec, {
    spawn = function(argv, cb) return awful.spawn.easy_async(argv, cb) end,
    watcher = h,
    guard = function(fn, field) return guard.wrap(fn, nil, { title = "vimado · cells", site = sites[field] }) end,
    show = show,
    push = function(ring, level) parse.spark_push(ring, level, usercells.SPARK_N) end,
  })
  local timer = gears.timer{ timeout = spec.interval or usercells.DEFAULT_INTERVAL, callback = r.tick }
  local c = { paused = false }
  function c.pause()
    c.paused = true
    if timer.started then timer:stop() end
  end
  function c.resume()
    if r.dead or not c.paused then return end
    c.paused = false
    r.tick()
    timer:start()
  end
  function c.stop() c.pause(); r.stop() end
  c.paused = true
  c.resume()
  return c, r
end

-- the level sparkline (the nahui cpu's .wm-spark: 2px bars 1px apart, 12px,
-- accent), hidden until a parse returns a level
local function sparkline(rings)
  local ht = palette.px(12)
  local w = draw.spark{ n = usercells.SPARK_N, bar = palette.px(2), gap = palette.px(1), height = ht,
    name = "vimado.usercell.spark",
    color = function() return palette.role.accent end,
    heights = function() return parse.spark_heights(rings.ring or {}, ht) end }
  local box = wibox.widget{ w, valign = "center", widget = wibox.container.place }
  box.visible = false
  return box, w
end

-- the top bar's cell: nahui a tracked caps label, the sparkline and the value
-- (its sys cells' .wm-widget); manga the sparkline and the value (as its kbd
-- chip). o: the bar's slot opts (undo, fx: the focused-screen look that dims
-- another screen's values, #519).
function M.bar(s, spec, o)
  local role, manga = palette.role, palette.skin == "manga"
  local fg = manga and role.wibar_fg or role.fg_1
  local val = wibox.widget{ font = manga and palette.fonts.mono_xs or palette.fonts.shell_sm,
    markup = span(fg, "--"), widget = wibox.widget.textbox }
  local rings = {}
  local spark, sparkw = sparkline(rings)
  local row = wibox.widget{ spacing = palette.px(5), layout = wibox.layout.fixed.horizontal }
  if not manga then
    local lbl = wibox.widget{ font = palette.fonts.shell_2xs, widget = wibox.widget.textbox }
    ui.set_caps(lbl, span(role.fg_3, esc(spec.name:upper())), 690) -- letter-spacing .1em of 9px
    row:add(lbl)
  end
  row:add(spark, val)
  local cell = wibox.widget{
    { row, valign = "center", widget = wibox.container.place },
    left = palette.pad(manga and 8 or 10), right = palette.pad(manga and 8 or 10),
    widget = wibox.container.margin }
  local last
  local function paint()
    if not last then return end
    local col = last.alert and role.accent or fg
    local d = o.fx and o.fx.look and o.fx.look.dim
    if d then col = d end
    val.markup = span(col, esc(last.text))
  end
  if o.fx then o.fx.on(paint) end
  local c, r = start(spec, "wibar", s, function(res, ring)
    last = res
    paint()
    if res.level then
      rings.ring = ring
      spark.visible = true
      sparkw:redraw()
    end
  end)
  rings.ring = r.ring
  o.undo[#o.undo + 1] = c.stop
  return cell
end

-- the gutter's cell: a sys cell (label over value, vimado/widgets/sysmon.cell),
-- paused while the gutter is hidden, stopped when it rebuilds
function M.gutter(s, spec, horiz, trash, pause)
  local w, cell = sysmon.cell(spec.name, horiz)
  local c = start(spec, "sidebar", s, function(res) cell.show(esc(res.text), res.alert) end)
  trash[#trash + 1] = c.stop
  pause[#pause + 1] = function(hidden) if hidden then c.pause() else c.resume() end end
  return w
end

return M
