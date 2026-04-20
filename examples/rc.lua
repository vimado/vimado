pcall(require, "luarocks.loader")
local gears = require("gears")
local awful = require("awful")
require("awful.autofocus")
local wibox = require("wibox")
local beautiful = require("beautiful")
local naughty = require("naughty")
local menubar = require("menubar")
local hotkeys_popup = require("awful.hotkeys_popup")
require("awful.hotkeys_popup.keys")
if awesome.startup_errors then
  naughty.notify({preset = naughty.config.presets.critical, title = "Oops, there were errors during startup!", text = awesome.startup_errors})
else
end
do
  local in_error = false
  local function _2_(err)
    if in_error then
      return
    else
    end
    in_error = true
    naughty.notify({preset = naughty.config.presets.critical, title = "Oops, an error happened!", text = tostring(err)})
    in_error = false
    return nil
  end
  awesome.connect_signal("debug::error", _2_)
end
local fllowm_theme = require("fllowm.theme")
beautiful.init(fllowm_theme.dark)
terminal = "xterm"
editor = (os.getenv("EDITOR") or "nano")
editor_cmd = (terminal .. " -e " .. editor)
modkey = "Mod4"
awful.layout.layouts = {awful.layout.suit.floating, awful.layout.suit.tile, awful.layout.suit.tile.left, awful.layout.suit.tile.bottom, awful.layout.suit.tile.top, awful.layout.suit.fair, awful.layout.suit.fair.horizontal, awful.layout.suit.spiral, awful.layout.suit.spiral.dwindle, awful.layout.suit.max, awful.layout.suit.max.fullscreen, awful.layout.suit.magnifier, awful.layout.suit.corner.nw}
local function _4_()
  return hotkeys_popup.show_help(nil, awful.screen.focused())
end
local function _5_()
  return awesome.quit()
end
myawesomemenu = {{"hotkeys", _4_}, {"manual", (terminal .. " -e man awesome")}, {"edit config", (editor_cmd .. " " .. awesome.conffile)}, {"restart", awesome.restart}, {"quit", _5_}}
mymainmenu = awful.menu({items = {{"awesome", myawesomemenu, beautiful.awesome_icon}, {"open terminal", terminal}}})
mylauncher = awful.widget.launcher({image = beautiful.awesome_icon, menu = mymainmenu})
menubar.utils.terminal = terminal
mykeyboardlayout = awful.widget.keyboardlayout()
local fllowm = require("fllowm")
local fl = fllowm.setup({keybinding = {"Mod4", "g"}, ollama = {host = (os.getenv("OLLAMA_HOST") or "127.0.0.1"), port = tonumber((os.getenv("OLLAMA_PORT") or "11434")), model = (os.getenv("OLLAMA_MODEL") or "qwen2.5:3b"), api = (os.getenv("LLM_API") or "ollama"), timeout = 30, history_limit = 20}, widget = {type = "simple"}, spec_path = nil})
mytextclock = wibox.widget.textclock()
local taglist_buttons
local function _6_(t)
  return t:view_only()
end
local function _7_(t)
  if client.focus then
    return client.focus:move_to_tag(t)
  else
    return nil
  end
end
local function _9_(t)
  if client.focus then
    return client.focus:toggle_tag(t)
  else
    return nil
  end
end
local function _11_(t)
  return awful.tag.viewnext(t.screen)
end
local function _12_(t)
  return awful.tag.viewprev(t.screen)
end
taglist_buttons = gears.table.join(awful.button({}, 1, _6_), awful.button({modkey}, 1, _7_), awful.button({}, 3, awful.tag.viewtoggle), awful.button({modkey}, 3, _9_), awful.button({}, 4, _11_), awful.button({}, 5, _12_))
local tasklist_buttons
local function _13_(c)
  if (c == client.focus) then
    c.minimized = true
    return nil
  else
    return c:emit_signal("request::activate", "tasklist", {raise = true})
  end
end
local function _15_()
  return awful.menu.client_list({theme = {width = 250}})
end
local function _16_()
  return awful.client.focus.byidx(1)
end
local function _17_()
  return awful.client.focus.byidx(-1)
