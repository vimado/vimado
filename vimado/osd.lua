-- vimado/osd.lua — volume / brightness OSD (#83): one wibox, reused and moved
-- to the focused screen on each key press, hidden ~1.5 s after the last.
-- Styling: the design's OSD card, a Progress in the Notification frame (vimado.gauge).
-- volume(action) / brightness(action) change the level, then show it.
local awful = require("awful")
local wibox = require("wibox")
local gears = require("gears")
local palette = require("vimado.palette")
local skin = require("vimado.skin")
local gauge = require("vimado.gauge")
local media = require("vimado.media")
local ui = require("vimado.ui")

local M = {}

M.TIMEOUT = 1.5

local box, parts, timer  -- built on first show (parse-safe module body)

local function build()
  local st = gauge.style(palette.skin, palette.role)
  local scale = palette.metrics.chrome_scale
  local shape = st.pill and gears.shape.rounded_bar or gears.shape.rectangle
  local name = wibox.widget{ font = palette.fonts.mono_sm, widget = wibox.widget.textbox }
  -- a fixed readout width, so the track doesn't jump between 5%, 100% and mute
  local value = wibox.widget{ font = palette.fonts.mono_sm, align = "right", forced_width = palette.px(40),
    widget = wibox.widget.textbox }
  local bar = wibox.widget{
    max_value = 100, value = 0,
    forced_height = palette.px(st.track_h),
    background_color = st.track, color = st.fill,
    border_width = st.border_w * scale, border_color = st.border,
    shape = shape, bar_shape = shape,
    widget = wibox.widget.progressbar,
  }
  -- a progressbar fills its whole box: place keeps the track height
  local track = wibox.widget{ bar, valign = "center", content_fill_horizontal = true, widget = wibox.container.place }
  local gap = palette.px(8)
  local body = st.name_above
    and wibox.widget{  -- manga: name, then track + readout
      name,
      { nil, track, { value, left = gap, widget = wibox.container.margin }, layout = wibox.layout.align.horizontal },
      spacing = palette.px(4), layout = wibox.layout.fixed.vertical,
    }
    or wibox.widget{   -- nahui: name + readout, then track
      { name, nil, value, layout = wibox.layout.align.horizontal },
      track,
      spacing = palette.px(4), layout = wibox.layout.fixed.vertical,
    }
  local frame = wibox.widget{
    {
      { body, margins = palette.px(12), widget = wibox.container.margin },
      bg = st.bg, widget = wibox.container.background,
    },
    margins = palette.px(st.frame_w), color = st.frame, widget = wibox.container.margin,
  }
  local shadow = st.shadow > 0
  box = wibox{
    visible = false, ontop = true, type = "notification", input_passthrough = true,
    bg = shadow and "#00000000" or st.bg,  -- the shadow's corners show the desk
    widget = shadow and ui.hard_shadow(frame, palette.px(st.shadow)) or frame,
  }
  parts = { name = name, value = value, bar = bar, st = st }
  timer = gears.timer{ timeout = M.TIMEOUT, single_shot = true, callback = function() box.visible = false end }
end

local function span(color, text)
  return "<span foreground='" .. color .. "'>" .. ui.esc(text) .. "</span>"
end

function M.visible() return box ~= nil and box.visible end

function M.hide()
  if box then timer:stop(); box.visible = false end
end

-- kind: "volume" | "brightness"; level 0..100; muted only for volume.
-- hold: stay up until hide() (MCP's vimado_ui, to look at it)
function M.show(kind, level, muted, hold)
  if not box then build() end
  local st = parts.st
  parts.name.markup = span(st.name_fg, skin.text(palette.skin, "osd_" .. kind))
  parts.value.markup = span(st.value_fg, muted and skin.text(palette.skin, "osd_muted") or (level .. "%"))
  parts.bar.value = level
  parts.bar.color = muted and st.fill_muted or st.fill

  local s = awful.screen.focused()
  local width = palette.px(260)
  local _, height = wibox.widget.base.fit_widget(
    wibox.widget.base.no_parent_I_know_what_I_am_doing,
    { screen = s, dpi = s.dpi }, box.widget, width, s.workarea.height)
  -- screen first: RandR may have replaced the one the box last sat on
  box.screen, box.width, box.height = s, width, height
  awful.placement.bottom(box, { parent = s, honor_workarea = true, margins = { bottom = palette.px(96) } })
  box.visible = true
  if hold then timer:stop() else timer:again() end
end

-- change, then show what landed; unreadable output (no mixer) shows nothing
function M.volume(action)
  require("vimado.widgets.volume").change(action, function()
    awful.spawn.easy_async_with_shell(media.VOLUME_STATE, function(out)
      local v = gauge.volume(out)
      if v then M.show("volume", v.level, v.muted) end
    end)
  end)
end

-- without brightnessctl or a backlight device the read fails: no OSD
function M.brightness(action)
  awful.spawn.easy_async_with_shell(media.brightness(action) .. " && " .. media.BRIGHTNESS_GET, function(out)
    local level = gauge.brightness(out)
    if level then M.show("brightness", level) end
  end)
end

return M
