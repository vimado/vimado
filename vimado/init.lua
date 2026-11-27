-- vimado/init.lua — the library entry point. A whole rc.lua can be:
--   require("vimado").setup{ terminal = "foot", theme = "night" }
-- opts override ~/.config/vimado/config.lua, which overrides vimado/defaults.lua.
local gears     = require("gears")
local awful     = require("awful")
require("awful.autofocus")
local beautiful = require("beautiful")
local naughty   = require("naughty")
require("awful.hotkeys_popup.keys")

local config    = require("vimado.config")
local settings  = require("vimado.settings")
local palette   = require("vimado.palette")
local density   = require("vimado.density")
local skin      = require("vimado.skin")

local M = {}
local done = false

-- wire the whole rice: tags, bars, keys, rules. Call once from rc.lua.
function M.setup(opts)
  if done then error("vimado.setup: already called", 2) end
  done = true

  -- vimado_restart's overlay (MCP dev tier): read only in a nested session, so
  -- a file left in $XDG_RUNTIME_DIR can't reshape the real one
  local overlay, overlay_err
  if os.getenv("VIMADO_NESTED") == "1" then
    local path = require("vimado.mcp.transport").overlay_path(os.getenv)
    if path then overlay, overlay_err = settings.load_overlay(path) end
  end
  local resolved, warning = settings.resolve(opts,
    { root = config.root, path = settings.user_path(os.getenv), overlay = overlay })
  if overlay_err then warning = (warning and warning .. "\n" or "") .. overlay_err end
  settings.replace(config, resolved)

  -- before any module reads colors: theme.lua, ink state, bars, wallpaper
  palette.apply(config.theme)
  -- density merges into palette.metrics in place, before theme.lua and the
  -- bars read it (restart to apply)
  -- the session DPI (Xft.dpi, else the root window's): the same value Pango
  -- sizes the pt fonts by, so px metrics grow with the type
  density.apply(palette.metrics, config.density, beautiful.xresources.get_dpi())
  skin.apply_metrics(palette.metrics, palette.skin)
  palette.scale_fonts(palette.metrics.font_scale)
  local ink       = require("vimado.ink")
  local aux       = require("vimado.aux")
  local glyphs    = require("vimado.glyphs")
  ink.set(config.global_ink)
  local layouts   = require("vimado.layouts")
  local wallpaper = require("vimado.wallpaper")
  local wibar     = require("vimado.wibar")
  local sidebar   = require("vimado.sidebar")
  local decor     = require("vimado.decor")
  local launcher  = require("vimado.launcher")
  local layoutswitcher = require("vimado.layoutswitcher")
  local deskmenu  = require("vimado.deskmenu")
  local cmdpalette = require("vimado.cmdpalette")
  local states    = require("vimado.states")
  local notifications = require("vimado.notifications")
  local titlebars = require("vimado.titlebars")
  local osd       = require("vimado.osd")
  local mpd       = require("vimado.widgets.mpd")

  -- ── error handling ───────────────────────────────────────────────────────
  -- MCP's vimado_log and notification rings, before anything can warn or notify
  if config.mcp then
    require("vimado.mcp.log").install()
    require("vimado.mcp.notifylog").install(config.mcp.allow)
  end
  if awesome.startup_errors then
    naughty.notify{ preset = naughty.config.presets.critical,
      title = "vimado · startup error", text = awesome.startup_errors }
  end
  do
    local in_error = false
    awesome.connect_signal("debug::error", function(err)
      if in_error then return end
      in_error = true
      naughty.notify{ preset = naughty.config.presets.critical,
        title = "vimado · runtime error", text = tostring(err) }
      in_error = false
    end)
  end

  -- ── theme + notifications ────────────────────────────────────────────────
  beautiful.init(config.root .. "theme.lua")
  notifications.setup()
  titlebars.setup()
  -- the low-battery toasts, whatever bars this screen size builds (#84)
  require("vimado.widgets.battery").start()

  if warning then
    naughty.notify{ preset = naughty.config.presets.critical,
      title = "vimado · config", text = warning }
  end

  if config.show_toast then
    naughty.notify{ title = "vimado", text = "ink loaded · mod+r to launch",
      timeout = 4 }
  end

  awful.layout.layouts = layouts.list

  local modkey = config.modkey
  local terminal = config.terminal

  -- ── ink data flow ────────────────────────────────────────────────────────

  -- primary, not s.selected_tag: viewing a lower tag alongside keeps the ink
  local function tag_ink(t)
    local name = config.tag_inks and (t and t.manga_ink) or config.global_ink
    return palette.ansi[name] and name or "red"
  end

  -- s's wallpaper in its own tag's ink; leaves the global ink alone
  local function paint_wall(s)
    local t = aux.primary_tag(s)
    local wall = settings.wallpaper(config, t and t.index, os.getenv("HOME"))
    wall.tag, wall.aux = t and t.index, not wibar.show_all
    wallpaper.set(s, { color = palette.ansi[tag_ink(t)] }, t and t.manga_sfx,
      glyphs.desk(t and t.index, t and t.name), wall)
  end

  local function apply_tag_ink(s)
    ink.set(tag_ink(aux.primary_tag(s)))
    paint_wall(s)
  end
  -- the image modes fit the desk beside the aux bar: refit when it toggles.
  -- Wallpaper only: re-inking every screen would leave the last one's ink.
  awesome.connect_signal("manga::aux_toggled", function()
    for s in screen do paint_wall(s) end
  end)
  -- an MCP agent applied live keys (vimado_config_apply, settings.LIVE): refresh
  -- what the tags copied at creation, repaint, re-ink from the focused screen
  awesome.connect_signal("vimado::config_changed", function()
    for s in screen do
      for i, t in ipairs(s.tags) do
        if config.tags[i] then t.manga_ink = config.tags[i].ink end
        t.manga_sfx = config.wallpaper_sfx
      end
      paint_wall(s)
    end
    ink.set(tag_ink(aux.primary_tag(awful.screen.focused())))
  end)

  -- ── kitty: vimado.conf follows the theme + ink ──────────────────────────────
  -- an include file + SIGUSR1 rather than `kitten @ set-colors`, which needs a
  -- remote-control socket any local process could type into (least privilege).
  -- One process-wide subscriber (the ink bus is global): nothing to undo per screen.
  local user = os.getenv("USER")
  if config.kitty and user and (terminal:match("^%S+") or ""):match("[^/]*$") == "kitty" then
    local kitty = require("vimado.kitty")
    local dir = (os.getenv("XDG_CONFIG_HOME") or (os.getenv("HOME") .. "/.config")) .. "/kitty"
    local written
    local function sync_kitty(state)
      if state.color == written then return end  -- ink.set fires on every tag view
      gears.filesystem.make_directories(dir)
      local ok, err = kitty.write_atomic(dir .. "/vimado.conf", kitty.conf(config.theme, { accent = state.color }))
      if not ok then return gears.debug.print_warning("vimado: kitty: " .. tostring(err)) end
      written = state.color
      awful.spawn({ "pkill", "-USR1", "-u", user, "-x", "kitty" }, false)
    end
    sync_kitty(ink.current())
    ink.subscribe(sync_kitty)
  end

  -- ── GTK 3/4: theme slots + xsettingsd follow the theme + ink (#41) ────────
  -- must run before the session block below: gtksync writes xsettingsd.conf
  -- synchronously, and vimado-xsettingsd.service has ConditionPathExists on it
  if config.gtk then require("vimado.gtksync").start(config.theme, ink) end

  -- ── Qt6: qt6ct scheme + config follow the theme + ink, opt-in (#137) ─────
  if config.qt then require("vimado.qtsync").start(config.theme, ink) end

  -- ── session daemons: systemd user units (systemd/user/, docs/ASSETS.md) ──
  -- start again on every mod+ctrl+r (idempotent, picks up a theme change);
  -- stop only on a real quit. The script no-ops without a user manager.
  -- idle lock (#85): the X screensaver timeout; per display, so idempotent on restart
  awful.spawn(require("vimado.lock").idle_argv(config.power.idle), false)
  -- screen blank (#141): DPMS, only where the server has it (xset exits 0 either way)
  awful.spawn.easy_async({ "xset", "q" }, function(out)
    local idle = require("vimado.idle")
    if idle.has_dpms(out) then
      awful.spawn(idle.dpms_argv(config.power.blank), false)
    else
      gears.debug.print_warning("vimado: no DPMS on this X server; power.blank not applied")
    end
  end)
  require("vimado.autosuspend").start()
  local session = config.root .. "bin/vimado-session.sh"
  awful.spawn({ session, "start", require("vimado.lock").color(config.theme) }, false)
  awesome.connect_signal("exit", function(restarting)
    if not restarting then awful.spawn({ session, "stop" }, false) end
  end)

  -- ── per-screen setup ─────────────────────────────────────────────────────
  awful.screen.connect_for_each_screen(function(s)
    -- build the 9 tags from config; orientation is read once, at creation
    local portrait = aux.mode(s.geometry.width, s.geometry.height).orient == "horizontal"
    for i, tdef in ipairs(config.tags) do
      local t = awful.tag.add(tdef.name, {
        screen = s, layout = layouts.resolve(settings.tag_layout(tdef, portrait)),
        selected = (i == math.min(2, #config.tags)), -- start on tag 2 (ml), like the mockup
      })
      t.manga_ink = tdef.ink
      t.manga_sfx = config.wallpaper_sfx
    end

    -- awesome already leaves `gap` at the edge; pad up to gap_outer
    s.padding = palette.metrics.gap_outer - palette.metrics.gap

    wibar.setup(s, { on_launcher = function() launcher.open() end })
    sidebar.setup(s)
    decor.setup(s)
    if config.keyhint then require("vimado.keyhint").setup(s) end

    s:connect_signal("tag::history::update", function() apply_tag_ink(s) end)
    -- the wallpaper surface is rendered at the screen size; repaint on resize
    s:connect_signal("property::geometry", function() apply_tag_ink(s) end)
    apply_tag_ink(s)
  end)

  -- ── keys ─────────────────────────────────────────────────────────────────
  -- Print keys (#140): save a PNG under the pictures dir, copy it, toast the path
  local function screenshot(variant)
    local shot = require("vimado.screenshot")
    local window
    if variant == "window" then
      window = client.focus and client.focus.window
      if not window then
        naughty.notify{ title = "screenshot", text = "no focused window" }
        return
      end
    end
    local home = os.getenv("HOME")
    local f = home and io.open(home .. "/.config/user-dirs.dirs", "r")
    local userdirs = f and f:read("*a")
    if f then f:close() end
    local ok, dir = pcall(shot.dir, os.getenv("XDG_PICTURES_DIR"), home, userdirs)
    if not ok then
      naughty.notify{ title = "screenshot failed", text = tostring(dir), preset = naughty.config.presets.critical }
      return
    end
    local path = shot.file(dir, os.date("%Y%m%d-%H%M%S"))
    awful.spawn.easy_async_with_shell(shot.command(variant, path, window), function(_, err, _, code)
      local t = shot.toast(code, err, path)
      if not t then return end
      naughty.notify{ title = t.title, text = t.text,
        preset = t.critical and naughty.config.presets.critical or nil }
    end)
  end

  local globalkeys = gears.table.join(
    awful.key({ modkey }, "r", function() launcher.open() end,
      { description = "launcher", group = "launcher" }),
    awful.key({ modkey }, "p", function() cmdpalette.open() end,
      { description = "command palette", group = "launcher" }),
    awful.key({ modkey }, "Return", function() awful.spawn(terminal) end,
      { description = "terminal", group = "launcher" }),
    awful.key({ modkey }, "space", function() layoutswitcher.cycle(1) end,
      { description = "next layout", group = "layout" }),
    awful.key({ modkey, "Shift" }, "space", function() layoutswitcher.cycle(-1) end,
      { description = "prev layout", group = "layout" }),
    awful.key({ modkey }, "j", function() awful.client.focus.byidx(1) end,
      { description = "focus next", group = "client" }),
    awful.key({ modkey }, "k", function() awful.client.focus.byidx(-1) end,
      { description = "focus prev", group = "client" }),
    awful.key({ modkey, "Shift" }, "j", function() awful.client.swap.byidx(1) end,
      { description = "swap next", group = "client" }),
    awful.key({ modkey, "Shift" }, "k", function() awful.client.swap.byidx(-1) end,
      { description = "swap prev", group = "client" }),
    awful.key({ modkey }, "l", function() awful.tag.incmwfact(0.05) end,
      { description = "grow master", group = "layout" }),
    awful.key({ modkey }, "h", function() awful.tag.incmwfact(-0.05) end,
      { description = "shrink master", group = "layout" }),
    awful.key({ modkey }, "Tab", function()
      awful.client.focus.history.previous()
      if client.focus then client.focus:raise() end
    end, { description = "focus previous client", group = "client" }),
    -- the only way back for a minimized client where there is no tasklist (nahui)
    awful.key({ modkey, "Control" }, "n", function()
      local c = awful.client.restore()
      if c then c:emit_signal("request::activate", "key.unminimize", { raise = true }) end
    end, { description = "restore minimized", group = "client" }),
    -- naughty's own sweep: every toast on every screen, suspended ones included
    awful.key({ modkey, "Shift" }, "n", function()
      naughty.destroy_all_notifications(nil, naughty.notificationClosedReason.dismissedByUser)
    end, { description = "dismiss all notifications", group = "notify" }),
    -- closures: the palette presses keys with client.focus, which these
    -- would take for a screen
    awful.key({ modkey }, "Left", function() awful.tag.viewprev() end,
      { description = "view previous tag", group = "tag" }),
    awful.key({ modkey }, "Right", function() awful.tag.viewnext() end,
      { description = "view next tag", group = "tag" }),
    awful.key({ modkey }, "Escape", function() awful.tag.history.restore() end,
      { description = "view last tag", group = "tag" }),
    awful.key({ modkey, "Control" }, "j", function() awful.screen.focus_relative(1) end,
      { description = "focus next screen", group = "screen" }),
    awful.key({ modkey, "Control" }, "k", function() awful.screen.focus_relative(-1) end,
      { description = "focus previous screen", group = "screen" }),
    awful.key({ modkey }, "u", function() awful.client.urgent.jumpto(false) end,
      { description = "jump to urgent client", group = "client" }),
    awful.key({ modkey, "Shift" }, "r", awesome.restart,
      { description = "restart awesome", group = "awesome" }),
    awful.key({ modkey, "Control" }, "q", awesome.quit,
      { description = "quit awesome", group = "awesome" }),
    awful.key({ modkey }, "b", function() wibar.toggle_aux() end,
      { description = "toggle aux side bar", group = "awesome" }),
    awful.key({ modkey }, "i", wibar.next_keyboard_layout,
      { description = "next keyboard layout", group = "awesome" }),
    awful.key({ modkey }, "s", require("awful.hotkeys_popup").show_help,
      { description = "show keybinds", group = "awesome" }),
    -- system keys, no modifier: outside the vimado keymap contract (#22, #80)
    awful.key({}, "XF86AudioRaiseVolume", function() osd.volume("up") end,
      { description = "volume up", group = "media" }),
    awful.key({}, "XF86AudioLowerVolume", function() osd.volume("down") end,
      { description = "volume down", group = "media" }),
    awful.key({}, "XF86AudioMute", function() osd.volume("mute") end,
      { description = "mute", group = "media" }),
    awful.key({}, "XF86AudioPlay", mpd.toggle,
      { description = "play / pause", group = "media" }),
    awful.key({}, "XF86AudioNext", mpd.next,
      { description = "next track", group = "media" }),
    awful.key({}, "XF86AudioPrev", mpd.prev,
      { description = "previous track", group = "media" }),
    awful.key({}, "XF86MonBrightnessUp", function() osd.brightness("up") end,
      { description = "brightness up", group = "media" }),
    awful.key({}, "XF86MonBrightnessDown", function() osd.brightness("down") end,
      { description = "brightness down", group = "media" }),
    awful.key({}, "Print", function()
      if config.screenshot_cmd then awful.spawn.with_shell(config.screenshot_cmd) else screenshot("region") end
    end, { description = "screenshot region", group = "media" }),
    awful.key({ "Shift" }, "Print", function() screenshot("window") end,
      { description = "screenshot window", group = "media" }),
    awful.key({ modkey }, "Print", function() screenshot("full") end,
      { description = "screenshot screen", group = "media" })
  )

  -- tag switching mod+1..9
  for i = 1, 9 do
    globalkeys = gears.table.join(globalkeys,
      awful.key({ modkey }, "#" .. i + 9, function()
        local s = awful.screen.focused()
        local t = s.tags[i]
        if t then t:view_only() end
      end, { description = "view tag " .. i, group = "tag" }),
      awful.key({ modkey, "Control" }, "#" .. i + 9, function()
        local t = awful.screen.focused().tags[i]
        if t then awful.tag.viewtoggle(t) end
      end, { description = "view tag " .. i .. " alongside", group = "tag" }),
      awful.key({ modkey, "Shift" }, "#" .. i + 9, function()
        if client.focus then
          local t = client.focus.screen.tags[i]
          if t then client.focus:move_to_tag(t) end
        end
      end, { description = "move to tag " .. i, group = "tag" }))
  end

  local clientkeys = gears.table.join(
    awful.key({ modkey }, "f", function(c)
      c.fullscreen = not c.fullscreen; c:raise()
    end, { description = "fullscreen", group = "client" }),
    awful.key({ modkey, "Shift" }, "c", function(c) require("vimado.freezer").close(c) end,
      { description = "close", group = "client" }),
    awful.key({ modkey, "Control" }, "space", awful.client.floating.toggle,
      { description = "toggle floating", group = "client" }),
    awful.key({ modkey }, "m", function(c) c.marked = not c.marked end,
      { description = "toggle mark", group = "client" }),
    awful.key({ modkey, "Control" }, "m", function(c)
      c.maximized = not c.maximized; c:raise()
    end, { description = "maximize", group = "client" }),
    awful.key({ modkey }, "n", function(c) c.minimized = true end,
      { description = "minimize", group = "client" }),
    -- the palette runs it with no client when nothing is focused (group isn't "client")
    awful.key({ modkey }, "o", function(c) if c then c:move_to_screen() end end,
      { description = "move to next screen", group = "screen" }),
    awful.key({ modkey }, "t", function(c) c.ontop = not c.ontop end,
      { description = "toggle keep on top", group = "client" }),
    -- SIGSTOP/SIGCONT the client's process (#169)
    awful.key({ modkey, "Shift" }, "z", function(c) require("vimado.freezer").toggle(c) end,
      { description = "freeze or thaw client", group = "client" })
  )

  local clientbuttons = gears.table.join(
    awful.button({}, 1, function(c)
      c:emit_signal("request::activate", "mouse_click", { raise = true })
    end),
    awful.button({ modkey }, 1, function(c)
      c:emit_signal("request::activate", "mouse_click", { raise = true })
      awful.mouse.client.move(c)
    end),
    awful.button({ modkey }, 3, function(c)
      c:emit_signal("request::activate", "mouse_click", { raise = true })
      awful.mouse.client.resize(c)
    end)
  )

  -- the modal layer (#154): off by default; the entry key skips a combo bound above
  if config.modal then
    local modes = require("vimado.modes")
    modes.setup()
    local shared = {}  -- normal mode's find / search / change, which visual mode reads too
    modes.register("normal", require("vimado.modes.normal").keytable(require("vimado.modes.cmd"), shared))
    -- visual mode (#160): v / V in normal mode; Escape returns to normal
    require("vimado.visualmode").register(modes, require("vimado.modes.cmd"), shared)
    -- media mode (#165): M in normal mode, or mod+shift+m directly; Escape returns to normal
    require("vimado.mediamode").register(modes)
    -- pointer mode (#166): ^W p in normal mode, or mod+shift+p directly; Escape returns to normal
    require("vimado.pointer").register(modes)
    -- client mode (#161): ^W m in normal mode; Escape returns to normal
    require("vimado.clientmode").register(modes, require("vimado.modes.cmd"))
    -- vimado AI binds its chat key at startup, after this: check it here too
    local taken = { globalkeys, clientkeys }
    if config.ai then taken[3] = { { modifiers = { config.ai.keybinding[1] }, key = config.ai.keybinding[2] } } end
    local enter = modes.entry_key(config.modal.key, "normal", taken)
    if enter then globalkeys = gears.table.join(globalkeys, enter) end
    local media_enter = modes.entry_key(config.modkey .. "+Shift+m", "media", taken)
    if media_enter then globalkeys = gears.table.join(globalkeys, media_enter) end
    local pointer_enter = modes.entry_key(config.modkey .. "+Shift+p", "pointer", taken)
    if pointer_enter then globalkeys = gears.table.join(globalkeys, pointer_enter) end
  end

  root.keys(globalkeys)

  -- required only when enabled: vimado AI pings Ollama at startup
  if config.ai then require("vimado.ai").setup(config.ai) end
  -- likewise MCP: no socket unless config.mcp is set
  if config.mcp then require("vimado.mcp").setup(config.mcp) end

  -- desktop (root window) clicks: right (re)opens the desk menu at the
  -- pointer, left dismisses it
  root.buttons(gears.table.join(
    awful.button({}, 3, function() deskmenu.show() end),
    awful.button({}, 1, function() deskmenu.hide(); cmdpalette.hide() end)
  ))

  -- ── rules ────────────────────────────────────────────────────────────────
  awful.rules.rules = {
    { rule = {}, properties = {
        border_width = beautiful.border_width,
        border_color = beautiful.border_normal,
        focus = awful.client.focus.filter,
        raise = true,
        keys = clientkeys,
        buttons = clientbuttons,
        screen = awful.screen.preferred,
        placement = awful.placement.no_overlap + awful.placement.no_offscreen,
        -- build titlebars for every client; visibility is toggled below by
        -- floating state + config.titlebars_on_tiled.
        titlebars_enabled = true,
    } },
    -- stock awesome's floating set: prompts and small tools that tile badly
    { rule_any = {
        type = { "dialog" },
        instance = { "pinentry", "copyq" },
        class = { "Pavucontrol", "Gpick", "Arandr", "Blueman-manager", "Nm-connection-editor",
          "Sxiv", "Nsxiv", "Wpa_gui", "Xmessage" },
        name = { "Event Tester" },  -- xev
        role = { "pop-up", "AlarmWindow", "ConfigManager" },
      }, properties = { floating = true } },
    -- prompts open where the eye is, not at the first free corner
    { rule_any = { type = { "dialog" }, instance = { "pinentry" } },
      properties = { placement = awful.placement.centered + awful.placement.no_offscreen } },
  }

  -- titlebars (+ the foot below): floating clients always show them; tiled
  -- honor titlebars_on_tiled. Clients that ask for no decorations (Motif
  -- hints, e.g. frameless Electron/CSD apps) draw their own and get neither.
  -- only the bars the skin builds: awful.titlebar.show on a missing one runs
  -- new(c, nil), which rebuilds "top" at the default, font-derived size
  local titlebar_positions = skin.traits[palette.skin].titlebar_foot
    and { "top", "bottom" } or { "top" }
  local function update_titlebar(c)
    local show = not c.requests_no_titlebar
      and (c.floating or config.titlebars_on_tiled)
    for _, pos in ipairs(titlebar_positions) do
      if show then awful.titlebar.show(c, pos) else awful.titlebar.hide(c, pos) end
    end
  end
  client.connect_signal("manage", update_titlebar)
  client.connect_signal("property::floating", update_titlebar)
  client.connect_signal("property::requests_no_titlebar", update_titlebar)
  awesome.connect_signal("vimado::config_changed", function()  -- titlebars_on_tiled
    for _, c in ipairs(client.get()) do update_titlebar(c) end
  end)

  -- app -> tag routing from config.app_tags (class capitalized by convention)
  for app, tagidx in pairs(config.app_tags) do
    local rule = {
      rule = { class = app:gsub("^%l", string.upper) },
      -- awful.rules ignores it: list_rules reads it, and delete_tag (MCP)
      -- renumbers it in place, so the callback reads it at call time
      vimado_app_tag = tagidx,
    }
    rule.callback = function(c)
      local t = rule.vimado_app_tag and awful.screen.focused().tags[rule.vimado_app_tag]
      if t then c:move_to_tag(t) end
    end
    table.insert(awful.rules.rules, rule)
  end

  -- while a modal mode holds, the focused one takes its colour (#159)
  local mode_color
  -- border by state: focus (ink, .mt-window.focus) > frozen > agent > urgent > marked > ink_4
  require("vimado.freezer").setup()
  local function paint_border(c)
    c.border_color = states.border(c, c == client.focus, beautiful, mode_color)
  end
  for _, sig in ipairs({ "focus", "unfocus", "property::urgent", "marked", "unmarked", "property::vimado_agent", "property::vimado_frozen" }) do
    client.connect_signal(sig, paint_border)
  end
  if config.modal then
    awesome.connect_signal("vimado::modal", function(event, info)
      local c = require("vimado.modechip").from_event(event, info)
      mode_color = c and require("vimado.modechip").color(c.mode, palette.role) or nil
      if client.focus then paint_border(client.focus) end
    end)
  end

  -- only floating clients get a titlebar by default
  client.connect_signal("manage", function(c)
    if awesome.startup and not c.size_hints.user_position
       and not c.size_hints.program_position then
      awful.placement.no_offscreen(c)
    end
  end)
end

return M