end
tasklist_buttons = gears.table.join(awful.button({}, 1, _13_), awful.button({}, 3, _15_), awful.button({}, 4, _16_), awful.button({}, 5, _17_))
local function set_wallpaper(s)
  if beautiful.wallpaper then
    local wallpaper
    if (type(beautiful.wallpaper) == "function") then
      wallpaper = beautiful.wallpaper(s)
    else
      wallpaper = beautiful.wallpaper
    end
    return gears.wallpaper.maximized(wallpaper, s, true)
  else
    return nil
  end
end
screen.connect_signal("property::geometry", set_wallpaper)
local function _20_(s)
  set_wallpaper(s)
  awful.tag({"1", "2", "3", "4", "5", "6", "7", "8", "9"}, s, awful.layout.layouts[1])
  s.mypromptbox = awful.widget.prompt()
  s.mylayoutbox = awful.widget.layoutbox(s)
  local function _21_()
    return awful.layout.inc(1)
  end
  local function _22_()
    return awful.layout.inc(-1)
  end
  local function _23_()
    return awful.layout.inc(1)
  end
  local function _24_()
    return awful.layout.inc(-1)
  end
  s.mylayoutbox:buttons(gears.table.join(awful.button({}, 1, _21_), awful.button({}, 3, _22_), awful.button({}, 4, _23_), awful.button({}, 5, _24_)))
  s.mytaglist = awful.widget.taglist({screen = s, filter = awful.widget.taglist.filter.all, buttons = taglist_buttons})
  s.mytasklist = awful.widget.tasklist({screen = s, filter = awful.widget.tasklist.filter.currenttags, buttons = tasklist_buttons})
  s.mywibox = awful.wibar({position = "top", screen = s})
  return s.mywibox:setup({{mylauncher, s.mytaglist, s.mypromptbox, (fl and fl.textbox), layout = wibox.layout.fixed.horizontal}, s.mytasklist, {mykeyboardlayout, wibox.widget.systray(), mytextclock, s.mylayoutbox, layout = wibox.layout.fixed.horizontal}, layout = wibox.layout.align.horizontal})
end
awful.screen.connect_for_each_screen(_20_)
local function _25_()
  return mymainmenu:toggle()
end
root.buttons(gears.table.join(awful.button({}, 3, _25_), awful.button({}, 4, awful.tag.viewnext), awful.button({}, 5, awful.tag.viewprev)))
local function _26_()
  return awful.client.focus.byidx(1)
end
local function _27_()
  return awful.client.focus.byidx(-1)
end
local function _28_()
  return mymainmenu:show()
end
local function _29_()
  return awful.client.swap.byidx(1)
end
local function _30_()
  return awful.client.swap.byidx(-1)
end
local function _31_()
  return awful.screen.focus_relative(1)
end
local function _32_()
  return awful.screen.focus_relative(-1)
end
local function _33_()
  awful.client.focus.history.previous()
  if client.focus then
    return client.focus:raise()
  else
    return nil
  end
end
local function _35_()
  return awful.spawn(terminal)
end
local function _36_()
  return awful.tag.incmwfact(0.05)
end
local function _37_()
  return awful.tag.incmwfact(-0.05)
end
local function _38_()
  return awful.tag.incnmaster(1, nil, true)
end
local function _39_()
  return awful.tag.incnmaster(-1, nil, true)
end
local function _40_()
  return awful.tag.incncol(1, nil, true)
end
local function _41_()
  return awful.tag.incncol(-1, nil, true)
end
local function _42_()
  return awful.layout.inc(1)
end
local function _43_()
  return awful.layout.inc(-1)
end
local function _44_()
  local c = awful.client.restore()
  if c then
    return c:emit_signal("request::activate", "key.unminimize", {raise = true})
  else
    return nil
  end
end
local function _46_()
  return awful.screen.focused().mypromptbox:run()
end
local function _47_()
  return awful.prompt.run({prompt = "Run Lua code: ", textbox = awful.screen.focused().mypromptbox.widget, exe_callback = awful.util.eval, history_path = (awful.util.get_cache_dir() .. "/history_eval")})
end
local function _48_()
  return menubar.show()
