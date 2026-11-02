-- vimado/wibar.lua — vimado top bar.
local awful = require("awful")
local wibox = require("wibox")
local gears = require("gears")
local palette = require("vimado.palette")
local glyphs = require("vimado.glyphs")
local ink = require("vimado.ink")
local layouts = require("vimado.layouts")
local config = require("vimado.config")
local aux = require("vimado.aux")
local states = require("vimado.states")
local clockw = require("vimado.widgets.clock")
local ui = require("vimado.ui")
local density = require("vimado.density")

local W = {}

-- literal px sized for the active density (read at call time: setup applies it)
local function pad(n) return density.px(n, palette.metrics.pad_scale) end
-- chrome-sized px (marks, rules, chip heights), like titlebars and sidebar
local function chrome_px(n) return density.px(n, palette.metrics.chrome_scale) end

local function esc(s) return gears.string.xml_escape(s) end
local function span(col, s) return "<span foreground='"..col.."'>"..s.."</span>" end

-- builders push teardown for hooks that outlive the screen (global tag
-- signals, ink subscriptions) onto `undo`; W.setup runs it when RandR
-- replaces the screen, or they fire against the dead screen object
local function launcher_button(open_cb, undo)
  local bg = wibox.widget{
    { { markup = "▣", font = palette.fonts.mono, widget = wibox.widget.textbox },
      left = pad(10), right = pad(10), widget = wibox.container.margin },
    bg = ink.current().color, fg = palette.role.launch_fg,
    widget = wibox.container.background }
  local function paint(st) bg.bg = st.color end
  ink.subscribe(paint)
  undo[#undo + 1] = function() ink.unsubscribe(paint) end
  bg:buttons(gears.table.join(awful.button({}, 1, function() open_cb() end)))
  return bg
end

-- .wibar-layout: 14px glyph, then the name in 10px tracked caps
local function layoutbox(s, undo)
  local glyph = wibox.widget{ widget = wibox.widget.textbox, font = palette.fonts.mono }
  local label = wibox.widget{ widget = wibox.widget.textbox, font = palette.fonts.mono_xs }
  local box = wibox.widget{ glyph, label, spacing = palette.dpx(6), layout = wibox.layout.fixed.horizontal }
  local function upd()
    local l = awful.layout.get(s)
    glyph.markup = "<span size='larger'>" .. span(palette.paper, layouts.glyph(l)) .. "</span>"
    ui.set_caps(label, span(palette.ink_4, esc(layouts.label(l):upper())), 620)
  end
  s:connect_signal("tag::history::update", upd)
  tag.connect_signal("property::layout", upd)
  undo[#undo + 1] = function() tag.disconnect_signal("property::layout", upd) end
  upd()
  local wrap = wibox.widget{
    { box, left = pad(12), right = pad(12), widget = wibox.container.margin },
    widget = wibox.container.background }
  wrap:buttons(gears.table.join(
    awful.button({}, 1, function() awful.layout.inc(1, s) end),
    awful.button({}, 3, function() awful.layout.inc(-1, s) end)))
  return wrap
end

-- aux bar visible => list only the viewed tags (the side bar has them all);
-- hidden => all 9, idle ones compact. Mirrors the mockup's showAllTags.
W.show_all = nil -- set from config.aux_bar on the first setup()
local toggles = {}

local function sep(w, col)
  return wibox.widget{ w, right = palette.dpx(1), color = col or palette.ink_3, widget = wibox.container.margin }
end

local function aux_toggle(undo)
  local tb = wibox.widget{ align = "center", font = palette.fonts.mono, widget = wibox.widget.textbox }
  local bg = wibox.widget{ tb, forced_width = pad(26), widget = wibox.container.background }
  local function render()
    tb.markup = W.show_all and span(palette.ink_4, "▯") or span(palette.paper, "▮")
  end
  bg:connect_signal("mouse::enter", function() bg.bg = palette.ink_2 end)
  bg:connect_signal("mouse::leave", function() bg.bg = nil end)
  bg:buttons(gears.table.join(awful.button({}, 1, function() W.toggle_aux() end)))
  toggles[#toggles + 1] = render
  undo[#undo + 1] = function()
    for i = #toggles, 1, -1 do if toggles[i] == render then table.remove(toggles, i) end end
  end
  render()
  return sep(bg)
end

local function build_taglist(s, undo)
  local cells = {}
  local function repaint() for _, f in ipairs(cells) do f() end end
  ink.subscribe(repaint)
  undo[#undo + 1] = function() ink.unsubscribe(repaint) end
  return awful.widget.taglist{
    screen = s,
    filter = function(t) return W.show_all or t.selected end,
    buttons = gears.table.join(
      awful.button({}, 1, function(t) t:view_only() end),
      awful.button({ "Shift" }, 1, awful.tag.viewtoggle),
      awful.button({ "Control" }, 1, awful.tag.viewtoggle),
      awful.button({}, 3, awful.tag.viewtoggle)),
    layout = { spacing = 0, layout = wibox.layout.fixed.horizontal },
    widget_template = {
      {
        {
          -- tag_hit_min: a touch/tv target, centred label
          { { id = "label", align = "center", font = palette.fonts.mono_sm, widget = wibox.widget.textbox },
            id = "pad", widget = wibox.container.margin },
          strategy = "min", width = palette.metrics.tag_hit_min, widget = wibox.container.constraint,
        },
        { -- occupancy square on idle tags (.tag-occ)
          { { wibox.widget.textbox(), id = "occ", forced_width = palette.dpx(3), forced_height = palette.dpx(3), widget = wibox.container.background },
            top = palette.dpx(4), right = palette.dpx(2), widget = wibox.container.margin },
          halign = "right", valign = "top", widget = wibox.container.place,
        },
        layout = wibox.layout.stack,
      },
      -- not "background_role": awful.widget.common would repaint selected
      -- tags with bg_focus after our callbacks
      id = "fill", widget = wibox.container.background,
      create_callback = function(self, t)
        local function one(id) return self:get_children_by_id(id)[1] end
        local hover = false
        self.render = function()
          local accent = ink.current().color
          local active = t == aux.primary_tag(s)
          local sel = t.selected
          local occ = #t:clients() > 0
          local urgent = not active and states.tag_urgent(t)
          local num, fill, tpad
          if active then
            num = span(accent, t.index).."  "..span(palette.role.tag_fg_focus, esc(t.name))
            fill, tpad = palette.role.tag_bg_focus, pad(10)
          elseif urgent then -- .wm-tag.is-urgent: tag-fg-urgent on danger-soft
            num = span(palette.ansi.red, t.index)
            if sel then num = num.."  "..span(palette.ansi.red, esc(t.name)) end
            fill, tpad = palette.ansi_soft.red, sel and pad(10) or pad(7)
          elseif sel then
            num = span(palette.ink_4, t.index).."  "..span(palette.paper, esc(t.name))
            fill, tpad = hover and palette.ink_2 or palette.ink, pad(10)
          else
            num = span(occ and palette.role.tag_fg_occupied or palette.role.tag_fg_empty, t.index)
            fill, tpad = hover and palette.ink_2 or palette.ink, pad(7)
          end
          one("label").markup = num
          one("pad").left, one("pad").right = tpad, tpad
          one("occ").bg = (occ and not sel and not urgent) and accent or nil
          self.bg = fill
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

-- .wibar-tasklist: tasks at their natural width (unfocused capped at task_max by
-- the template), the focused one stretched over what's left (flex: 1 1 auto)
local function task_layout()
  local l = wibox.layout.fixed.horizontal()
  function l:layout(ctx, width, height)
    local base = wibox.widget.base
    local fits, others, flex = {}, 0, nil
    for i, w in ipairs(self._private.widgets) do
      fits[i] = base.fit_widget(self, ctx, w, width, height)
      if w.manga_focused then flex = i else others = others + fits[i] end
    end
    if flex then fits[flex] = math.max(0, width - others) end
    local res, x = {}, 0
    for i, w in ipairs(self._private.widgets) do
      local ww = math.max(0, math.min(fits[i], width - x))
      res[#res + 1] = base.place_widget_at(w, x, 0, ww, height)
      x = x + ww
    end
    return res
  end
  return l
end

local function build_tasklist(s)
  return awful.widget.tasklist{
    screen = s,
    filter = awful.widget.tasklist.filter.currenttags,
    buttons = gears.table.join(awful.button({}, 1, function(c)
      if c == client.focus then c.minimized = true
      else c:emit_signal("request::activate", "tasklist", { raise = true }) end
    end)),
    layout = task_layout(),
    widget_template = {
      {
        {
          {
            {
              {
                { id = "icon", font = palette.fonts.mono_sm, widget = wibox.widget.textbox },
                { id = "name", font = palette.fonts.mono_sm, widget = wibox.widget.textbox },
                { id = "path", font = palette.fonts.mono_xs, ellipsize = "end", widget = wibox.widget.textbox },
                spacing = palette.dpx(6), layout = wibox.layout.fixed.horizontal,
              },
              left = pad(12), right = pad(12), widget = wibox.container.margin,
            },
            id = "line", color = palette.ink, widget = wibox.container.margin,
          },
          id = "fill", widget = wibox.container.background,
        },
        -- 1px dashed ink_3 divider after every task (.wibar-task border-right)
        right = palette.dpx(1), color = ui.dash(palette.ink_3, true), widget = wibox.container.margin,
      },
      id = "cap", strategy = "max", widget = wibox.container.constraint,
      create_callback = function(self, c)
        local function one(id) return self:get_children_by_id(id)[1] end
        self.render = function()
          local f = c == client.focus
          local accent = ink.current().color
          local name = (c.class or c.name or "?"):lower()
          one("icon").markup = span(f and accent or palette.role.task_fg_normal, glyphs.app(c.class))
          one("name").markup = span(f and palette.role.task_fg_focus or palette.role.task_fg_normal, esc(name))
          one("path").markup = f and span(palette.role.task_fg_normal, "· "..esc(c.name or "")) or ""
          one("path").visible = f
          one("fill").bg = f and palette.role.task_bg_focus or nil
          -- 2px accent underline on the focused task (.wibar-task.focused)
          one("line").bottom = f and 2 or 0
          one("line").color = accent
          self.width = (not f) and palette.metrics.task_max or nil
          self.manga_focused = f
          self:emit_signal("widget::layout_changed")
        end
        self.render()
      end,
      update_callback = function(self) self.render() end,
    },
  }
end

-- mod+b: show/hide the aux side bar on every screen; the top taglist flips
-- between viewed-only and all tags.
function W.toggle_aux()
  W.show_all = not W.show_all
  for s in screen do
    if s.myauxbar then s.myauxbar.visible = not W.show_all end
    if s.mytaglist then s.mytaglist._do_taglist_update() end
  end
  for _, f in ipairs(toggles) do f() end
  awesome.emit_signal("manga::aux_toggled")
end

-- vimado AI pill, before the clock; an empty slot unless config.ai is set
local function ai_pill_slot(undo)
  if not config.ai then return wibox.layout.fixed.horizontal() end
  return require("vimado.ai.wibar_pill").slot(undo)
end

-- MCP agent cell, before the clock (design: components/Agent, "connected"):
-- shown while an agent is connected, so control of the session is never
-- invisible. It never wears the ink or accent (vimado's own marks) or ai: the
-- `agent` role marks it. manga's bar takes no hue at 3:1, so there the word
-- carries it, in an inverted chip; nahui shows an agent dot. An empty slot
-- unless config.mcp.
local function agent_slot(undo)
  if not config.mcp then return wibox.layout.fixed.horizontal() end
  local role, manga = palette.role, palette.skin == "manga"
  local word = require("vimado.skin").text(palette.skin, "agent")
  local label = wibox.widget{ font = palette.fonts.mono_xs, widget = wibox.widget.textbox }
  local body
  if manga then
    local rule = wibox.widget{ wibox.widget.textbox(), bg = role.agent, forced_width = chrome_px(3),
      widget = wibox.container.background }
    body = wibox.widget{
      -- the rule sits inside the design's 9px inset: 3px rule + 6px = text at 9px
      { rule, { label, left = chrome_px(6), right = chrome_px(6), widget = wibox.container.margin },
        layout = wibox.layout.fixed.horizontal },
      bg = role.wibar_fg, forced_height = chrome_px(18), widget = wibox.container.background }
  else
    local dot = wibox.widget.base.make_widget(nil, nil, { enable_properties = true })
    function dot:fit() return chrome_px(6), chrome_px(6) end
    function dot:draw(_, cr, w, h)
      cr:set_source(gears.color(role.agent))
      cr:arc(w / 2, h / 2, math.min(w, h) / 2, 0, 2 * math.pi)
      cr:fill()
    end
    body = wibox.widget{ { dot, valign = "center", widget = wibox.container.place }, label,
      spacing = chrome_px(5), layout = wibox.layout.fixed.horizontal }
  end
  local cell = wibox.widget{
    { body, valign = "center", widget = wibox.container.place },
    left = pad(manga and 6 or 8), right = pad(manga and 6 or 8), widget = wibox.container.margin }

  local function show(n)
    cell.visible = n > 0
    local text = (manga and "⇄ " or "") .. word .. (n > 1 and (" ×" .. n) or "")
    label.markup = span(manga and role.wibar_bg or role.wibar_fg, esc(text))
  end
  show(require("vimado.mcp.server").agents())
  awesome.connect_signal("vimado::mcp_agents", show)
  undo[#undo + 1] = function() awesome.disconnect_signal("vimado::mcp_agents", show) end
  return cell
end

function W.setup(s, opts)
  opts = opts or {}
  if W.show_all == nil then W.show_all = not config.aux_bar end
  local undo = {}
  s:connect_signal("removed", function() for _, f in ipairs(undo) do f() end end)
  s.mytaglist  = build_taglist(s, undo)
  s.mytasklist = build_tasklist(s)

  s.mywibar = awful.wibar{ position = "top", screen = s,
    height = palette.metrics.wibar_height, bg = palette.role.wibar_bg, fg = palette.role.wibar_fg }

  s.mywibar:setup{
    layout = wibox.layout.align.horizontal,
    { launcher_button(opts.on_launcher or function() end, undo),
      aux_toggle(undo), sep(s.mytaglist), sep(layoutbox(s, undo)),
      layout = wibox.layout.fixed.horizontal },
    s.mytasklist,
    { wibox.widget.systray(), agent_slot(undo), ai_pill_slot(undo), clockw(undo), layout = wibox.layout.fixed.horizontal },
  }
  return s.mywibar
end

return W
