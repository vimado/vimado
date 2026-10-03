-- vimado/sidebar.lua — vimado aux wibar (mockup .awm-sidebar): a 32px paper
-- column on the left with tag indexes, sys widgets and a rotated player.
-- On portrait screens it becomes a bottom row (vimado.aux decides). mod+b
-- toggles it; the top wibar then lists all tags instead of the viewed ones.
local awful = require("awful")
local wibox = require("wibox")
local gears = require("gears")
local palette = require("vimado.palette")
local config = require("vimado.config")
local ink = require("vimado.ink")
local aux = require("vimado.aux")
local sysmon = require("vimado.widgets.sysmon")
local volume = require("vimado.widgets.volume")
local mpd = require("vimado.widgets.mpd")

local S = {}

local function esc(s) return gears.string.xml_escape(s) end
local function span(col, s)
  return "<span foreground='"..col.."'>"..s.."</span>"
end

-- n-char cap for rotated tag names (.side-name max-height: 5ch)
local function clip(s, n)
  if utf8.len(s) <= n then return s end
  return s:sub(1, utf8.offset(s, n) - 1) .. "…"
end

-- 1.5px ink rule between sections (border-top / border-left)
local function section(w, horiz)
  return wibox.widget{ w,
    top = horiz and 0 or 2, left = horiz and 2 or 0,
    color = palette.ink, widget = wibox.container.margin }
end

