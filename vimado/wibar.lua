-- vimado/wibar.lua — vimado top bar.
local awful = require("awful")
local wibox = require("wibox")
local gears = require("gears")
local palette = require("vimado.palette")
local glyphs = require("vimado.glyphs")
local ink = require("vimado.ink")
local layouts = require("vimado.layouts")
local sysmon = require("vimado.widgets.sysmon")
local volume = require("vimado.widgets.volume")
local clockw = require("vimado.widgets.clock")

local W = {}

local function launcher_button(open_cb)
  local bg = wibox.widget{
    { { markup = "▣", font = palette.fonts.mono, widget = wibox.widget.textbox },
      left = 10, right = 10, widget = wibox.container.margin },
    bg = ink.current().color, fg = palette.paper,
    widget = wibox.container.background }
  ink.subscribe(function(s) bg.bg = s.color end)
  bg:buttons(gears.table.join(awful.button({}, 1, function() open_cb() end)))
  return bg
end

local function layoutbox(s)
  local box = wibox.widget{ widget = wibox.widget.textbox, font = palette.fonts.mono }
  local function upd()
    local l = awful.layout.get(s)
    box.markup =
      "<span foreground='"..palette.paper.."'>"..layouts.glyph(l).."</span> "..
      "<span foreground='"..palette.ink_4.."' font='"..palette.fonts.mono_sm.."'>"..layouts.label(l).."</span>"
  end
  s:connect_signal("tag::history::update", upd)
  tag.connect_signal("property::layout", upd)
  upd()
  local wrap = wibox.widget{
    { box, left = 12, right = 12, widget = wibox.container.margin },
    widget = wibox.container.background }
  wrap:buttons(gears.table.join(
    awful.button({}, 1, function() awful.layout.inc(1, s) end),
    awful.button({}, 3, function() awful.layout.inc(-1, s) end)))
  return wrap
end

local function build_taglist(s)
  return awful.widget.taglist{
    screen = s,
    filter = awful.widget.taglist.filter.all,
    buttons = gears.table.join(
      awful.button({}, 1, function(t) t:view_only() end),
      awful.button({}, 3, awful.tag.viewtoggle)),
    layout = { spacing = 0, layout = wibox.layout.fixed.horizontal },
    widget_template = {
      -- not "text_role": awful.widget.common overwrites that with t.name after
      -- the callbacks, which dropped the index glyph
      { { id = "label", widget = wibox.widget.textbox },
        left = 6, right = 6, widget = wibox.container.margin },
      id = "background_role", widget = wibox.container.background,
      create_callback = function(self, t, index)
        self.render = function()
          local tb = self:get_children_by_id("label")[1]
          local sel = t.selected
          local occ = #t:clients() > 0
          local accent = ink.current().color
          local col = sel and accent or (occ and palette.paper or palette.ink_4)
          local num = "<span foreground='"..col.."'>"..(glyphs.tags[index] or tostring(index)).."</span>"
          tb.markup = num.." <span foreground='"..(sel and palette.ink or col).."'>"..t.name.."</span>"
          self.bg = sel and palette.paper or palette.ink
        end
        self.render()
      end,
      -- index/t are captured at create time; safe because the 9-tag set is static
      update_callback = function(self) self.render() end,
    },
  }
end

local function build_tasklist(s)
  return awful.widget.tasklist{
    screen = s,
    filter = awful.widget.tasklist.filter.focused,
    layout = { layout = wibox.layout.flex.horizontal },
    widget_template = {
      { { id = "text_role", widget = wibox.widget.textbox },
        left = 12, right = 12, widget = wibox.container.margin },
      id = "background_role", widget = wibox.container.background,
    },
  }
end

function W.setup(s, opts)
  opts = opts or {}
  s.mytaglist  = build_taglist(s)
  s.mytasklist = build_tasklist(s)

  local right = wibox.widget{
    sysmon.cpu(), sysmon.mem(), sysmon.gpu(), sysmon.net(), volume(),
    wibox.widget.systray(), clockw(),
    spacing = 0, layout = wibox.layout.fixed.horizontal }

  s.mywibar = awful.wibar{ position = "top", screen = s,
    height = palette.metrics.wibar_height, bg = palette.ink, fg = palette.paper }

  s.mywibar:setup{
    layout = wibox.layout.align.horizontal,
    { launcher_button(opts.on_launcher or function() end),
      s.mytaglist, layoutbox(s),
      layout = wibox.layout.fixed.horizontal },
    s.mytasklist,
    right,
  }
  return s.mywibar
end

return W
