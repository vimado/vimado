-- vimado/wibar.lua — vimado top bar.
local awful = require("awful")
local wibox = require("wibox")
local gears = require("gears")
local palette = require("vimado.palette")
local ink = require("vimado.ink")
local layouts = require("vimado.layouts")
local config = require("vimado.config")
local aux = require("vimado.aux")
local mastermod = require("vimado.master")
local states = require("vimado.states")
local clockw = require("vimado.widgets.clock")
local ui = require("vimado.ui")
local markbubble = require("vimado.markbubble")
local parse = require("vimado.widgets.parse")
local watchers = require("vimado.widgets.watchers")
local fold = require("vimado.fold")
local folder = require("vimado.folder")
local xkb = require("vimado.xkb")
local wibar_gradient = require("vimado.wibar_gradient")
local barfocus = require("vimado.barfocus")
local screenfocus = require("vimado.screenfocus")
local tasklist = require("vimado.tasklist")
local termname = require("vimado.termname")
local clientprops = require("vimado.clientprops")
local lineicon = require("vimado.lineicon")
local draw = require("vimado.draw")
local hold = require("vimado.hold")
local compat = require("vimado.compat")
local guard = require("vimado.guard")
local barslots = require("vimado.barslots")
local gutteritems = require("vimado.gutteritems")
local bartab = require("vimado.bartab")
local beautiful = require("beautiful")
local GLib = require("lgi").GLib

local W = {}

-- nil-safe: an empty line's title is "", which awesome stores as no name
local function esc(s) return gears.string.xml_escape(s or "") end
local function span(col, s) return "<span foreground='"..col.."'>"..s.."</span>" end