-- fill-only boxes (state bar, occupancy dot) get an empty textbox child:
-- 4.3's background:draw paints nothing without one
local function build_taglist(s, mode, horiz)
  local cells = {}
  ink.subscribe(function() for _, f in ipairs(cells) do f() end end)

  return awful.widget.taglist{
    screen = s,
    filter = awful.widget.taglist.filter.all,
    buttons = gears.table.join(
      awful.button({}, 1, function(t) t:view_only() end),
      awful.button({ "Shift" }, 1, awful.tag.viewtoggle),
      awful.button({ "Control" }, 1, awful.tag.viewtoggle),
      awful.button({}, 3, awful.tag.viewtoggle)),
    layout = { layout = horiz and wibox.layout.fixed.horizontal or wibox.layout.fixed.vertical },
    widget_template = {
      {
        {
          { -- number (+ name)
            { id = "num", align = "center", font = palette.fonts.mono, widget = wibox.widget.textbox },
            { id = "name_rot", direction = horiz and "north" or "east",
              { id = "name", align = "center", font = palette.fonts.mono_xs, widget = wibox.widget.textbox },
              widget = wibox.container.rotate },
            spacing = horiz and 5 or (mode.compact and 3 or 4),
            layout = horiz and wibox.layout.fixed.horizontal or wibox.layout.fixed.vertical,
          },
          id = "pad",
          top = horiz and 0 or (mode.compact and 4 or 6), bottom = horiz and 0 or (mode.compact and 4 or 6),
          left = horiz and 9 or 0, right = horiz and 9 or 0,
          widget = wibox.container.margin,
        },
        -- state bar: inset 3px left (vertical) / bottom (horizontal). align,
        -- not place: a filling place claims the whole bar height in fit()
        horiz and {
          nil, nil,
          { wibox.widget.textbox(), id = "bar", forced_height = 3, widget = wibox.container.background },
          layout = wibox.layout.align.vertical,
        } or {
          { wibox.widget.textbox(), id = "bar", forced_width = 3, widget = wibox.container.background },
          layout = wibox.layout.align.horizontal,
        },
        { -- occupancy dot, top-right
          { { wibox.widget.textbox(), id = "occ", forced_width = 4, forced_height = 4,
              widget = wibox.container.background },
            top = horiz and 4 or 5, right = horiz and 2 or 4, widget = wibox.container.margin },
          halign = "right", valign = "top", widget = wibox.container.place,
        },
        layout = wibox.layout.stack,
      },
      id = "cell",
      bottom = horiz and 0 or 1, right = horiz and 1 or 0,
      color = palette.ink_4, widget = wibox.container.margin,
      create_callback = function(self, t)
        local function one(id) return self:get_children_by_id(id)[1] end
        local bg = wibox.widget{ widget = wibox.container.background }
        -- re-parent the stack under a background we control (hover/active fills)
        local stack = self.widget
        bg.widget = stack
        self.widget = bg
        local hover = false

        self.render = function()
          local accent = ink.current()
          local active = t == s.selected_tag
          local sel = t.selected and not active
          local occ = #t:clients() > 0
          local fg, name_fg, fill, bar
          if active then
            fg, name_fg, fill, bar = palette.paper, palette.paper_edge, palette.ink, accent.color
          elseif sel then
            fg, name_fg, fill, bar = palette.ink, palette.ink_2, palette.paper_2, palette.ink
          else
            fg = occ and palette.ink or palette.ink_4
            name_fg, fill = palette.ink_3, hover and accent.soft or nil
          end
          one("num").markup = span(fg, t.index)
          local show_name
          if horiz then show_name = active or sel else show_name = mode.names end
          one("name_rot").visible = show_name
          one("name").markup = span(name_fg, esc(horiz and clip(t.name, 6) or clip(t.name, 5)))
          bg.bg = fill
          one("bar").bg = bar
          one("occ").bg = (occ and not active) and accent.color or nil
        end
        self:connect_signal("mouse::enter", function() hover = true; self.render() end)
        self:connect_signal("mouse::leave", function() hover = false; self.render() end)
        cells[#cells + 1] = self.render
        self.render()
      end,
      update_callback = function(self) self.render() end,
    },
  }
end

local function build_sys(horiz)
  return section(wibox.widget{
    sysmon.cpu(horiz), sysmon.mem(horiz), sysmon.gpu(horiz), sysmon.net(horiz), volume(horiz),
    layout = horiz and wibox.layout.fixed.horizontal or wibox.layout.fixed.vertical,
  }, horiz)
end

local function build_player(mode, horiz)
  local size = horiz and 20 or 22
  local playtxt = wibox.widget{ align = "center", valign = "center", font = palette.fonts.mono_sm,
    widget = wibox.widget.textbox }
  local playbg = wibox.widget{
    { playtxt, forced_width = size - 4, forced_height = size - 4, widget = wibox.container.background },
    widget = wibox.container.background }
  local play = wibox.widget{ playbg, margins = 2, color = palette.ink,
    forced_width = size, forced_height = size, widget = wibox.container.margin }
  play:buttons(gears.table.join(awful.button({}, 1, mpd.toggle)))

  local track = wibox.widget{ font = palette.fonts.mono_sm, ellipsize = "end",
    valign = "center", widget = wibox.widget.textbox }

  local prog_len = horiz and 60 or (mode.compact and 36 or 60)
  local prog_thick = horiz and 8 or 6
  local prog = wibox.widget{
    max_value = 100, value = 0,
    border_width = 2, border_color = palette.ink,
    background_color = palette.paper_2,
    forced_width = prog_len, forced_height = prog_thick,
    widget = wibox.widget.progressbar }

  local pct = wibox.widget{ align = "center", font = palette.fonts.mono_2xs, widget = wibox.widget.textbox }

  local playing = false
  local function paint()
    local a = ink.current().color
    playbg.bg = a
    prog.color = a
    playtxt.markup = span(palette.paper, playing and "∥" or "▶")
  end
  ink.subscribe(paint)

  mpd.watch(function(m)
    playing = m.playing
    local art, title = m.track:match("^(.-) %- (.+)$")
    track.markup = art
      and ("<b>"..span(palette.ink, esc(art)).."</b>"..span(palette.ink_4, " — ")..span(palette.ink_2, esc(title)))
      or span(palette.ink_2, esc(m.track))
    prog.value = m.pct
    pct.markup = span(palette.ink_3, m.pct)
    paint()
  end)
  paint()

  if horiz then
    return section(wibox.widget{
      { { play, right = 8, widget = wibox.container.margin },
        track,
        { { prog, valign = "center", widget = wibox.container.place }, pct,
          spacing = 8, layout = wibox.layout.fixed.horizontal },
        layout = wibox.layout.align.horizontal },
      left = 8, right = 8, forced_width = 320, widget = wibox.container.margin,
    }, horiz)
  end

  local items = {
    { play, halign = "center", widget = wibox.container.place },
    { { track, direction = "east", widget = wibox.container.rotate },
      strategy = "max", height = 220, widget = wibox.container.constraint },
  }
  if mode.sys then
    items[#items + 1] = { { prog, direction = "east", widget = wibox.container.rotate },
      halign = "center", widget = wibox.container.place }
  end
  items[#items + 1] = pct
  items.spacing = mode.compact and 6 or 8
  items.layout = wibox.layout.fixed.vertical
  local pad = mode.compact and 6 or 8
  return section(wibox.widget{ items, top = pad, bottom = pad, widget = wibox.container.margin }, horiz)
end

function S.setup(s)
  local g = s.geometry
  local mode = aux.mode(g.width, g.height)
  local horiz = mode.orient == "horizontal"

  s.myauxbar = awful.wibar{
    position = horiz and "bottom" or "left", screen = s,
    width  = (not horiz) and palette.metrics.sidebar_width or nil,
    height = horiz and palette.metrics.aux_height or nil,
    bg = palette.paper, fg = palette.ink, visible = config.aux_bar }

  local tail = { layout = horiz and wibox.layout.fixed.horizontal or wibox.layout.fixed.vertical }
  if mode.sys then tail[#tail + 1] = build_sys(horiz) end
  tail[#tail + 1] = build_player(mode, horiz)

  s.myauxbar:setup{
    { build_taglist(s, mode, horiz), nil, tail,
      layout = horiz and wibox.layout.align.horizontal or wibox.layout.align.vertical },
    -- 1.5px ink edge against the desktop (border-right / border-top)
    right = horiz and 0 or 2, top = horiz and 2 or 0,
    color = palette.ink, widget = wibox.container.margin,
  }
  return s.myauxbar
end

return S