end
globalkeys = gears.table.join(awful.key({modkey}, "s", hotkeys_popup.show_help, {description = "show help", group = "awesome"}), awful.key({modkey}, "Left", awful.tag.viewprev, {description = "view previous", group = "tag"}), awful.key({modkey}, "Right", awful.tag.viewnext, {description = "view next", group = "tag"}), awful.key({modkey}, "Escape", awful.tag.history.restore, {description = "go back", group = "tag"}), awful.key({modkey}, "j", _26_, {description = "focus next by index", group = "client"}), awful.key({modkey}, "k", _27_, {description = "focus previous by index", group = "client"}), awful.key({modkey}, "w", _28_, {description = "show main menu", group = "awesome"}), awful.key({modkey, "Shift"}, "j", _29_, {description = "swap with next client by index", group = "client"}), awful.key({modkey, "Shift"}, "k", _30_, {description = "swap with previous client by index", group = "client"}), awful.key({modkey, "Control"}, "j", _31_, {description = "focus the next screen", group = "screen"}), awful.key({modkey, "Control"}, "k", _32_, {description = "focus the previous screen", group = "screen"}), awful.key({modkey}, "u", awful.client.urgent.jumpto, {description = "jump to urgent client", group = "client"}), awful.key({modkey}, "Tab", _33_, {description = "go back", group = "client"}), awful.key({modkey}, "Return", _35_, {description = "open a terminal", group = "launcher"}), awful.key({modkey, "Control"}, "r", awesome.restart, {description = "reload awesome", group = "awesome"}), awful.key({modkey, "Shift"}, "q", awesome.quit, {description = "quit awesome", group = "awesome"}), awful.key({modkey}, "l", _36_, {description = "increase master width factor", group = "layout"}), awful.key({modkey}, "h", _37_, {description = "decrease master width factor", group = "layout"}), awful.key({modkey, "Shift"}, "h", _38_, {description = "increase the number of master clients", group = "layout"}), awful.key({modkey, "Shift"}, "l", _39_, {description = "decrease the number of master clients", group = "layout"}), awful.key({modkey, "Control"}, "h", _40_, {description = "increase the number of columns", group = "layout"}), awful.key({modkey, "Control"}, "l", _41_, {description = "decrease the number of columns", group = "layout"}), awful.key({modkey}, "space", _42_, {description = "select next", group = "layout"}), awful.key({modkey, "Shift"}, "space", _43_, {description = "select previous", group = "layout"}), awful.key({modkey, "Control"}, "n", _44_, {description = "restore minimized", group = "client"}), awful.key({modkey}, "r", _46_, {description = "run prompt", group = "launcher"}), awful.key({modkey}, "x", _47_, {description = "lua execute prompt", group = "awesome"}), awful.key({modkey}, "p", _48_, {description = "show the menubar", group = "launcher"}))
local function _49_(c)
  c.fullscreen = not c.fullscreen
  return c:raise()
end
local function _50_(c)
  return c:kill()
end
local function _51_(c)
  return c:swap(awful.client.getmaster())
end
local function _52_(c)
  return c:move_to_screen()
end
local function _53_(c)
  c.ontop = not c.ontop
  return nil
end
local function _54_(c)
  c.minimized = true
  return nil
end
local function _55_(c)
  c.maximized = not c.maximized
  return c:raise()
end
local function _56_(c)
  c.maximized_vertical = not c.maximized_vertical
  return c:raise()
end
local function _57_(c)
  c.maximized_horizontal = not c.maximized_horizontal
  return c:raise()
end
clientkeys = gears.table.join(awful.key({modkey}, "f", _49_, {description = "toggle fullscreen", group = "client"}), awful.key({modkey, "Shift"}, "c", _50_, {description = "close", group = "client"}), awful.key({modkey, "Control"}, "space", awful.client.floating.toggle, {description = "toggle floating", group = "client"}), awful.key({modkey, "Control"}, "Return", _51_, {description = "move to master", group = "client"}), awful.key({modkey}, "o", _52_, {description = "move to screen", group = "client"}), awful.key({modkey}, "t", _53_, {description = "toggle keep on top", group = "client"}), awful.key({modkey}, "n", _54_, {description = "minimize", group = "client"}), awful.key({modkey}, "m", _55_, {description = "(un)maximize", group = "client"}), awful.key({modkey, "Control"}, "m", _56_, {description = "(un)maximize vertically", group = "client"}), awful.key({modkey, "Shift"}, "m", _57_, {description = "(un)maximize horizontally", group = "client"}))
for i = 1, 9 do
  local function _58_()
    local screen = awful.screen.focused()
    local tag = screen.tags[i]
    if tag then
      return tag:view_only()
    else
      return nil
    end
  end
  local function _60_()
    local screen = awful.screen.focused()
    local tag = screen.tags[i]
    if tag then
      return awful.tag.viewtoggle(tag)
    else
      return nil
    end
  end
  local function _62_()
    if client.focus then
      local tag = client.focus.screen.tags[i]
      if tag then
        return client.focus:move_to_tag(tag)
      else
        return nil
      end
    else
      return nil
    end
  end
  local function _65_()
    if client.focus then
      local tag = client.focus.screen.tags[i]
      if tag then
        return client.focus:toggle_tag(tag)
      else
        return nil
      end
    else
      return nil
    end
  end
  globalkeys = gears.table.join(globalkeys, awful.key({modkey}, ("#" .. (i + 9)), _58_, {description = ("view tag #" .. i), group = "tag"}), awful.key({modkey, "Control"}, ("#" .. (i + 9)), _60_, {description = ("toggle tag #" .. i), group = "tag"}), awful.key({modkey, "Shift"}, ("#" .. (i + 9)), _62_, {description = ("move focused client to tag #" .. i), group = "tag"}), awful.key({modkey, "Control", "Shift"}, ("#" .. (i + 9)), _65_, {description = ("toggle focused client on tag #" .. i), group = "tag"}))