-- #519: what this bar's screen being the focused one (or not) changes. fx.state is
-- "focus" | "other" | nil (one screen); fx.look is vimado/screenfocus.lua's look
-- (edge / dim / tag). fx.on(fn) runs fn after a change, once per screen change;
-- the edge follows the live ink, so a tag's ink change counts too.
local function bar_focus(s, undo)
  local fx, subs = { state = nil, look = nil }, {}
  local function set(state)
    fx.state = state
    fx.look = screenfocus.look(state, palette.skin, palette.role, ink.current().color)
    for _, fn in ipairs(subs) do fn(fx) end
  end
  function fx.on(fn) subs[#subs + 1] = fn end
  local unwatch = barfocus.watch(s, set)
  local function repaint() if fx.state == "focus" then set("focus") end end
  ink.subscribe(repaint)
  undo[#undo + 1] = function() unwatch(); ink.unsubscribe(repaint) end
  return fx
end

-- #518: the mode edge (Bar card V2). mx.style is vimado/modechip.lua's bar_style
-- while a mode holds and this is the focused screen (the one its keys go to),
-- else nil; mx.on(fn) runs fn when it changes. A mode's keys (vimado::modal
-- "state") keep it, so they repaint nothing. modal.bar_edge = false: always nil.
local function bar_mode(s, undo)
  local mx, subs = { style = nil }, {}
  function mx.on(fn) subs[#subs + 1] = fn end
  if not (config.modal and config.modal.bar_edge) then return mx end
  local modechip, modes = require("vimado.modechip"), require("vimado.modes")
  local key -- the style's colour: what is painted
  local function set(event, info)
    local st = event ~= "exit" and modechip.bar_style(info, palette.skin, palette.role) or nil
    local cs = client.focus and client.focus.screen
    if st and screenfocus.focused(cs, awful.screen.focused()) ~= s then st = nil end
    local k = st and st.color
    if k == key then return end
    key, mx.style = k, st
    for _, fn in ipairs(subs) do fn(mx) end
  end
  -- focus may cross screens while the mode holds (gt, a click)
  local function on_focus()
    local info = modes.info()
    set(info and "state" or "exit", info)
  end
  awesome.connect_signal("vimado::modal", set)
  client.connect_signal("focus", on_focus)
  client.connect_signal("unfocus", on_focus)
  undo[#undo + 1] = function()
    awesome.disconnect_signal("vimado::modal", set)
    client.disconnect_signal("focus", on_focus)
    client.disconnect_signal("unfocus", on_focus)
  end
  return mx
end

-- a cell at least the bar's height wide, content centred (min-width: bar h)
local function square(w)
  return wibox.widget{ { w, halign = "center", valign = "center", widget = wibox.container.place },
    strategy = "min", width = palette.metrics.wibar_height, widget = wibox.container.constraint }
end

-- builders push teardown for hooks that outlive the screen (global tag
-- signals, ink subscriptions) onto `undo`; W.setup runs it when RandR
-- replaces the screen, or they fire against the dead screen object. The bar's
-- launcher while the gutter hides (#799): the ビ mark on the line's ink block
-- (vimado/gutterfoot.lua), the cell bar-high and square, mark centred
local function launcher_button(open_cb, undo)
  local bg = wibox.widget{ square(require("vimado.gutterfoot").mark{ undo = undo, ground = false }),
    bg = ink.current().color, widget = wibox.container.background }
  local function paint(st) bg.bg = st.color end
  ink.subscribe(paint)
  undo[#undo + 1] = function() ink.unsubscribe(paint) end
  bg:buttons(gears.table.join(awful.button({}, 1, function() open_cb() end)))
  return bg
end

-- .wibar-layout: the 14px glyph alone (#791, FullGutter 3B); the name and key are the tooltip
local function layout_glyph(l, glyph)
  glyph.markup = "<span size='larger'>" .. span(palette.paper, layouts.glyph(l)) .. "</span>"
end

-- both skins' layout cell tooltip, `master · mod+space`: the key comes from the
-- installed bindings at hover time, so a `keys` override shows
local function layout_tip(w, s)
  local layoutcell = require("vimado.layoutcell")
  ui.tooltip{ objects = { w }, timer_function = function()
    return esc(layoutcell.tip(layouts.label(awful.layout.get(s)),
      layoutcell.key(require("vimado.bindings").installed, config.modkey)))
  end }
end

local function layoutbox(s, undo)
  local layoutcell = require("vimado.layoutcell")
  local glyph = wibox.widget{ widget = wibox.widget.textbox, font = palette.fonts.mono }
  -- as wide as the widest glyph (#674): a natural width moved the mode chip and
  -- the tasklist on every layout change, a relayout and repaint of the whole bar
  local probe = wibox.widget{ widget = wibox.widget.textbox, font = palette.fonts.mono }
  local pad, base = palette.pad(6), wibox.widget.base
  local widest = {}  -- dpi -> px
  -- the glyph centred in that width: the slack splits evenly on both sides
  local box = draw.row{
    fit = function(self, ctx, width, height)
      if not widest[ctx.dpi] then
        local max = 0
        for _, l in ipairs(awful.layout.layouts) do
          layout_glyph(l, probe)
          max = math.max(max, (compat.fit(ctx, probe, math.huge, height)))
        end
        widest[ctx.dpi] = layoutcell.width(max, pad, palette.metrics.hit_min) - 2 * pad
      end
      local _, h = base.fit_widget(self, ctx, glyph, width, height)
      return math.min(width, widest[ctx.dpi]), h
    end,
    layout = function(self, ctx, width, height)
      local w = math.min(width, (base.fit_widget(self, ctx, glyph, width, height)))
      return { base.place_widget_at(glyph, math.floor((width - w) / 2), 0, w, height) }
    end }
  box:add(glyph)
  local function upd() layout_glyph(awful.layout.get(s), glyph) end
  s:connect_signal("tag::history::update", upd)
  tag.connect_signal("property::layout", upd)
  undo[#undo + 1] = function() tag.disconnect_signal("property::layout", upd) end
  upd()
  local wrap = wibox.widget{
    { box, left = pad, right = pad, widget = wibox.container.margin },
    widget = wibox.container.background }
  layout_tip(wrap, s)
  wrap:buttons(gears.table.join(
    hold.button(function() awful.layout.inc(1, s) end, function() awful.layout.inc(-1, s) end),
    awful.button({}, 3, function() awful.layout.inc(-1, s) end)))
  return wrap
end

-- gutter visible => list only the viewed tags (the side bar has them all);
-- hidden => the deck in their place (with_deck, #767).
-- Per screen (#765): `s.vimado_gutter_shown`. gutter = true / false keep one
-- state for every screen (`shown_all`, Zb flips them all); "auto" decides each
-- screen in vimado/autogutter.lua.
local shown_all = nil -- set from config.gutter on the first setup()
local toggles = {}

local function auto() return config.gutter == "auto" end
local function shown(s) return require("vimado.sidebar").shown(s) end

-- the gutter showed or hid on s (vimado/sidebar.lua show): the top taglist's
-- filter, the aux cell, then manga::aux_toggled (s)
local function on_gutter_shown(s)
  if s.mytaglist then s.mytaglist._do_taglist_update() end
  for _, t in ipairs(toggles) do if t.s == s then t.render() end end
  awesome.emit_signal("manga::aux_toggled", s)
end

local function sep(w, col)
  return wibox.widget{ w, right = palette.dpx(1), color = col or palette.ink_3, widget = wibox.container.margin }
end

-- a Zb pin (gutter = "auto", #765) draws the glyph in the theme accent
local function aux_toggle(s, undo)
  local tb = wibox.widget{ [compat.ALIGN] = "center", font = palette.fonts.mono, widget = wibox.widget.textbox }
  local bg = wibox.widget{ tb, forced_width = palette.pad(26), widget = wibox.container.background }
  local function render()
    local on, pinned = shown(s), s.vimado_gutter_pin ~= nil
    tb.markup = span(pinned and palette.role.accent or (on and palette.paper or palette.ink_4), on and "▮" or "▯")
  end
  bg:connect_signal("mouse::enter", function() bg.bg = palette.ink_2 end)
  bg:connect_signal("mouse::leave", function() bg.bg = nil end)
  bg:buttons(gears.table.join(awful.button({}, 1, function() W.toggle_aux(s) end)))
  local entry = { s = s, render = render }
  toggles[#toggles + 1] = entry
  undo[#undo + 1] = function()
    for i = #toggles, 1, -1 do if toggles[i] == entry then table.remove(toggles, i) end end
  end
  render()
  return sep(bg)
end

-- an awful list's update_function that sets the children only when the list
-- changed. common.list_update resets the layout on every update (the taglist's
-- on each focus), which relays out and repaints the bar: fill a scratch one.
local function keep_children(set)
  local scratch = wibox.layout.fixed.horizontal()
  return function(w, ...)
    awful.widget.common.list_update(scratch, ...)
    local new = scratch.children
    if set then return set(w, new) end
    local old = w.children
    local same = #new == #old
    for i = 1, #new do same = same and new[i] == old[i] end
    if not same then w.children = new end
  end
end

-- A tag switch queues, in order: the list updates, the arrange, autofocus. The
-- lists then dirtied the bar before the focus moved and again after it: two
-- relayouts and redraws per switch. Queue them one delayed call further, still
-- in the same refresh, so they run once on the settled state. awful calls
-- w[name] for every update. 4.3 only: measured on its delayed-call runner.
local function settle(w, name)
  if compat.somewm then return w end
  local now, queued = w[name .. "_now"], false
  local function run()
    queued = false
    now()
  end
  w[name] = function()
    if queued then return end
    queued = true
    gears.timer.delayed_call(gears.timer.delayed_call, run)
  end
  return w
end

local function build_taglist(s, undo, fx)
  local cells = {}
  local function repaint() for _, f in ipairs(cells) do f() end end
  fx.on(repaint)
  ink.subscribe(repaint)
  undo[#undo + 1] = function() ink.unsubscribe(repaint) end
  return awful.widget.taglist{
    screen = s,
    filter = function(t) return shown(t.screen) and t.selected end, -- hidden gutter: the deck (#767)
    buttons = gears.table.join(
      hold.button(function(t) t:view_only() end, awful.tag.viewtoggle),
      awful.button({ "Shift" }, 1, awful.tag.viewtoggle),
      awful.button({ "Control" }, 1, awful.tag.viewtoggle),
      awful.button({}, 3, awful.tag.viewtoggle)),
    layout = { spacing = 0, layout = wibox.layout.fixed.horizontal },
    update_function = keep_children(),
    widget_template = {
      {
        {
          -- hit_min: a touch/tv target, centred label
          { { id = "label", [compat.ALIGN] = "center", font = palette.fonts.mono_sm, widget = wibox.widget.textbox },
            id = "pad", widget = wibox.container.margin },
          strategy = "min", width = palette.metrics.hit_min, widget = wibox.container.constraint,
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
        local hover, drawn = false, nil
        self.render = function()
          local accent = ink.current().color
          local active = t == aux.primary_tag(s)
          local sel = t.selected
          local occ = states.tag_occupied(t)
          local urgent = not active and states.tag_urgent(t)
          local num, fill, tpad
          if active then
            num = span(fx.look and fx.look.tag or accent, t.index).."  "..span(palette.role.tag_fg_focus, esc(t.name))
            fill, tpad = palette.role.tag_bg_focus, palette.pad(10)
          elseif urgent then -- .wm-tag.is-urgent: tag-fg-urgent on danger-soft
            num = span(palette.ansi.red, t.index)
            if sel then num = num.."  "..span(palette.ansi.red, esc(t.name)) end
            fill, tpad = palette.ansi_soft.red, sel and palette.pad(10) or palette.pad(7)
          elseif sel then
            num = span(palette.ink_4, t.index).."  "..span(palette.paper, esc(t.name))
            fill, tpad = hover and palette.ink_2 or palette.ink, palette.pad(10)
          else
            num = span(occ and palette.role.tag_fg_occupied or palette.role.tag_fg_empty, t.index)
            fill, tpad = hover and palette.ink_2 or palette.ink, palette.pad(7)
          end
          local dot = (occ and not sel and not urgent) and accent or nil
          -- container setters repaint on an unchanged value too
          local key = table.concat({ num, fill, tpad, dot or "" }, "\0")
          if key == drawn then return end
          drawn = key
          one("label").markup = num
          one("pad").left, one("pad").right = tpad, tpad
          one("occ").bg = dot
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

-- .wm-tasklist (#322, design Tasklist): tasks at their natural width, at least
-- task_min; past the bar the widest shrink, then the tail folds into a `+n`
-- task. vimado/tasklist.lua plans it; this places it. `more` is not a child
-- (awful resets the children on every update), only placed after them.
local function task_layout(more)
  local min = palette.px(56)
  return draw.row{ layout = function(self, ctx, width, height)
    local base = wibox.widget.base
    local ws = self._private.widgets
    local nat, mins, focus = {}, {}, nil
    for i, w in ipairs(ws) do
      nat[i] = (base.fit_widget(self, ctx, w, width, height))
      mins[i] = math.max(min, w.vimado_floor and w.vimado_floor(ctx, height) or 0)
      if w.vimado_focused then focus = i end
    end
    -- measured off-tree at the widest count: setting `more` here would relayout
    local more_w = more.measure(ctx, #ws, height)
    local p = tasklist.plan(nat, width, mins, more_w, focus)
    local res, x = {}, 0
    for i = 1, p.shown do
      res[#res + 1] = base.place_widget_at(ws[i], x, 0, p.widths[i], height)
      x = x + p.widths[i]
    end
    local folded = {}
    for i = p.shown + 1, #ws do folded[#folded + 1] = ws[i].vimado_client end
    more.folded = folded
    if p.hidden > 0 then
      -- unchanged text / colour set nothing, so the next pass is stable
      more.show(p.hidden, p.cursor)
      res[#res + 1] = base.place_widget_at(more, x, 0, math.min(more_w, width - x), height)
    end
    return res
  end }
end

-- the `+n` task: 10px task_fg_minimized; the live ink with the focused client folded
local function more_task()
  local function text_box() return wibox.widget{ font = palette.fonts.mono_xs, widget = wibox.widget.textbox } end
  local tb, probe = text_box(), text_box()
  local w = wibox.widget{
    { { tb, left = palette.pad(8), right = palette.pad(8), widget = wibox.container.margin },
      id = "fill", widget = wibox.container.background },
    right = palette.dpx(1), color = require("vimado.bartabs").divider(), widget = wibox.container.margin,
  }
  local fill = w:get_children_by_id("fill")[1]
  local shown, opened, last = nil, false, nil
  function w.measure(ctx, n, height)
    probe.text = tasklist.more_text(n)
    return (compat.fit(ctx, probe, math.huge, height, w)) + palette.pad(16) + palette.dpx(1)
  end
  -- filled in the live ink with the focused client folded, or while its drop list is open (#768)
  function w.show(n, cursor)
    last = { n, cursor }
    local on = cursor or opened
    local key = n .. (on and "!" or "") .. ink.current().color
    if key == shown then return end
    shown = key
    local fg = on and palette.role.accent_fg or palette.role.task_fg_minimized
    tb.markup = span(fg, tasklist.more_text(n))
    fill.bg = on and ink.current().color or nil
  end
  function w.set_open(on)
    opened = on
    if last then w.show(last[1], last[2]) end
  end
  -- click: the folded clients' drop list (vimado/tabdrop.lua, BarSpace 3A)
  local function open_folded() require("vimado.clientmenu").open_folded(w.folded) end
  w:buttons(gears.table.join(hold.button(function() require("vimado.tabdrop").toggle(w) end, open_folded),
  -- middle-click: the folded clients, then the picked one's actions (#323)
  awful.button({}, 2, open_folded)))
  return w
end

-- a titlebar-less client's task carries its controls (design Tasklist):
-- awful.titlebar.hide sizes the bar 0, and vimado emits vimado::titlebar after
local function bare(c)
  local _, size = c:titlebar_top()
  return size == 0
end

-- property glyphs on a task: the master in the live ink (the per-line accent,
-- like the focused task's glyph and underline), the rest task_fg_minimized.
-- manga sets the text glyph, nahui draws the line pictogram (vimado/lineicon.lua).
local function fill_props(box, list, accent)
  box:reset()
  for _, e in ipairs(list) do
    local col = e.id == "master" and accent or palette.role.task_fg_minimized
    if e.glyph then
      box:add(wibox.widget{ markup = span(col, e.glyph), font = palette.fonts.mono_sm,
        widget = wibox.widget.textbox })
    else
      box:add(wibox.widget{ lineicon.new(e.icon, col), valign = "center", widget = wibox.container.place })
    end
  end
end

local function close_button(c, closing)
  local tb = wibox.widget{ [compat.ALIGN] = "center", font = palette.fonts.mono_sm, widget = wibox.widget.textbox }
  local bg = wibox.widget{ tb, forced_width = palette.px(14), forced_height = palette.px(14),
    widget = wibox.container.background }
  local hot = false
  local function paint()
    tb.markup = span(hot and palette.paper or palette.role.ctl_close_fg, "×")
    bg.bg = hot and ink.current().color or nil
  end
  bg:connect_signal("mouse::enter", function() hot = true; paint() end)
  bg:connect_signal("mouse::leave", function() hot = false; paint() end)
  bg:buttons(gears.table.join(awful.button({}, 1, function()
    closing[c] = true
    require("vimado.freezer").close(c)
  end)))
  paint()
  return wibox.widget{ bg, valign = "center", widget = wibox.container.place }
end

-- .wm-task-ctls (#517, design Bar V1): the focused client's □ ×, on its
-- screen's bar only; with bar tabs (#701) the focus tab carries them instead. The third slot of an align after the tasklist (nahui:
-- the title): align fits it before the middle's room, so the overflow plan
-- never takes its width. Each is at least hit_min wide (#471); hover as the
-- titlebar controls. Long press (#575) or right-click: the client's actions.
local function task_ctls(s, undo)
  local role = palette.role
  local nahui = palette.skin == "nahui"
  local width = math.max(palette.px(22), palette.metrics.hit_min)
  local function cmd() return require("vimado.modes.cmd") end
  local function actions() require("vimado.clientmenu").open(client.focus) end
  local row = wibox.widget{ layout = wibox.layout.fixed.horizontal }
  local paints = {}
  for _, e in ipairs(tasklist.CONTROLS) do
    local mark = nahui and lineicon.new(e.icon, role.fg_2, palette.px(14))
      or wibox.widget{ font = palette.fonts.mono, [compat.ALIGN] = "center", valign = "center", widget = wibox.widget.textbox }
    local bg = wibox.widget{ { mark, halign = "center", valign = "center", widget = wibox.container.place },
      forced_width = width, widget = wibox.container.background }
    local function paint(hot)
      local fg, fill
      if nahui then
        fg, fill = hot and role.fg_1 or role.fg_2, hot and role.surface_3 or nil
      elseif e.danger then
        fg, fill = hot and role.bg or role.ctl_close_fg, hot and ink.current().color or nil
      else
        fg, fill = hot and role.fg_1 or role.wibar_fg, hot and role.bg or nil
      end
      bg.bg = fill
      if nahui then mark.color = fg else mark.markup = span(fg, e.glyph) end
    end
    bg:connect_signal("mouse::enter", function() paint(true) end)
    bg:connect_signal("mouse::leave", function() paint(false) end)
    bg:buttons(gears.table.join(hold.button(function()
      local c = client.focus
      if c and c.valid then cmd()[e.id](c) end
    end, actions), awful.button({}, 3, actions)))
    rawset(bg, "vimado_ctl", e.id)
    paint(false)
    paints[#paints + 1] = paint
    row:add(bg)
  end
  -- focus moves fire unfocus then focus: settle once per pass, one relayout
  local queued = false
  local function sync()
    queued = false
    if not s.valid then return end
    local on = #tasklist.controls(client.focus, s) > 0 and not bartab.on(config)
    if row.visible == on then return end
    -- hidden under the pointer (a click closed the client): no mouse::leave
    if not on then for _, p in ipairs(paints) do p(false) end end
    row.visible = on
  end
  local function queue()
    if queued then return end
    queued = true
    gears.timer.delayed_call(sync)
  end
  local sigs = { "focus", "unfocus", "property::screen" }
  for _, name in ipairs(sigs) do client.connect_signal(name, queue) end
  awesome.connect_signal("vimado::config_changed", queue)
  undo[#undo + 1] = function()
    for _, name in ipairs(sigs) do client.disconnect_signal(name, queue) end
    awesome.disconnect_signal("vimado::config_changed", queue)
  end
  sync()
  return row
end

-- somewm (#414): Clay offers the row no width to plan against and runs no
-- :layout, so the plan runs on the tasklist's solved box (W.setup hooks
-- `solved`): the shown tasks' caps made exact at their planned widths, the
-- folded ones out of the row, `more` after them. Unchanged plans set nothing,
-- so the solve they cause is the last.
local function somewm_plan(s, more)
  local min = palette.px(56)
  local row, tasks, width = nil, {}, nil
  local set = setmetatable({}, { __mode = "k" })
  local function apply()
    if not row then return end
    local kids = tasks
    if width then
      local ctx, h = { screen = s, dpi = s.dpi }, palette.metrics.wibar_height
      local nat, mins, focus = {}, {}, nil
      for i, w in ipairs(tasks) do
        -- the cap's content: measure leaves the constraint out
        nat[i] = math.min(palette.metrics.task_max, (compat.fit(ctx, w, math.huge, h)))
        mins[i] = math.max(min, w.vimado_floor and w.vimado_floor(ctx, h) or 0)
        if w.vimado_focused then focus = i end
      end
      local p = tasklist.plan(nat, width, mins, more.measure(ctx, #tasks, h), focus)
      kids = {}
      for i = 1, p.shown do
        local w = tasks[i]
        if set[w] ~= p.widths[i] then
          set[w] = p.widths[i]
          w.strategy, w.width = "exact", p.widths[i]
        end
        kids[i] = w
      end
      local folded = {}
      for i = p.shown + 1, #tasks do folded[#folded + 1] = tasks[i].vimado_client end
      more.folded = folded
      if p.hidden > 0 then
        more.show(p.hidden, p.cursor)
        kids[#kids + 1] = more
      end
    end
    local old = row.children
    local same = #kids == #old
    for i = 1, #kids do same = same and kids[i] == old[i] end
    if not same then row.children = kids end
  end
  return {
    -- the update's task list (every task, in order) on the tasklist's row
    set = function(w, list) row, tasks = w, list; apply() end,
    -- compat.on_solved's box of the tasklist: the room between the groups;
    -- every solve re-plans, as a task's text may have changed its width
    solved = function(box)
      width = box and box.width or width
      apply()
    end,
  }
end

local function build_tasklist(s, undo)
  local more = more_task()
  local function open_actions(c) require("vimado.clientmenu").open(c) end
  local plan = compat.somewm and somewm_plan(s, more)
  -- the close button's press reaches the task under it too: skip that one
  local closing = setmetatable({}, { __mode = "k" })
  local line_h = beautiful.get_font_height(palette.fonts.mono_sm)
  local tl = awful.widget.tasklist{
    screen = s,
    filter = awful.widget.tasklist.filter.currenttags,
    buttons = gears.table.join(hold.button(function(c)
      gears.timer.delayed_call(function()
        if closing[c] then closing[c] = nil; return end
        if not c.valid then return end
        if c == client.focus then c.minimized = true
        else c:emit_signal("request::activate", "tasklist", { raise = true }) end
      end)
    end, open_actions),
    -- middle-click: the client's action list (#323)
    awful.button({}, 2, open_actions)),
    layout = task_layout(more),
    -- a title change repaints its task alone instead of relaying out the bar
    update_function = keep_children(plan and plan.set),
    widget_template = {
      {
        {
          {
            {
              {
                {
                  {
                    { id = "icon", font = palette.fonts.mono_sm, widget = wibox.widget.textbox },
                    id = "icon_m", right = palette.dpx(6), widget = wibox.container.margin,
                  },
                  -- one line: the bar fits two, and a cut name must ellipsize, not wrap
                  { { id = "name", font = palette.fonts.mono_sm, [compat.ALIGN] = "center", ellipsize = "end",
                      wrap = "char", forced_height = line_h, widget = wibox.widget.textbox },
                    valign = "center", widget = wibox.container.place },
                  {
                    {
                      markbubble.template(), -- #164: the letter marks
                      { id = "props", spacing = palette.dpx(3), layout = wibox.layout.fixed.horizontal },
                      { id = "close", layout = wibox.layout.fixed.horizontal },
                      spacing = palette.dpx(4), layout = wibox.layout.fixed.horizontal,
                    },
                    id = "extras", widget = wibox.container.margin,
                  },
                  expand = "inside", layout = wibox.layout.align.horizontal,
                },
                halign = "center", widget = wibox.container.place,
              },
              left = palette.pad(12), right = palette.pad(12), widget = wibox.container.margin,
            },
            id = "line", widget = wibox.container.margin,
          },
          id = "fill", widget = wibox.container.background,
        },
        -- 1px dashed ink_3 divider after every task (.wibar-task border-right)
        right = palette.dpx(1), color = ui.dash(palette.ink_3, true), widget = wibox.container.margin,
      },
      -- every task: at most task_max wide (.wm-task max-width), focused included
      id = "cap", strategy = "max", width = palette.metrics.task_max, widget = wibox.container.constraint,
      create_callback = function(self, c)
        local function one(id) return self:get_children_by_id(id)[1] end
        local name, props = one("name"), one("props")
        self.vimado_client = c
        -- a titlebar-less task never shrinks past its glyphs and close button
        -- (the only way to close it from the bar), plus an ellipsis' room
        local is_bare_now = false
        self.vimado_floor = function(ctx, h)
          if not is_bare_now then return 0 end
          local function fit(w) return (compat.fit(ctx, w, math.huge, h, self)) end
          return palette.pad(24) + palette.dpx(1) + palette.px(10) + fit(one("icon_m")) + fit(one("extras"))
        end
        local drawn, props_drawn
        self.render = function()
          local f = c == client.focus
          local accent = ink.current().color
          local is_bare = bare(c)
          is_bare_now = is_bare
          local list = is_bare
            and clientprops.list(clientprops.state(c, mastermod.pick(awful.client.tiled(c.screen)) == c), palette.skin) or {}
          local ids = {}
          for i, e in ipairs(list) do ids[i] = e.id end
          local n = termname.client(c, config) -- a terminal's program (#710)
          local label = tasklist.label(c, f, config.tasklist.max_chars, n)
          local glyph = termname.glyph(c.class, n)
          -- what this task draws; an unchanged update repaints nothing (#254)
          local key = table.concat({ tostring(f), tostring(c.minimized), accent, label, glyph,
            c.vimado_mark or "", tostring(is_bare), table.concat(ids, ",") }, "\0")
          if key == drawn then return end
          drawn = key
          local fg = f and palette.role.task_fg_focus
            or (c.minimized and palette.role.task_fg_minimized or palette.role.task_fg_normal)
          one("icon").markup = span(f and accent or fg, glyph)
          name.markup = span(fg, esc(label))
          -- other tasks show the window title: vimado_widget_tree withholds it without the MCP private tier
          rawset(name, "vimado_private", not f or nil)
          markbubble.set(self, c.vimado_mark)
          local props_key = #ids > 0 and table.concat(ids, ",") .. accent or ""
          if props_key ~= (props_drawn or "") then fill_props(props, list, accent) end
          props_drawn = props_key
          local close = one("close")
          local own = tasklist.task_close(is_bare, f)
          if own and #close.children == 0 then close:add(close_button(c, closing))
          elseif not own and #close.children > 0 then close:reset() end
          one("extras").left = (is_bare or (c.vimado_mark or "") ~= "") and palette.dpx(6) or 0
          one("fill").bg = f and palette.role.task_bg_focus or nil
          -- 2px accent underline on the focused task (.wm-task.is-focus)
          one("line").bottom = f and palette.dpx(2) or 0
          if f then one("line").color = accent end -- no edge to paint without focus
          self.vimado_focused = f
        end
        self.render()
      end,
      update_callback = function(self) self.render() end,
    },
  }

  -- #168: hide it while the viewed tags hold fewer than wibar.tasklist_min clients.
  -- Counts what the tasklist would list (currenttags filter), minimized included.
  local function sync()
    local mins = {}
    for _, c in ipairs(s.all_clients or {}) do
      if awful.widget.tasklist.filter.currenttags(c, s) then mins[#mins + 1] = c.minimized and true or false end
    end
    tl.visible = aux.tasklist_shown(config.wibar.tasklist_min, mins)
  end
  -- once per pass: between a switch's two property::selected no tag is viewed,
  -- and syncing there hid and showed the list, a relayout of the bar each time
  local queued = false
  local function queue_sync()
    if queued then return end
    queued = true
    gears.timer.delayed_call(function()
      queued = false
      if s.valid then sync() end
    end)
  end
  -- what a task draws that awful's tasklist doesn't watch: the letter marks
  -- (#164), the class, and a bare client's glyphs and titlebar (#322)
  local function refresh() tl._do_tasklist_update() end
  local watched = { "property::vimado_mark", "property::class", "property::fullscreen", "property::marked",
    "property::vimado_frozen", "property::vimado_scratch", "property::vimado_agent", "property::vimado_docked", "vimado::titlebar" }
  for _, name in ipairs(watched) do client.connect_signal(name, refresh) end
  -- the master is no client property: re-check it per layout pass, update on a change
  local master
  local function on_arrange()
    local m = mastermod.pick(awful.client.tiled(s))
    if m ~= master then master = m; refresh() end
  end
  s:connect_signal("arrange", on_arrange)
  ink.subscribe(refresh)
  undo[#undo + 1] = function()
    for _, name in ipairs(watched) do client.disconnect_signal(name, refresh) end
    ink.unsubscribe(refresh)
  end
  local sigs = { "tagged", "untagged", "property::minimized", "property::hidden" }
  -- no screen check: on a screen move c.screen is already the new one when "untagged" fires
  local function on_client() queue_sync() end
  for _, name in ipairs(sigs) do client.connect_signal(name, on_client) end
  local function on_client_tag(t) if t.screen == s then queue_sync() end end
  s:connect_signal("tag::history::update", queue_sync)
  tag.connect_signal("property::selected", on_client_tag)
  undo[#undo + 1] = function()
    for _, name in ipairs(sigs) do client.disconnect_signal(name, on_client) end
    tag.disconnect_signal("property::selected", on_client_tag)
  end
  sync()
  tl.vimado_plan = plan
  return tl
end

-- Zb (mod+shift+z b): show/hide the gutter on every screen; the top taglist flips
-- between viewed-only and all tags. gutter = "auto": s alone (default the
-- focused screen), pinned (vimado/autogutter.lua).
function W.toggle_aux(s)
  if auto() then return require("vimado.autogutter").zb(s or awful.screen.focused()) end
  shown_all = not shown_all
  for sc in screen do require("vimado.sidebar").show(sc, shown_all) end
end

-- the taglist's cell (#767): the viewed line's tag while the gutter shows,
-- the deck (vimado/bardeck.lua) while it hides. Both stay built; the hidden
-- one does no work (the taglist lists nothing, the deck skips its renders)
-- The viewed line's tag changes width with its title (#730: a master's
-- program), which moved every cell after it on each switch (#781). Reserve
-- the widest title's room (capped, ellipsized inside it), taken again when a
-- title or the lines change, never per switch. `measure(t)` is the active
-- label's text width, `pad` the cell's side padding.
local CAP_CHARS = 24
-- 4.3 only: under somewm Clay already solves the box and the bar outgrew a
-- narrowed screen (test-somewm "screens"), so the cell stays natural there.
local function reserve(s, list, undo, measure, pad, probe)
  if compat.somewm then return list end
  local cap = measure(nil, probe) + 2 * pad
  local inner = wibox.widget{ list, strategy = "max", width = cap, widget = wibox.container.constraint }
  local outer = wibox.widget{ inner, strategy = "min", width = 0, widget = wibox.container.constraint }
  local pending = false
  local function update()
    pending = false
    if not s.valid then return end
    local most = 0
    for _, t in ipairs(s.tags) do most = math.max(most, measure(t)) end
    local w = math.min(cap, most + 2 * pad)
    if outer.width ~= w then outer.width = w end
  end
  local function schedule()
    if pending then return end
    pending = true
    gears.timer.delayed_call(update)
  end
  local function on_lines(on) if on == s then schedule() end end
  local function on_tag(t) if t.screen == s then schedule() end end
  awesome.connect_signal("vimado::lines", on_lines)
  tag.connect_signal("property::name", on_tag)
  undo[#undo + 1] = function()
    awesome.disconnect_signal("vimado::lines", on_lines)
    tag.disconnect_signal("property::name", on_tag)
  end
  update()
  return outer
end

local function text_px(s, font, text)
  local tb = wibox.widget{ font = font, markup = text, widget = wibox.widget.textbox }
  return (compat.preferred_size(tb, s))
end

local function with_deck(s, list, undo, measure, pad, probe)
  list = reserve(s, list, undo, measure, pad, probe)
  local d = require("vimado.bardeck").new(s, undo)
  local function flip(on_s)
    if on_s and on_s ~= s then return end
    local on = not shown(s)
    list.visible, d.visible = not on, on
    d:show(on)
  end
  awesome.connect_signal("vimado::gutter_shown", flip)
  undo[#undo + 1] = function() awesome.disconnect_signal("vimado::gutter_shown", flip) end
  flip()
  return wibox.widget{ list, d, layout = wibox.layout.fixed.horizontal }
end

-- vimado AI pill, before the clock; an empty slot unless config.ai is set
local function ai_pill_slot(undo)
  if not config.ai then return wibox.layout.fixed.horizontal() end
  return require("vimado.ai.wibar_pill").slot(undo)
end

-- keyboard layout chip, before the agent cell (#82): the active xkb group's
-- name, only while more than one is loaded (setxkbmap -layout us,es). Click
-- or Zi for the next one. manga: mono lowercase on the bar; nahui: the sys
-- cells' caps label and value.
function W.next_keyboard_layout()
  local _, n = xkb.groups(awesome.xkb_get_group_names())
  if n > 1 then awesome.xkb_set_layout_group(xkb.next(awesome.xkb_get_layout_group(), n)) end
end

local function kbd_slot(undo, gutter)
  local role, manga = palette.role, palette.skin == "manga"
  local val = wibox.widget{ font = (manga or gutter) and palette.fonts.mono_xs or palette.fonts.shell_sm,
    widget = wibox.widget.textbox }
  local row = val
  if not manga and not gutter then
    local lbl = wibox.widget{ font = palette.fonts.shell_2xs, widget = wibox.widget.textbox }
    ui.set_caps(lbl, span(role.fg_3, "KEY"), 690)
    row = wibox.widget{ lbl, val, spacing = palette.px(5), layout = wibox.layout.fixed.horizontal }
  end
  local cell
  if gutter then
    -- the gutter's foot (#766, BarSpace .bs-kbd): the name alone in a 1px border-default box
    cell = wibox.widget{
      { val, left = palette.px(4), right = palette.px(4), top = palette.px(2), bottom = palette.px(2),
        widget = wibox.container.margin },
      margins = palette.dpx(1), color = role.border_default, widget = wibox.container.margin }
  else
    cell = wibox.widget{
      { row, valign = "center", widget = wibox.container.place },
      left = palette.pad(manga and 8 or 10), right = palette.pad(manga and 8 or 10),
      widget = wibox.container.margin }
  end
  local function paint()
    local groups, n = xkb.groups(awesome.xkb_get_group_names())
    cell.visible = n > 1
    local name = groups[awesome.xkb_get_layout_group() + 1] or "?"
    val.markup = span(gutter and role.fg_2 or manga and role.wibar_fg or role.fg_1, esc(name))
  end
  paint()
  for _, sig in ipairs{ "xkb::group_changed", "xkb::map_changed" } do
    awesome.connect_signal(sig, paint)
    undo[#undo + 1] = function() awesome.disconnect_signal(sig, paint) end
  end
  cell:buttons(gears.table.join(awful.button({}, 1, W.next_keyboard_layout)))
  return cell
end

-- the on-screen keyboard's button (#464), before the keyboard layout chip, at
-- touch / tv only: nahui the 24-grid keyboard pictogram, manga the word `kbd`;
-- idle in skin.traits.bar_button_ink (#634), fg-1 / wibar-fg while the keyboard is shown. A hit_min-wide target.
local function osk_slot(undo)
  local oskbar = require("vimado.oskbar")
  local d = palette.metrics.density
  if (d ~= "touch" and d ~= "tv") or not oskbar.toggles() then return wibox.layout.fixed.horizontal() end
  local role, manga = palette.role, palette.skin == "manga"
  local idle = role[require("vimado.skin").traits[palette.skin].bar_button_ink]
  local mark
  if manga then
    mark = wibox.widget{ font = palette.fonts.mono_xs, widget = wibox.widget.textbox }
  else
    mark = lineicon.new("keyboard", idle, palette.px(14))
  end
  local function paint(shown)
    local col = shown and (manga and role.wibar_fg or role.fg_1) or idle
    if manga then mark.markup = span(col, esc(require("vimado.skin").t("osk_button"))) else mark.color = col end
  end
  paint(oskbar.shown())
  awesome.connect_signal("vimado::osk", paint)
  undo[#undo + 1] = function() awesome.disconnect_signal("vimado::osk", paint) end
  local cell = wibox.widget{
    { mark, halign = "center", valign = "center", widget = wibox.container.place },
    strategy = "min", width = palette.metrics.hit_min, widget = wibox.container.constraint }
  cell:buttons(gears.table.join(awful.button({}, 1, function() oskbar.toggle() end)))
  return cell
end

-- the palette's touch button (#465), before the keyboard's, at touch / tv
-- only: nahui the 24-grid palette pictogram, manga the word `cmd`, idle in skin.traits.bar_button_ink (#634).
-- A hit_min-wide target; it opens the command palette.
local function palette_slot()
  local d = palette.metrics.density
  if d ~= "touch" and d ~= "tv" then return wibox.layout.fixed.horizontal() end
  local role = palette.role
  local idle = role[require("vimado.skin").traits[palette.skin].bar_button_ink]
  local mark
  if palette.skin == "manga" then
    mark = wibox.widget{ font = palette.fonts.mono_xs, widget = wibox.widget.textbox,
      markup = span(idle, esc(require("vimado.skin").t("palette_button"))) }
  else
    mark = lineicon.new("palette", idle, palette.px(14))
  end
  local cell = wibox.widget{
    { mark, halign = "center", valign = "center", widget = wibox.container.place },
    strategy = "min", width = palette.metrics.hit_min, widget = wibox.container.constraint }
  cell:buttons(gears.table.join(awful.button({}, 1, function() require("vimado.cmdpalette").open() end)))
  return cell
end

-- 1px section rule on the left / right of w (wm-bar-sep)
local function rule_l(w, col)
  return wibox.widget{ w, left = palette.dpx(1), color = col or palette.role.wibar_border, widget = wibox.container.margin }
end
local function rule_r(w, col)
  return wibox.widget{ w, right = palette.dpx(1), color = col or palette.role.wibar_border, widget = wibox.container.margin }
end

-- one timer for every screen's agent dot: they dim and light together, and
-- it runs only while a dot is pulsing
local pulsing, pulse_timer, pulse_dim = {}, nil, false
local function agent_pulse(dot, on)
  pulsing[dot] = on or nil
  -- a dot joining a running pulse takes its phase, or it blinks inverted
  if on then dot.dim = pulse_dim end
  if next(pulsing) and not pulse_timer then
    pulse_timer = gears.timer{ timeout = 0.7, autostart = true, callback = function()
      pulse_dim = not pulse_dim
      for d in pairs(pulsing) do
        d.dim = pulse_dim
      end
    end }
  elseif not next(pulsing) and pulse_timer then
    pulse_timer:stop()
    pulse_timer, pulse_dim = nil, false
  end
end

-- MCP agent cell, before the clock (design: components/Agent): shows that an
-- agent can drive the session, and what it is doing, so control is never
-- invisible. It never wears the ink or accent (vimado's own marks) or ai: the
-- `agent` role marks it, `danger` a refusal. manga's bar takes no hue at 3:1,
-- so there the word carries it, in an inverted chip; nahui shows an agent
-- dot. State and look come from vimado.agent via vimado.mcp.ack. An empty slot
-- unless config.mcp.
local function agent_slot(undo, s)
  if not config.mcp then return wibox.layout.fixed.horizontal() end
  local agent, ack = require("vimado.agent"), require("vimado.mcp.ack")
  local role, skin = palette.role, palette.skin
  local manga = skin == "manga"
  local label = wibox.widget{ font = manga and palette.fonts.mono_xs or palette.fonts.shell_xs,
    widget = wibox.widget.textbox }
  local body, rule, inset, chip, dot
  local look = {}
  if manga then
    rule = wibox.widget{ wibox.widget.textbox(), bg = role.agent, forced_width = palette.px(3),
      widget = wibox.container.background }
    inset = wibox.widget{ label, widget = wibox.container.margin }
    -- the rule sits inside the design's 9px inset: 3px rule + 6px = text at 9px
    chip = wibox.widget{ { rule, inset, layout = wibox.layout.fixed.horizontal },
      forced_height = palette.px(18), widget = wibox.container.background }
    body = chip
  else
    -- 6px: filled, or a 1px ring inside it (listening); `dim` is the pulse's low phase
    dot = draw.dot{ size = palette.px(6), line = palette.dpx(1) }
    body = wibox.widget{ { dot, valign = "center", widget = wibox.container.place }, label,
      layout = wibox.layout.fixed.horizontal }
  end
  local cell = wibox.widget{
    { body, valign = "center", widget = wibox.container.place },
    left = palette.pad(manga and 6 or 8), right = palette.pad(manga and 6 or 8), widget = wibox.container.margin }
  if not manga and s then -- nahui: the tight padding while the gutter shows (#769)
    local function tight(sc)
      if sc ~= s or not s.valid then return end
      local n = palette.pad(gutteritems.fit(gutteritems.compact(s.vimado_gutter_shown), 8))
      cell.left, cell.right = n, n
    end
    awesome.connect_signal("vimado::gutter_shown", tight)
    undo[#undo + 1] = function() awesome.disconnect_signal("vimado::gutter_shown", tight) end
    tight(s)
  end

  -- nahui pulses the dot while acting (a 0.7s toggle, the AI pill's rate)
  local pulse = false
  local function stop_pulse()
    if pulse then agent_pulse(dot, false) end
    pulse = false
    if dot then dot.dim = false end
  end

  local function paint(st)
    look = agent.style(st, skin, role)
    local text = look.label and esc(look.label) or ""
    if look.bold then text = "<b>" .. text .. "</b>" end
    label.markup = look.label and span(look.fg, text) or ""
    if manga then
      local c = look.chip
      chip.bg = c and c.bg or nil
      rule.visible = c ~= nil and c.rule ~= nil
      inset.left = c and palette.px(6) or 0
      inset.right = c and palette.px(6) or 0
    else
      body.spacing = look.label and palette.px(5) or 0
      -- a hold's wake-up repaints the same state: only a change of state may
      -- touch the running pulse, or a held acting state would restart the blink
      if not look.pulse then stop_pulse() end
      if look.pulse and not pulse then
        pulse = true
        agent_pulse(dot, true)
      end
      local d = look.dot or {}
      dot.ring, dot.color = d.ring or false, d.fill or false
    end
  end
  paint(ack.state())
  awesome.connect_signal("vimado::agent_state", paint)
  undo[#undo + 1] = function()
    awesome.disconnect_signal("vimado::agent_state", paint)
    stop_pulse()
  end

  -- hover: who, what is allowed, the last tool (names only, never arguments)
  local tip = ui.tooltip{ objects = { cell }, timer_function = function() return esc(ack.tooltip()) end }
  undo[#undo + 1] = function()
    tip:remove_from_object(cell)
    tip.visible = false
  end
  if manga then return cell end
  -- .wm-tooltip-tip sits 8px off its trigger: keep the tip clear of the bar's edge
  local gap = palette.px(8)
  tip:get_wibox():connect_signal("property::y", function(w)
    local bar = w.screen and w.screen.mywibar
    if not (w.visible and bar) then return end
    local floor = bar.y + bar.height + gap
    if w.y < floor and w.y >= bar.y then w.y = floor end
  end)
  -- .wm-agent: border-left wm-bar-sep
  return rule_l(cell)
end

-- modal mode chip, right after the layout cell (design: components/Modal, #159).
-- Shows the mode while one holds (vimado::modal from vimado/modes.lua), the muted
-- idle word otherwise (#581), and is absent with config.modal off. The word carries the mode, the colour is a mark:
-- nahui a fg-1 word over a 2px mode rule, manga an inverted chip with a 3px rule.
-- the recording badge (#791): a bold chip after the word, text over the urgent ink.
-- `probe`: the same glyphs for the width, no colours.
local function badge_markup(b, probe)
  local pad = "\u{a0}"
  local inner = "<b>" .. pad .. esc(b.text) .. pad .. "</b>"
  if probe then return " " .. inner end
  return " <span foreground='" .. b.fg .. "' background='" .. b.bg .. "'>" .. inner .. "</span>"
end

local function mode_slot(undo)
  if not config.modal then return wibox.layout.fixed.horizontal() end
  local modechip, modes = require("vimado.modechip"), require("vimado.modes")
  local role, manga = palette.role, palette.skin == "manga"
  local text = wibox.widget{ font = palette.fonts.mono_xs, widget = wibox.widget.textbox }
  local pending = wibox.widget{ font = palette.fonts.mono_xs, widget = wibox.widget.textbox }
  local pending_box
  local body, rule, chip, name
  if manga then
    rule = wibox.widget{ wibox.widget.textbox(), forced_width = palette.px(3), widget = wibox.container.background }
    local inset = wibox.widget{ text, left = palette.px(4), right = palette.px(4), widget = wibox.container.margin }
    chip = wibox.widget{ { rule, inset, layout = wibox.layout.fixed.horizontal },
      forced_height = palette.px(18), widget = wibox.container.background }
    body = chip
  else
    -- wm-mode .name: the 2px rule is the bottom of a bar-high box around the
    -- name alone (bundle.css:2734,2742); the pending keys sit beside it, unruled
    name = wibox.widget{ { text, valign = "center", widget = wibox.container.place },
      bottom = palette.dpx(2), widget = wibox.container.margin }
    -- the gap is the pending box's own left margin: a fixed layout's spacing
    -- would stay after the name with nothing beside it
    pending_box = wibox.widget{ { pending, valign = "center", widget = wibox.container.place },
      widget = wibox.container.margin }
    body = wibox.widget{ name, pending_box, layout = wibox.layout.fixed.horizontal }
  end
  local inner = wibox.widget{
    manga and { body, valign = "center", widget = wibox.container.place } or body,
    left = palette.pad(manga and 3 or 6), right = palette.pad(manga and 3 or 6), widget = wibox.container.margin }
  -- fixed width (#581): padded to the widest mode word + four pending keys + the
  -- recording badge (#791), so a mode enter / exit changes the chip's paint, not
  -- the bar's layout. "min": a mode registered later and wider still fits.
  local labels = {}
  for i, m in ipairs(modes.modes()) do labels[i] = m.label end
  local probe = wibox.widget{ font = palette.fonts.mono_xs, widget = wibox.widget.textbox }
  local widest = 0
  for _, w in ipairs(modechip.words(labels, palette.skin)) do
    probe.markup = esc(w)
    widest = math.max(widest, (compat.preferred_size(probe)))
  end
  probe.markup = " " .. esc(modechip.PENDING_SAMPLE) .. badge_markup({ text = "@a", fg = "", bg = "" }, true)
  widest = widest + (compat.preferred_size(probe))
  -- the chrome around the text: manga's rule + inset + outer pads, nahui's pads
  local chrome = manga and (palette.px(3) + 2 * palette.px(4) + 2 * palette.pad(3)) or 2 * palette.pad(6)
  local cell = wibox.widget{ inner, strategy = "min",
    width = math.max(math.ceil(widest) + chrome, palette.metrics.hit_min),
    widget = wibox.container.constraint }
  -- a touch route into the modal layer (#465): in insert a tap enters normal
  -- mode, in a mode it is Escape (back, or leave)
  cell:buttons(gears.table.join(awful.button({}, 1, function()
    if modes.info() then modes.press("Escape") else modes.enter("normal") end
  end)))
  local function paint(info)
    local st = modechip.style(info, palette.skin, role)
    local m = span(st.name_fg, esc(st.word))
    local b = st.badge and badge_markup(st.badge) or ""
    if manga then
      m = m .. b
      if st.pending then m = m .. span(st.pending_fg, " " .. esc(st.pending)) end
      text.markup = m
      chip.bg = st.bg
      rule.bg = st.rule
    else
      text.markup = m
      pending.markup = b:sub(2) .. (st.pending and span(st.pending_fg, (b ~= "" and " " or "") .. esc(st.pending)) or "")
      pending_box.left = (st.pending or st.badge) and palette.px(6) or 0
      name.color = st.color
    end
  end
  -- the macro recording (#281): shown in a mode's chip, alone in insert
  local recording = modes.macro_recording()
  local function on_modal(event, info) paint(modechip.from_event(event, info, recording)) end
  local function on_macro()
    recording = modes.macro_recording()
    paint(modes.info() or modechip.from_event("exit", nil, recording))
  end
  on_macro()
  awesome.connect_signal("vimado::modal", on_modal)
  awesome.connect_signal("vimado::macro", on_macro)
  undo[#undo + 1] = function()
    awesome.disconnect_signal("vimado::modal", on_modal)
    awesome.disconnect_signal("vimado::macro", on_macro)
  end
  return cell
end

-- register chip (#596, vimado/regchip.lua), after the mode chip: while a
-- register holds a cut, hidden client, `" 3` and the first class glyphs; no
-- cell otherwise. Repaints on vimado::registers (vimado/modes/operate.lua), never
-- polls. Click or tap (long press too, vimado/hold.lua) opens the palette's
-- `reg`; hit_min wide at least. Absent with config.modal off: nothing cuts.
local function reg_slot(undo)
  if not config.modal then return wibox.layout.fixed.horizontal() end
  local regchip, operate = require("vimado.regchip"), require("vimado.modes.operate")
  local st = regchip.style(palette.skin, palette.role)
  local text = wibox.widget{ font = palette.fonts.mono_xs, widget = wibox.widget.textbox }
  local chip = wibox.widget{
    { text, left = palette.px(6), right = palette.px(6), widget = wibox.container.margin },
    bg = st.bg, forced_height = palette.px(st.frame and 16 or 18),
    shape = st.radius > 0 and function(cr, w, h) gears.shape.rounded_rect(cr, w, h, palette.dpx(st.radius)) end or nil,
    widget = wibox.container.background }
  -- manga's pocket: a 1px frame as a margin colour (a shape border trips Clay on somewm)
  local framed = st.frame
    and wibox.widget{ chip, margins = palette.dpx(1), color = st.frame, widget = wibox.container.margin } or chip
  local cell = wibox.widget{
    { { framed, left = palette.pad(4), right = palette.pad(4), widget = wibox.container.margin },
      valign = "center", widget = wibox.container.place },
    strategy = "min", width = palette.metrics.hit_min, widget = wibox.container.constraint }
  local function paint()
    local classes = {}
    for _, c in ipairs(client.get()) do classes[compat.client_id(c)] = c.class end
    local held = regchip.state(operate.registers:list(), operate.held_ids(), classes)
    cell.visible = held ~= nil
    if not held then return end
    local w = regchip.words(held)
    text.markup = span(st.mark, esc(w.mark)) .. " " .. span(st.count, w.count) .. " " .. span(st.glyph, esc(w.glyphs))
  end
  paint()
  awesome.connect_signal("vimado::registers", paint)
  undo[#undo + 1] = function() awesome.disconnect_signal("vimado::registers", paint) end
  local function open() require("vimado.cmdpalette").registers() end
  cell:buttons(gears.table.join(hold.button(open, open), awful.button({}, 3, open)))
  return cell
end

-- ── nahui bar (components/Bar, fllowm shell) ──────────────────────────────
-- launch mark · tags · layout glyph · Mod+r hint | focused title |
-- cpu/mem/net · tray · agent · AI pill · plain clock. No tasklist, no aux
-- toggle cell (not in the design; Zb still flips the taglist).
-- the nahui launcher cell (#799): the accent ビ on the launch ground
local function nahui_launch(open_cb)
  local bg = wibox.widget{ square(require("vimado.gutterfoot").mark{ ground = false }),
    bg = palette.role.launch_bg, widget = wibox.container.background }
  bg:buttons(gears.table.join(awful.button({}, 1, function() open_cb() end)))
  return rule_r(bg), bg
end

-- the focused tag's 2px accent top bracket and the round 3px occupied dot
-- (.wm-tag.is-focus::before / .is-occupied::after), stacked over the label:
-- the bracket a top margin's colour, the dot 2px up from the bottom centre
local function tag_marks()
  return {
    { { id = "occ", widget = function() return draw.dot{ size = palette.px(3) } end },
      bottom = palette.px(2), widget = wibox.container.margin },
    valign = "bottom", halign = "center", widget = wibox.container.place,
  }
end

local function nahui_taglist(s)
  local role = palette.role
  return awful.widget.taglist{
    screen = s,
    filter = function(t) return shown(t.screen) and t.selected end, -- hidden gutter: the deck (#767)
    buttons = gears.table.join(
      hold.button(function(t) t:view_only() end, awful.tag.viewtoggle),
      awful.button({ "Shift" }, 1, awful.tag.viewtoggle),
      awful.button({ "Control" }, 1, awful.tag.viewtoggle),
      awful.button({}, 3, awful.tag.viewtoggle)),
    layout = { spacing = 0, layout = wibox.layout.fixed.horizontal },
    update_function = keep_children(),
    widget_template = {
      { {
        {
          { {
              { id = "num", font = palette.fonts.shell, widget = wibox.widget.textbox },
              { id = "name", font = palette.fonts.shell_xs, widget = wibox.widget.textbox },
              id = "label", spacing = palette.px(5), layout = wibox.layout.fixed.horizontal },
            halign = "center", widget = wibox.container.place },
          left = palette.pad(7), right = palette.pad(7), widget = wibox.container.margin,
        },
        strategy = "min", width = palette.metrics.hit_min, widget = wibox.container.constraint,
      },
      { tag_marks(), id = "bracket", top = palette.px(2), widget = wibox.container.margin },
      layout = wibox.layout.stack },
      widget = wibox.container.background,
      create_callback = function(self, t)
        local function one(id) return self:get_children_by_id(id)[1] end
        local drawn
        self.render = function()
          local occ = states.tag_occupied(t)
          local urgent = not t.selected and states.tag_urgent(t)
          local primary = t == aux.primary_tag(s)
          local key = table.concat({ t.index, t.name or "", tostring(t.selected), tostring(occ),
            tostring(urgent), tostring(primary) }, "\0")
          if key == drawn then return end
          drawn = key
          local fg, bg, num_fg
          if t.selected then fg, bg = role.tag_fg_focus, role.tag_bg_focus; num_fg = fg
          elseif urgent then fg, bg = role.tag_fg_urgent, role.danger_soft; num_fg = fg
          else fg, num_fg = occ and role.tag_fg_occupied or role.tag_fg_empty, role.tag_num end
          -- names on occupied or viewed tags; the focused one at 85% (opacity .85)
          local named = occ or t.selected
          local name_fg = t.selected and palette.blend(fg, bg, 0.85) or role.fg_3
          one("num").markup = span(num_fg, t.index)
          one("name").markup = named and span(name_fg, esc(t.name)) or ""
          one("name").visible = named
          -- the gap is for the name: without one the numeral stays centred
          one("label").spacing = named and palette.px(5) or 0
          self.bg = bg
          one("bracket").color = primary and role.accent or nil
          one("occ").color = occ and role.tag_occ or false
        end
        self.render()
      end,
      update_callback = function(self) self.render() end,
    },
  }
end

-- layoutbox: the 14px pictogram only (fg-2), the switcher's shapes
local function nahui_layout(s, undo)
  local pict = ui.pictogram(palette.px(14), 2)  -- 2 units = ~1px at 14px, the svg's 1.75/24
  pict.color = palette.role.fg_2
  local pictograms = require("vimado.pictograms")
  local function upd()
    pict.shapes = pictograms.shapes[awful.layout.get(s).name] or {}
  end
  s:connect_signal("tag::history::update", upd)
  tag.connect_signal("property::layout", upd)
  undo[#undo + 1] = function() tag.disconnect_signal("property::layout", upd) end
  upd()
  local cell = square(pict)
  layout_tip(cell, s)
  cell:buttons(gears.table.join(
    hold.button(function() awful.layout.inc(1, s) end, function() awful.layout.inc(-1, s) end),
    awful.button({}, 3, function() awful.layout.inc(-1, s) end)))
  return rule_r(cell)
end

-- "Mod+r launcher" (.wm-bar-prompt): Mod in accent, the rest fg-3. It gives
-- way to the bar tabs (#707): "Mod+r", then nothing, as bartab.hint picks
-- from s.vimado_hint's levels (their widths) on each tab plan.
local function nahui_hint(s, undo)
  local tb = wibox.widget{ font = palette.fonts.shell_sm, widget = wibox.widget.textbox }
  local glyph = require("vimado.gutterfoot").mark{ size = palette.px(16), ground = false }
  local w = wibox.widget{ tb, left = palette.pad(10), right = palette.pad(10), widget = wibox.container.margin }
  local texts = { "+r launcher", "+r" }
  local function markup(i) return span(palette.role.accent, "Mod") .. span(palette.role.fg_3, texts[i]) end
  local h = { levels = {}, level = 1 }
  local text_levels = {}
  for i = 1, #texts do
    tb.markup = markup(i)
    text_levels[i] = math.ceil((compat.preferred_size(tb))) + 2 * palette.pad(10)
  end
  text_levels[#texts + 1] = 0
  -- with the gutter shown nothing: the corner holds the launcher (#790) and the
  -- tabs take the room. A launcher left out of the gutter keeps one glyph here
  -- (#769; click: the launcher, tooltip: its key), on the tight padding
  local glyph_pad = gutteritems.fit(true, 8)
  local glyph_levels = { palette.px(16) + 2 * palette.pad(glyph_pad), 0 }
  local compact, gone
  local want
  local tip = ui.tooltip{ objects = {}, text = "Mod+r" }
  local function draw_level()
    local last = compact and 1 or #texts
    w.visible = not gone and h.level <= last
    if not w.visible then return end
    if compact then return end
    tb.markup = markup(h.level)
  end
  -- called from a layout pass: the change waits for it to end
  function h.set(i)
    if i == h.level then return end
    h.level = i
    if want then return end
    want = true
    gears.timer.delayed_call(function()
      want = nil
      draw_level()
    end)
  end
  local function mode(sc)
    if sc ~= s or not s.valid then return end
    local on = gutteritems.compact(s.vimado_gutter_shown)
    local out = gutteritems.corner(s.vimado_gutter_shown, s.vimado_gutter_items,
      s.manga_aux_mode and s.manga_aux_mode.orient)
    if on == compact and out == gone then return end
    compact, gone = on, out
    h.levels, h.level = out and { 0 } or on and glyph_levels or text_levels, 1
    w.left, w.right = palette.pad(on and glyph_pad or 10), palette.pad(on and glyph_pad or 10)
    w.widget = on and glyph or tb
    if on then tip:add_to_object(w) else tip:remove_from_object(w); tb.markup = markup(1) end
    w.visible = not out
  end
  w:buttons(gears.table.join(awful.button({}, 1, function()
    if compact then require("vimado.launcher").open() end
  end)))
  awesome.connect_signal("vimado::gutter_shown", mode)
  awesome.connect_signal("vimado::gutter_items", mode)
  undo[#undo + 1] = function()
    awesome.disconnect_signal("vimado::gutter_shown", mode)
    awesome.disconnect_signal("vimado::gutter_items", mode)
    tip:remove_from_object(w)
    tip.visible = false
  end
  mode(s)
  s.vimado_hint = h
  return w
end

-- the focused client's "app · title", centred in the space between the
-- left and right groups (justify-content: safe center), the title ellipsized
local function nahui_title(s, undo, fx)
  local role = palette.role
  local app = wibox.widget{ font = palette.fonts.shell, widget = wibox.widget.textbox }
  local dotw = wibox.widget{ font = palette.fonts.shell, markup = span(role.fg_4, "·"), widget = wibox.widget.textbox }
  local title = wibox.widget{ font = palette.fonts.shell, ellipsize = "end", widget = wibox.widget.textbox }
  -- a window title: vimado_widget_tree withholds it without the MCP private tier
  rawset(title, "vimado_private", true)
  local row = wibox.widget{ app, dotw, title, spacing = palette.px(10), layout = wibox.layout.fixed.horizontal }
  local function upd()
    local c = client.focus
    row.visible = c ~= nil and c.screen == s
    if not row.visible then return end
    local dim = fx.look and fx.look.dim -- an other screen's bar (#519)
    local n = termname.client(c, config) -- a terminal's program (#710)
    local l = bartab.label(c, true, config.tasklist.max_chars, n)
    app.markup = "<span font_weight='500'>" .. span(dim or role.fg_1, esc(l.app)) .. "</span>"
    title.markup = span(role.fg_3, esc(l.title))
  end
  for _, sig in ipairs{ "focus", "unfocus", "property::name", "property::class" } do
    client.connect_signal(sig, upd)
  end
  fx.on(upd)
  undo[#undo + 1] = function()
    for _, sig in ipairs{ "focus", "unfocus", "property::name", "property::class" } do
      client.disconnect_signal(sig, upd)
    end
  end
  upd()
  return wibox.widget{ { row, halign = "center", widget = wibox.container.place },
    left = palette.pad(10), right = palette.pad(10), widget = wibox.container.margin }
end

-- cpu sparkline (.wm-spark): 15 bars, 2px wide, 1px apart, 12px tall, accent
local SPARK_N = 15
local function spark(ring)
  local bw, gap, h = palette.px(2), palette.px(1), palette.px(12)
  local w = draw.spark{ n = SPARK_N, bar = bw, gap = gap, height = h,
    color = function() return palette.role.accent end,
    heights = function() return parse.spark_heights(ring, h) end }
  local p = wibox.widget{ w, valign = "center", widget = wibox.container.place }
  p.redraw = function() w:redraw() end
  return p
end

local function slurp(path)
  local f = io.open(path)
  if not f then return nil end
  local s = f:read("a"); f:close()
  return s
end

-- cpu · mem · net cells (.wm-widget): 9px tracked caps label, 11px value
local SYS_INTERVAL = 2  -- s: the timer and what vimado_widgets_state reports
local SYS_READS = "read /proc/stat /proc/meminfo /proc/net/route /proc/net/dev"

-- Folded (#326, .wm-widgets.is-folded): a lower-case letter and a compact
-- value per cell, no sparkline, no rules, polled vimado/fold.SLOW times less
-- often; the toggle (› / ‹) or Zf opens them (vimado::fold).
local function nahui_widgets(s, undo, fx)
  local role = palette.role
  local all = {}
  local function cell(id, extra)
    local lbl = wibox.widget{ widget = wibox.widget.textbox }
    local val = wibox.widget{ font = palette.fonts.shell_sm, markup = span(role.fg_1, "--"), widget = wibox.widget.textbox }
    local row = wibox.widget{ spacing = palette.px(5), layout = wibox.layout.fixed.horizontal }
    local pad = wibox.widget{ row, widget = wibox.container.margin }
    local o = { id = id, w = pad, open = span(role.fg_1, "--"), text = "--", alert = false, alert_fg = role.accent }
    -- an other screen's bar (#519) dims the values drawn in fg-1 or the accent; the alert
    -- colours (danger) keep theirs
    local function dimmed(m)
      local d = fx.look and fx.look.dim
      if not d then return m end
      return (m:gsub("foreground='(#%x+)'", function(c)
        if c == role.fg_1 or c == role.accent then return "foreground='" .. d .. "'" end
      end))
    end
    function o.paint()
      local m
      if o.folded then
        m = dimmed(span(o.alert and o.alert_fg or role.fg_1, esc(fold.short(o.text))))
      else
        m = dimmed(o.open)
      end
      if m ~= o.shown then val.markup, o.shown = m, m end
    end
    -- open: the unfolded markup; text, alert: the folded value
    function o.show(open, text, alert)
      o.open, o.text, o.alert = open, tostring(text), alert == true
      o.paint()
    end
    function o.fold(folded)
      o.folded = folded
      if folded then
        lbl.font, val.font = palette.fonts.shell_xs, palette.fonts.shell_xs
        lbl.forced_width = nil
        lbl.markup = span(role.fg_3, fold.label(id, true))
        row.spacing = palette.px(1)
        row.children = { lbl, val }
        pad.left, pad.right = palette.pad(4), palette.pad(4)
      else
        lbl.font, val.font = palette.fonts.shell_2xs, palette.fonts.shell_sm
        ui.set_caps(lbl, span(role.fg_3, fold.label(id, false)), 690)  -- letter-spacing .1em of 9px
        row.spacing = palette.px(5)
        row.children = extra and { lbl, extra, val } or { lbl, val }
        pad.left, pad.right = palette.pad(10), palette.pad(10)
      end
      o.paint()
    end
    all[#all + 1] = o
    return o
  end
  fx.on(function() for _, o in ipairs(all) do o.paint() end end)
  local ring = {}
  local sparkw = spark(ring)
  local cpu = cell("cpu", sparkw)
  local mem = cell("mem")
  local net = cell("net")
  local prev_cpu, prev_net, prev_t
  -- reads /proc in-process, so there is no command output: report what it read
  local h = watchers.add{ name = "sys", bar = "wibar", screen = s, command = SYS_READS, interval = SYS_INTERVAL }
  local function tick()
    local stat = slurp("/proc/stat")
    if stat then
      local cur = parse.cpu_times(stat:match("[^\n]+") or "")
      local pct = parse.cpu_pct(prev_cpu, cur); prev_cpu = cur
      if pct then
        parse.spark_push(ring, pct, SPARK_N)
        cpu.show(span(role.accent, pct .. "%"), pct)
        -- folded: the sparkline isn't shown, so it needn't repaint
        if not cpu.folded then sparkw.redraw() end
      end
    end
    local meminfo = slurp("/proc/meminfo") or ""
    local used = parse.meminfo_used(meminfo)
    local mpct = parse.meminfo_pct(meminfo)
    if used then
      -- .wm-widget.is-alert .val: accent, folded or not
      local hot = (mpct or 0) > 70
      mem.show(span(hot and role.accent or role.fg_1, used), mpct or "--", hot)
    end
    local iface = parse.default_iface(slurp("/proc/net/route") or "")
    local rx, tx = parse.net_bytes(iface and slurp("/proc/net/dev") or "", iface)
    local t = GLib.get_monotonic_time() / 1e6
    if rx and prev_net and prev_net.iface == iface then
      local dt = math.max(t - prev_t, 0.001)
      net.show(span(role.fg_1, esc(("↓%s ↑%s"):format(
        parse.rate((rx - prev_net.rx) / dt), parse.rate((tx - prev_net.tx) / dt)))),
        parse.rate_int((tx - prev_net.tx) / dt))
    elseif not rx then
      net.show(span(role.fg_1, "--"), "--")
    end
    prev_net, prev_t = rx and { iface = iface, rx = rx, tx = tx } or nil, t
    h:report(("mem %s iface %s"):format(used or "--", iface or "--"),
      not (stat and used) and "can't read /proc/stat or /proc/meminfo" or nil)
  end
  local timer = gears.timer{ timeout = SYS_INTERVAL, autostart = true, call_now = true, callback = tick }
  undo[#undo + 1] = function() timer:stop(); h:remove() end
  -- the gutter's own sys section polls while it shows (#769)
  local function pause(gone)
    if gone and timer.started then timer:stop()
    elseif not gone and not timer.started then timer:start(); tick() end
  end
  local rules = { rule_r(cpu.w, role.border_subtle), rule_r(mem.w, role.border_subtle) }
  local cells = wibox.widget{ rules[1], rules[2], net.w, layout = wibox.layout.fixed.horizontal }
  -- laptops: the battery poller's reading; danger while low and discharging (#84)
  local battery = require("vimado.widgets.battery")
  if battery.start() then
    local bat = cell("bat")
    bat.alert_fg = role.danger  -- folded too: the low value is danger, never the accent
    local function paint(b)
      local low = b.level ~= "ok"
      bat.show(span(low and role.danger or role.fg_1, (b.charging and "+" or "") .. b.pct .. "%"),
        (b.charging and "+" or "") .. b.pct, low)
    end
    if battery.state() then paint(battery.state()) end
    awesome.connect_signal("vimado::battery", paint)
    undo[#undo + 1] = function() awesome.disconnect_signal("vimado::battery", paint) end
    rules[#rules + 1] = rule_l(bat.w, role.border_subtle)
    cells:add(rules[#rules])
  end

  local ids = {}
  for _, o in ipairs(all) do ids[#ids + 1] = o.id end
  local toggle = wibox.widget{ font = palette.fonts.shell_xs, widget = wibox.widget.textbox }
  toggle:buttons(gears.table.join(awful.button({}, 1, folder.toggle)))
  local toggle_box = wibox.widget{ toggle, widget = wibox.container.margin }
  if folder.foldable(ids) then cells:add(toggle_box) end
  local function apply()
    local any = false
    for _, o in ipairs(all) do
      o.fold(folder.is_folded(o.id))
      any = any or o.folded
    end
    for i, r in ipairs(rules) do
      local w = any and 0 or palette.dpx(1)
      if i < 3 then r.right = w else r.left = w end
    end
    local open = folder.is_open()
    toggle.markup = span(role.fg_3, open and "‹" or "›")
    toggle_box.left, toggle_box.right = palette.pad(open and 6 or 2), palette.pad(6)
    local n = fold.interval(SYS_INTERVAL, cpu.folded and mem.folded and net.folded)
    if timer.timeout ~= n then
      timer.timeout = n
      if timer.started then timer:again() end
      h:set("interval", n)
    end
  end
  apply()
  awesome.connect_signal("vimado::fold", apply)
  undo[#undo + 1] = function() awesome.disconnect_signal("vimado::fold", apply) end
  return rule_l(cells), pause
end

-- --wibar-pad per density (tokens.json 8px; bundle.css touch 14px, tv 22px):
-- palette.pad scales from bar_pad's 14 and would give 8 at touch
local CLOCK_PAD = { normal = 8, touch = 14, tv = 22 }
local function clock_pad() return palette.dpx(CLOCK_PAD[palette.metrics.density] or CLOCK_PAD.normal) end

-- plain clock (.wm-clock): "Thu, Oct 22 ·" then the time, no fill block.
-- Returns the cell and its background box (the edge gradient repaints it).
local function nahui_clock(undo)
  local role = palette.role
  local day = wibox.widget{ font = palette.fonts.shell, widget = wibox.widget.textbox }
  local time = wibox.widget{ font = palette.fonts.shell, widget = wibox.widget.textbox }
  local function tick()
    -- %e pads with a space; the design writes "Oct 2"
    day.markup = span(role.clock_day, esc(os.date("%a, %b ") .. tonumber(os.date("%d")) .. " ·"))
    time.markup = span(role.clock_fg, os.date("%H:%M"))
  end
  local timer = gears.timer{ timeout = 15, autostart = true, call_now = true, callback = tick }
  undo[#undo + 1] = function() timer:stop() end
  local bgw = wibox.widget{
    { { day, time, spacing = palette.px(8), layout = wibox.layout.fixed.horizontal },
      left = clock_pad(), right = clock_pad(), widget = wibox.container.margin },
    bg = role.clock_bg, widget = wibox.container.background }
  return rule_l(bgw), bgw
end

-- The bar's top edge gradient. With two or more screens (#519) the focused one's bar
-- takes the accent; on one screen the vivid themes' `wibar_edge` shows while a client
-- here has focus (vital's taskbar). Flat wibar_bg otherwise. `cells` ({ widget, role })
-- have opaque grounds of their own: the edge runs over them too.
-- While a mode holds here (mx.style, #518) the edge takes the mode's ink instead.
local function nahui_edge(s, undo, fx, mx, cells)
  local role = palette.role
  local height = palette.metrics.wibar_height
  local function grad(edge, body)
    return { type = "linear", from = { 0, 0 }, to = { 0, height }, stops = wibar_gradient.edge_stops(edge, body) }
  end
  local vivid = wibar_gradient.stops(role) ~= nil
  local drawn
  local function paint()
    local f = client.focus
    local edge = fx.look and fx.look.edge
    if not fx.state and vivid and f and f.screen == s then edge = role.wibar_edge end
    if mx.style then edge = mx.style.color end
    if edge == drawn then return end -- focus moving between clients of one screen repaints nothing
    drawn = edge
    draw.bg(s.mywibar, edge and grad(edge, role.wibar_bg) or nil, role.wibar_bg)
    for _, c in ipairs(cells) do c[1].bg = edge and grad(edge, role[c[2]]) or role[c[2]] end
  end
  fx.on(paint)
  mx.on(paint)
  if vivid then
    client.connect_signal("focus", paint)
    client.connect_signal("unfocus", paint)
    undo[#undo + 1] = function()
      client.disconnect_signal("focus", paint)
      client.disconnect_signal("unfocus", paint)
    end
  end
  paint()
end

-- the middle's tasks: bar tabs (#701, vimado/bartabs.lua) unless
-- titlebars_on_tiled brings the old look back (`old`: manga's tasklist,
-- nahui's title); a live toggle (vimado_config_apply) swaps them, each built
-- once. s.mytasklist: the tasklist shown, if any. somewm plans on the box's
-- solved width (#414), whichever is in it.
local function tasks_cell(s, o, old)
  local box = wibox.container.margin()
  local built = {}
  local function pick()
    local tabs = bartab.on(config)
    local key = tabs and "tabs" or "old"
    if not built[key] then
      built[key] = tabs and settle(require("vimado.bartabs").build(s, o.undo,
        { more = more_task(), keep = keep_children }), "_do_tasklist_update") or old()
    end
    local w = built[key]
    s.mytasklist = (tabs or palette.skin ~= "nahui") and w or nil
    if box.widget ~= w then box.widget = w end
  end
  pick()
  local function changed() if s.valid then pick() end end
  awesome.connect_signal("vimado::config_changed", changed)
  o.undo[#o.undo + 1] = function() awesome.disconnect_signal("vimado::config_changed", changed) end
  if compat.somewm then
    o.undo[#o.undo + 1] = compat.on_solved(s.mywibar, box, function(b)
      local t = s.mytasklist
      if t and t.vimado_plan then t.vimado_plan.solved(b) end
    end)
  end
  return box
end

-- the built-in cells (#650): id -> function(s, o) -> widget, o = { opts, undo, fx, edge };
-- an id missing from a skin's table (vimado/barslots.lua IDS) draws nothing on it.
-- nahui's launcher and clock have opaque grounds: they join o.edge (nahui_edge).
-- #769: the sys monitor is the gutter's while it shows (never polled twice);
-- the bar's again once it hides, or on a screen too short for the gutter's
local function nahui_sys(s, o)
  local cell, pause = nahui_widgets(s, o.undo, o.fx)
  local box = wibox.widget{ cell, widget = wibox.container.margin }
  local function apply(sc)
    if sc ~= s or not s.valid then return end
    local gone = gutteritems.sys_gone(s.vimado_gutter_shown, s.vimado_gutter_sys)
    if box.visible == gone then box.visible = not gone end
    pause(gone)
  end
  awesome.connect_signal("vimado::gutter_shown", apply)
  awesome.connect_signal("vimado::gutter_items", apply)
  o.undo[#o.undo + 1] = function()
    awesome.disconnect_signal("vimado::gutter_shown", apply)
    awesome.disconnect_signal("vimado::gutter_items", apply)
  end
  apply(s)
  return box
end

local BOTH = {
  mode = function(_, o) return mode_slot(o.undo) end,
  reg = function(_, o) return reg_slot(o.undo) end,
  ctls = function(s, o) return task_ctls(s, o.undo) end,
  palette = function() return palette_slot() end,
  osk = function(_, o) return osk_slot(o.undo) end,
  kbd = function(_, o) return kbd_slot(o.undo) end,
  agent = function(s, o) return agent_slot(o.undo, s) end,
  ai = function(_, o) return ai_pill_slot(o.undo) end,
}
local CELLS = {
  manga = {
    launcher = function(_, o) return launcher_button(o.opts.on_launcher or function() end, o.undo) end,
    aux = function(s, o) return aux_toggle(s, o.undo) end,
    taglist = function(s, o)
      s.mytaglist = settle(build_taglist(s, o.undo, o.fx), "_do_taglist_update")
      return sep(with_deck(s, s.mytaglist, o.undo, function(t, text)
        return text_px(s, palette.fonts.mono_sm, text or (t.index.."  "..esc(t.name)))
      end, palette.pad(10), ("0"):rep(CAP_CHARS)))
    end,
    layout = function(s, o) return sep(layoutbox(s, o.undo)) end,
    tasks = function(s, o)
      return tasks_cell(s, o, function() return settle(build_tasklist(s, o.undo), "_do_tasklist_update") end)
    end,
    tray = function() return wibox.widget.systray() end,
    clock = function(_, o) return clockw(o.undo) end,
  },
  nahui = {
    launcher = function(_, o)
      local w, bg = nahui_launch(o.opts.on_launcher or function() end)
      o.edge[#o.edge + 1] = { bg, "launch_bg" }
      return w
    end,
    taglist = function(s, o)
      s.mytaglist = settle(nahui_taglist(s), "_do_taglist_update")
      return rule_r(with_deck(s, s.mytaglist, o.undo, function(t, text)
        if text then return text_px(s, palette.fonts.shell_xs, text) end
        return text_px(s, palette.fonts.shell, t.index) + palette.px(5)
          + text_px(s, palette.fonts.shell_xs, esc(t.name))
      end, palette.pad(7), ("0"):rep(CAP_CHARS)))
    end,
    layout = function(s, o) return nahui_layout(s, o.undo) end,
    hint = function(s, o) return nahui_hint(s, o.undo) end,
    tasks = function(s, o) return tasks_cell(s, o, function() return nahui_title(s, o.undo, o.fx) end) end,
    sys = function(s, o) return nahui_sys(s, o) end,
    tray = function(_, o)
      local w = rule_l(wibox.widget{
        { wibox.widget.systray(), valign = "center", widget = wibox.container.place },
        left = palette.pad(10), right = palette.pad(10), widget = wibox.container.margin })
      -- no icons, no cell: its rule and pads would be a blank gap (#707)
      if type(awesome.systray) ~= "function" then return w end
      local function upd() w.visible = (awesome.systray()) > 0 end
      awesome.connect_signal("systray::update", upd)
      o.undo[#o.undo + 1] = function() awesome.disconnect_signal("systray::update", upd) end
      upd()
      return w
    end,
    clock = function(_, o)
      local w, bg = nahui_clock(o.undo)
      o.edge[#o.edge + 1] = { bg, "clock_bg" }
      return w
    end,
  },
}
for _, cells in pairs(CELLS) do
  for id, f in pairs(BOTH) do cells[id] = f end
end

-- the gutter's foot draws these bar cells as they are (#766, vimado/gutterfoot.lua)
function W.gutter_cell(id, undo)
  if id == "palette" then return palette_slot() end
  if id == "osk" then return osk_slot(undo) end
  if id == "kbd" then return kbd_slot(undo, true) end
end

-- a cell the gutter may take while it shows (#766, vimado/gutteritems.lua):
-- wrapped so its own visibility (nahui's empty tray, a one-layout kbd) stays
-- its own; hidden while the gutter on s shows and holds `id`. Runs on a
-- gutter show / hide or rebuild only, never on a line switch.
local function movable(s, id, w, undo)
  if not (w and gutteritems.movable(id)) then return w end
  local box = wibox.widget{ w, widget = wibox.container.margin }
  local function apply(sc)
    if sc ~= s or not s.valid then return end
    local hide = gutteritems.in_gutter(s.vimado_gutter_shown, s.vimado_gutter_items, id)
    if box.visible == hide then box.visible = not hide end
  end
  awesome.connect_signal("vimado::gutter_shown", apply)
  awesome.connect_signal("vimado::gutter_items", apply)
  undo[#undo + 1] = function()
    awesome.disconnect_signal("vimado::gutter_shown", apply)
    awesome.disconnect_signal("vimado::gutter_items", apply)
  end
  apply(s)
  return box
end

-- a user cell (#650): fn(ctx) -> widget | nil, guarded (ADR 0029): a raise or a
-- non-widget leaves the slot empty, logged with the user's file:line, toasted once
local function user_cell(e, ctx)
  local site = guard.site(e.fn, ("wibar.%s[%d]"):format(e.side, e.i))
  return guard.wrap(function(c)
    local w = e.fn(c)
    if w ~= nil and type(w) ~= "table" then
      error(("must return a widget or nil, got %s"):format(type(w)), 0)
    end
    return w
  end, nil, { title = "vimado · bar", site = site })(ctx)
end

-- the bar's three groups from config.wibar's lists, built in list order
-- (barslots.plan) -> left, center, right: left / right fixed groups as they
-- always were, the center an align (first, middle, third), each part nil when
-- empty and the widget itself when alone (today's align(nil, tasklist, ctls))
local function slots(s, o)
  local cells = CELLS[palette.skin]
  s.mytaglist, s.mytasklist, s.vimado_hint = nil, nil, nil -- set by their cells, when listed
  local function built(e)
    if e.id then
      if cells[e.id] then return movable(s, e.id, cells[e.id](s, o), o.undo) end
      -- a `cells` name (#655)
      local spec = require("vimado.usercells").find(config.cells, e.id)
      return spec and require("vimado.widgets.usercell").bar(s, spec, o)
    end
    return user_cell(e, { screen = s, skin = palette.skin, side = e.side,
      size = palette.metrics.wibar_height })
  end
  local function list(es)
    local out = {}
    for _, e in ipairs(es) do out[#out + 1] = built(e) end
    return out
  end
  local function part(es)
    local ws = list(es)
    if #ws <= 1 then return ws[1] end
    ws.layout = wibox.layout.fixed.horizontal
    return wibox.widget(ws)
  end
  local plan = barslots.plan(config.wibar)
  local left = list(plan.left)
  left.layout = wibox.layout.fixed.horizontal
  local c = plan.center
  local first, middle, third = part(c.first), part(c.middle), part(c.third)
  local center = wibox.layout.align.horizontal(first, middle, third)
  local right = list(plan.right)
  right.layout = wibox.layout.fixed.horizontal
  return left, center, right
end

-- the bar's root: `inner` with the gutter's corner (#790, vimado/corner.lua) at
-- the gutter's end, outside the bar's edge rules
local function with_corner(s, undo, inner)
  local cell, side = require("vimado.corner").cell(s, undo)
  local root = { layout = wibox.layout.align.horizontal }
  root[1], root[2], root[3] = side == "left" and cell or nil, inner, side == "right" and cell or nil
  return root
end

local function nahui_setup(s, opts, undo, fx, mx)
  local role = palette.role
  s.mywibar = awful.wibar{ position = "top", screen = s,
    height = palette.metrics.wibar_height, bg = role.wibar_bg, fg = role.wibar_fg }
  s.mywibar:connect_signal("mouse::enter", barfocus.queue) -- the pointer may have changed screens (#519)
  local o = { opts = opts, undo = undo, fx = fx, edge = {} }
  -- hint + title in the middle: align sizes the left group first, so on
  -- a narrow bar these give way rather than the clock
  local left, center, right = slots(s, o)
  nahui_edge(s, undo, fx, mx, o.edge)
  s.mywibar:setup(with_corner(s, undo, {
    { -- 1px wibar-border rule along the bottom, inside the bar height
      layout = wibox.layout.align.horizontal, left, center, right },
    bottom = palette.dpx(1), color = role.wibar_border, widget = wibox.container.margin,
  }))
  compat.ignore_wallpaper(s.mywibar)
  return s.mywibar
end

-- #519: the focused screen's bar has a 2px accent rule along its bottom (manga; no hue
-- fills at 3:1). `box` is a margin container: the rule is its bottom margin's colour.
-- #518: while a mode holds here (mx.style) it gives way to the mode's 3px rule,
-- painted in the bar's ground (under the cells, as the card's inset shadow is): a
-- margin would shrink the bar's content as each mode starts and ends.
local function manga_focus_rule(s, box, fx, mx)
  local function paint()
    local edge = not mx.style and fx.look and fx.look.edge
    -- a transparent margin colour trips Clay on somewm: the bar's own ground when no rule
    box.bottom, box.color = edge and palette.dpx(2) or 0, edge or palette.role.wibar_bg
  end
  local function mode()
    paint()
    local st, role, height = mx.style, palette.role, palette.metrics.wibar_height
    local stops = st and wibar_gradient.rule_stops(st.color, role.wibar_bg, palette.px(st.rule) / height)
    draw.bg(s.mywibar, stops and { type = "linear", from = { 0, 0 }, to = { 0, height }, stops = stops } or nil,
      role.wibar_bg)
  end
  fx.on(paint)
  mx.on(mode)
  paint()
end

function W.setup(s, opts)
  opts = opts or {}
  if shown_all == nil then
    shown_all = config.gutter == true
    awesome.connect_signal("vimado::gutter_shown", on_gutter_shown)
  end
  if s.vimado_gutter_shown == nil then
    if auto() then s.vimado_gutter_shown = require("vimado.autogutter").want(s)
    else s.vimado_gutter_shown = shown_all end
  end
  local undo = {}
  s:connect_signal("removed", function() for _, f in ipairs(undo) do f() end end)
  local fx = bar_focus(s, undo)
  local mx = bar_mode(s, undo)
  if palette.skin == "nahui" then return nahui_setup(s, opts, undo, fx, mx) end
  s.mywibar = awful.wibar{ position = "top", screen = s,
    height = palette.metrics.wibar_height, bg = palette.role.wibar_bg, fg = palette.role.wibar_fg }
  s.mywibar:connect_signal("mouse::enter", barfocus.queue) -- the pointer may have changed screens (#519)

  local left, center, right = slots(s, { opts = opts, undo = undo, fx = fx })
  s.mywibar:setup(with_corner(s, undo, {
    { layout = wibox.layout.align.horizontal, left, center, right },
    id = "focus_rule", bottom = 0, color = palette.role.wibar_bg, widget = wibox.container.margin,
  }))
  manga_focus_rule(s, s.mywibar:get_children_by_id("focus_rule")[1], fx, mx)
  compat.ignore_wallpaper(s.mywibar)
  return s.mywibar
end

return W