end
local function _68_(c)
  return c:emit_signal("request::activate", "mouse_click", {raise = true})
end
local function _69_(c)
  c:emit_signal("request::activate", "mouse_click", {raise = true})
  return awful.mouse.client.move(c)
end
local function _70_(c)
  c:emit_signal("request::activate", "mouse_click", {raise = true})
  return awful.mouse.client.resize(c)
end
clientbuttons = gears.table.join(awful.button({}, 1, _68_), awful.button({modkey}, 1, _69_), awful.button({modkey}, 3, _70_))
root.keys(globalkeys)
awful.rules.rules = {{rule = {}, properties = {border_width = beautiful.border_width, border_color = beautiful.border_normal, focus = awful.client.focus.filter, raise = true, keys = clientkeys, buttons = clientbuttons, screen = awful.screen.preferred, placement = (awful.placement.no_overlap + awful.placement.no_offscreen)}}, {rule_any = {instance = {"DTA", "copyq", "pinentry"}, class = {"Arandr", "Blueman-manager", "Gpick", "Kruler", "MessageWin", "Sxiv", "Tor Browser", "Wpa_gui", "veromix", "xtightvncviewer"}, name = {"Event Tester"}, role = {"AlarmWindow", "ConfigManager", "pop-up"}}, properties = {floating = true}}, {rule_any = {type = {"normal", "dialog"}}, properties = {titlebars_enabled = true}}}
local function _71_(c)
  if (awesome.startup and not c.size_hints.user_position and not c.size_hints.program_position) then
    return awful.placement.no_offscreen(c)
  else
    return nil
  end
end
client.connect_signal("manage", _71_)
local function _73_(c)
  local buttons
  local function _74_()
    c:emit_signal("request::activate", "titlebar", {raise = true})
    return awful.mouse.client.move(c)
  end
  local function _75_()
    c:emit_signal("request::activate", "titlebar", {raise = true})
    return awful.mouse.client.resize(c)
  end
  buttons = gears.table.join(awful.button({}, 1, _74_), awful.button({}, 3, _75_))
  return awful.titlebar(c):setup({{awful.titlebar.widget.iconwidget(c), layout = wibox.layout.fixed.horizontal, buttons = buttons}, {{align = "center", widget = awful.titlebar.widget.titlewidget(c)}, layout = wibox.layout.flex.horizontal, buttons = buttons}, {awful.titlebar.widget.floatingbutton(c), awful.titlebar.widget.maximizedbutton(c), awful.titlebar.widget.stickybutton(c), awful.titlebar.widget.ontopbutton(c), awful.titlebar.widget.closebutton(c), layout = wibox.layout.fixed.horizontal()}, layout = wibox.layout.align.horizontal})
end
client.connect_signal("request::titlebars", _73_)
local function _76_(c)
  return c:emit_signal("request::activate", "mouse_enter", {raise = false})
end
client.connect_signal("mouse::enter", _76_)
local function _77_(c)
  c.border_color = beautiful.border_focus
  return nil
end
client.connect_signal("focus", _77_)
local function _78_(c)
  c.border_color = beautiful.border_normal
  return nil
end
return client.connect_signal("unfocus", _78_)
