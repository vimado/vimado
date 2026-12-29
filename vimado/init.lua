-- vimado/init.lua — the library entry point. A whole rc.lua can be:
--   require("vimado").setup{ terminal = "foot", theme = "night" }
-- opts override ~/.config/vimado/config.lua, which overrides vimado/defaults.lua.
local luacompat = require("vimado.luacompat")
local T = require("vimado.skin").t
local gears     = require("gears")
local awful     = require("awful")
local beautiful = require("beautiful")
local naughty   = require("naughty")
local compat    = require("vimado.compat")
compat.autofocus()
require("awful.hotkeys_popup.keys")

local config    = require("vimado.config")
local settings  = require("vimado.settings")
local bindings  = require("vimado.bindings")
local modal     = require("vimado.modal")
local palette   = require("vimado.palette")
local density   = require("vimado.density")
local skin      = require("vimado.skin")

local M = {}
local done = false

-- wire the whole rice: tags, bars, keys, rules. Call once from rc.lua.
function M.setup(opts)
  if done then error("vimado.setup: already called", 2) end
  done = true
  compat.unix_streams()
  compat.weak_signals()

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
  if os.getenv("VIMADO_NESTED") == "1" then
    resolved.terminal = settings.trial_terminal(resolved.terminal,
      function(p) return require("lgi").GLib.find_program_in_path(p) ~= nil end)
  end
  settings.replace(config, resolved)
  -- a day/night pair (#286): config.theme becomes the id in effect now
  require("vimado.daynightsync").resolve(config)

  -- before any module reads colors: theme.lua, ink state, bars, wallpaper
  palette.apply(config.theme)
  -- density merges into palette.metrics in place, before theme.lua and the
  -- bars read it (restart to apply)
  -- the session DPI (Xft.dpi, else the root window's): the same value Pango
  -- sizes the pt fonts by, so px metrics grow with the type
  density.apply(palette.metrics, config.density, beautiful.xresources.get_dpi())
  skin.apply_metrics(palette.metrics, palette.skin)
  -- without a single font (a bare X install, install.sh --no-fonts) awesome's
  -- beautiful.load_font fails on any size that isn't a whole number: its own
  -- "missing font" warning formats the size with %d
  if compat.no_fonts() then
    density.whole_points = true
    gears.debug.print_warning("vimado: no font found, so no text shows: run ./install.sh (vimado's fonts) or install one")
  end
  palette.scale_fonts(palette.metrics.font_scale)
  local ink       = require("vimado.ink")
  local aux       = require("vimado.aux")
  local glyphs    = require("vimado.glyphs")
  ink.set(config.global_ink)
  local layouts   = require("vimado.layouts")
  local wallpaper = require("vimado.wallpaper")
  local wallcycle = require("vimado.wallcycle")
  local wibar     = require("vimado.wibar")
  local sidebar   = require("vimado.sidebar")
  local autogutter = require("vimado.autogutter")
  local decor     = require("vimado.decor")
  local launcher  = require("vimado.launcher")
  local deskmenu  = require("vimado.deskmenu")
  local cmdpalette = require("vimado.cmdpalette")
  local states    = require("vimado.states")
  local notifications = require("vimado.notifications")
  local titlebars = require("vimado.titlebars")
  local zen       = require("vimado.zen")

  -- ── error handling ───────────────────────────────────────────────────────
  -- MCP's vimado_log and notification rings, before anything can warn or notify
  if config.mcp then
    require("vimado.mcp.log").install()
    require("vimado.mcp.notifylog").install(config.mcp.allow)
  end
  if awesome.startup_errors then
    compat.notify{ preset = naughty.config.presets.critical,
      title = T("t_startup_error"), text = awesome.startup_errors }
  end
  do
    local in_error = false
    awesome.connect_signal("debug::error", function(err)
      if in_error then return end
      in_error = true
      compat.notify{ preset = naughty.config.presets.critical,
        title = T("t_runtime_error"), text = tostring(err) }
      in_error = false
    end)
  end

  -- ── theme + notifications ────────────────────────────────────────────────
  beautiful.init(config.root .. "theme.lua")
  notifications.setup()
  require("vimado.tagfocus").setup()  -- before the bars: its focus must come first
  titlebars.setup()
  -- the low-battery toasts, whatever bars this screen size builds (#84)
  require("vimado.widgets.battery").start()
  -- the widgets' fold flag, kept across a restart, before the bars read it (#326)
  require("vimado.folder").setup()

  if warning then
    compat.notify{ preset = naughty.config.presets.critical,
      title = T("t_config"), text = warning }
  end

  if config.show_toast then
    compat.notify{ title = "vimado", text = T("toast_ready"),
      timeout = 4 }
  end

  compat.layouts(layouts.list)
  require("vimado.layouts.bsp").setup()
  require("vimado.layouts.scroll").setup()
  require("vimado.edgetabs").setup()

  local modkey = config.modkey
  local terminal = config.terminal

  -- ── ink data flow ────────────────────────────────────────────────────────

  -- a line's paragraph ink (#229, ADR 0020): its own, else global_ink
  local function tag_ink(t)
    local name = require("vimado.liner").ink(t)
    if palette.ansi[name] then return name end
    return palette.ansi[config.global_ink] and config.global_ink or "red"
  end

  -- s's wallpaper in its own tag's ink; leaves the global ink alone
  local function paint_wall(s)
    local t = aux.primary_tag(s)
    local wall = settings.wallpaper(config, os.getenv("HOME"))
    -- zen (#331): no gutter beside the desk, no corner stamp
    local zen = require("vimado.zenmode").on(s)
    wall.tag, wall.aux, wall.zen = t and t.index, sidebar.shown(s) and not zen, zen
    wallcycle.apply(s, wall, paint_wall)
    wallpaper.set(s, { color = palette.ansi[tag_ink(t)] }, t and t.manga_sfx,
      not zen and glyphs.desk(t and t.index, t and t.name), wall)
  end

  -- the gutter's width changed (#721): the desk's inset and the stamp follow
  awesome.connect_signal("vimado::gutter_width", function(s)
    if s.valid then paint_wall(s) end
  end)

  local function apply_tag_ink(s)
    ink.set(tag_ink(aux.primary_tag(s)))
    paint_wall(s)
  end
  -- t p / t a recoloured a paragraph: the viewed line may have a new ink
  awesome.connect_signal("vimado::paragraphs", function(s)
    if s.valid and s == awful.screen.focused() then apply_tag_ink(s) end
  end)
  -- the image modes fit the desk beside the gutter: refit when it toggles.
  -- Wallpaper only: re-inking every screen would leave the last one's ink.
  -- Per screen since #765.
  awesome.connect_signal("manga::aux_toggled", function(s)
    if s and s.valid then paint_wall(s) end
  end)
  awesome.connect_signal("vimado::zen", function(s) paint_wall(s) end)
  -- an MCP agent applied live keys (vimado_config_apply, settings.LIVE): refresh
  -- what the lines copied at creation, repaint, re-ink
  awesome.connect_signal("vimado::config_changed", function()
    for s in screen do
      for _, t in ipairs(s.tags) do t.manga_sfx = config.wallpaper_sfx end
      paint_wall(s)
    end
    ink.set(tag_ink(aux.primary_tag(awful.screen.focused())))
  end)

  -- ── kitty: vimado.conf follows the theme + ink ──────────────────────────────
  -- an include file + SIGUSR1 rather than `kitten @ set-colors`, which needs a
  -- remote-control socket any local process could type into (least privilege).
  -- One process-wide subscriber (the ink bus is global): nothing to undo per screen.
  local user = os.getenv("USER")
  local kitty = require("vimado.kitty")
  if config.kitty and user and (terminal:match("^%S+") or ""):match("[^/]*$") == "kitty"
    and kitty.enabled(os.getenv) then
    local dir = (os.getenv("XDG_CONFIG_HOME") or (os.getenv("HOME") .. "/.config")) .. "/kitty"
    local written
    local function sync_kitty(state)
      if state.color == written then return end  -- the startup call above already wrote it
      gears.filesystem.make_directories(dir)
      local ok, err = kitty.write_atomic(dir .. "/vimado.conf", kitty.conf(config.theme, { accent = state.color }))
      if not ok then return gears.debug.print_warning("vimado: kitty: " .. tostring(err)) end
      written = state.color
      if require("vimado.idle").may_act(os.getenv) then
        awful.spawn({ "pkill", "-USR1", "-u", user, "-x", "kitty" }, false)
      else  -- nested: this session's own windows, never the user's other kittys
        for _, c in ipairs(client.get()) do
          if c.class == "kitty" and c.pid then awesome.kill(c.pid, compat.unix_signal("SIGUSR1")) end
        end
      end
    end
    sync_kitty(ink.current())
    -- debounced like GTK / Qt (#787): every kitty re-reads its config and
    -- repaints on the signal, so a burst of line switches (j j j) writes and
    -- signals once, and none of it runs in the switch's own pass
    local pending
    local settle = gears.timer({
      timeout = 0.15, single_shot = true,  -- gtksync.DEBOUNCE, qtsync.DEBOUNCE
      callback = function() sync_kitty(pending) end,
    })
    ink.subscribe(function(state)
      pending = state
      settle:again()
    end)
  end

  -- ── GTK 3/4: theme slots + xsettingsd follow the theme + ink (#41) ────────
  -- must run before the session block below: gtksync writes xsettingsd.conf
  -- synchronously, and vimado-xsettingsd.service has ConditionPathExists on it
  if config.gtk then require("vimado.gtksync").start(config.theme, ink) end

  -- ── Qt6: qt6ct scheme + config follow the theme + ink, opt-in (#137) ─────
  if config.qt then require("vimado.qtsync").start(config.theme, ink) end
  require("vimado.daynightsync").start(config)

  -- ── external on-screen keyboard: osk = { cmd } (#466): theme only; toggled by #464's keys
  if config.osk.cmd then require("vimado.oskext").start(config.theme) end

  -- ── session daemons: systemd user units (systemd/user/, docs/ASSETS.md) ──
  -- start again on every mod+ctrl+r (idempotent, picks up a theme change);
  -- stop only on a real quit. The script no-ops without a user manager.
  -- idle lock (#85) and screen blank (#141): the X screensaver and DPMS
  -- timeouts, per display (idempotent on restart), paused while an app holds
  -- an org.freedesktop.ScreenSaver inhibit (#146)
  require("vimado.screensaver").start()
  require("vimado.autosuspend").start()
  require("vimado.reloader").start()
  require("vimado.scratchpad").init()
  require("vimado.docker").init()
  require("vimado.oskbar").init()
  -- the installed apps for the palette: async (Gio), so the first open has them
  require("vimado.appscan").refresh()
  local session = config.root .. "bin/vimado-session.sh"
  -- the user's apps, XDG autostart entries and the `autostart` commands: on
  -- the session's first start only (#458), and never in a nested session
  local first = os.getenv("VIMADO_SESSION") ~= "0" and require("vimado.spawn").first_start()
  awful.spawn({ session, "start", require("vimado.lock").color(config.theme), first and "autostart" or nil }, false)
  if first then require("vimado.spawn").autostart(config.autostart) end
  awesome.connect_signal("exit", function(restarting)
    if not restarting then awful.spawn({ session, "stop" }, false) end
  end)

  -- ── per-screen setup ─────────────────────────────────────────────────────
  local liner = require("vimado.liner")
  liner.wire()
  awful.screen.connect_for_each_screen(function(s)
    -- a document starts with one line (ADR 0015); vimado/liner grows it.
    -- Orientation is read per new line, for its default layout
    liner.setup(s)

    -- awesome already leaves `gap` at the edge; pad up to gap_outer
    s.padding = palette.metrics.gap_outer - palette.metrics.gap

    wallpaper.setup(s)  -- before the bars, which stack over its stamp
    wibar.setup(s, { on_launcher = function() launcher.open() end })
    sidebar.setup(s)
    autogutter.setup() -- gutter = "auto" (#765): once, after the first bars
    decor.setup(s)
    if config.keyhint then require("vimado.keyhint").setup(s) end

    s:connect_signal("tag::history::update", function() apply_tag_ink(s) end)
    -- the wallpaper surface is rendered at the screen size; repaint on resize
    s:connect_signal("property::geometry", function() apply_tag_ink(s) end)
    apply_tag_ink(s)
  end)
  -- zen (#331): the flag a restart kept, then the bars' reveal rules (#328):
  -- over a fullscreen client while a mode holds, hidden in zen
  require("vimado.zenmode").setup(liner.restored_zen())
  require("vimado.revealer").setup()

  -- ── keys: derived from the mode keytables (vimado/bindings.lua, ADR 0014, 0016) ──
  -- mod+<key> is <key> in normal mode, fed by vimado/modes.lua run_once; with
  -- modal off the modes aren't registered and only the globals that complete
  -- an action are bound (bindings.direct). Media mode's system keys (XF86,
  -- Print) run as themselves.
  local cmd = require("vimado.modes.cmd")
  require("vimado.markbubble").list_setup(cmd.mark_rows)
  local shared = {}  -- normal mode's find / search / change, which visual mode reads too
  local normal = require("vimado.modes.normal")
  local normal_kt = normal.keytable(cmd, shared)
  require("vimado.launchapps").bind(shared.launch)
  local mediamode = require("vimado.mediamode")
  local media_kt = mediamode.keytable(mediamode.effects(cmd))
  -- `keys` maps ids to combos, and combos to key paths (a global of its own);
  -- a path follows into client and media mode (z y: fullscreen, #269)
  local clientmode = require("vimado.clientmode")
  local follow = { client = clientmode.keytable(clientmode.effects(cmd)), media = media_kt }
  -- user actions (#288): mode_keys merge strictly into each keytable (normal's
  -- before the derive, so a new root key gets its mod+<key>); a clash skips
  -- the key, and every skip lands in one startup toast (userkeys.report)
  local userkeys = require("vimado.userkeys")
  local user_msgs, user_seen, user_merged = {}, {}, setmetatable({}, { __mode = "k" })
  local hint_key = type(config.keyhint) == "table" and config.keyhint.show == "key" and config.keyhint.key
  local kept = { Escape = true, ["?"] = true, question = true }  -- every mode's (vimado/modes.lua reserve)
  if hint_key then kept[hint_key] = true end
  local function user_note(m)
    if not user_seen[m] then user_seen[m] = true; user_msgs[#user_msgs + 1] = m end
  end
  local function user_keys(mode, kt)
    local frag = (config.mode_keys or {})[mode]
    if not frag or user_merged[kt] then return end
    user_merged[kt] = true
    for _, m in ipairs(bindings.user_merge(kt, frag, mode, userkeys.run, kept)) do
      if not user_seen[m] then gears.debug.print_warning("vimado: " .. m) end
      user_note(m)
    end
  end
  user_keys("normal", normal_kt)
  user_keys("media", media_kt)
  user_keys("client", follow.client)
  -- whole user modes (#656): their key-path entries merge into normal's keytable
  -- here (before the derive); their combos bind below, after the modal key
  local usermodes = require("vimado.usermodes")
  local uplans = {}
  if config.modes and config.modal then
    local msgs
    uplans, msgs = usermodes.plan(config.modes, userkeys.run,
      function(name) require("vimado.modes").enter(name) end, kept)
    for _, m in ipairs(msgs) do gears.debug.print_warning("vimado: " .. m); user_note(m) end
    for _, p in ipairs(uplans) do
      if p.path_frag then
        for _, m in ipairs(bindings.user_merge(normal_kt, p.path_frag, "normal", userkeys.run, kept,
            usermodes.path_prefix(p.name))) do
          gears.debug.print_warning("vimado: " .. m); user_note(m)
        end
      end
    end
  elseif config.modes then
    local m = "modes: the modal layer is off (modal = false); user modes not bound"
    gears.debug.print_warning("vimado: " .. m)
    user_note(m)
  end
  local user_paths, id_keys, path_warnings = bindings.user_paths(normal_kt, config.keys, follow)
  local paths = normal.globals()
  for _, p in ipairs(user_paths) do paths[#paths + 1] = p end
  for _, p in ipairs(bindings.user_actions(config.keys, userkeys.run)) do paths[#paths + 1] = p end
  local entries = bindings.entries(normal_kt, paths, { { media_kt, "media" } })
  local bound, key_warnings, user_warnings = bindings.derive(entries, {
    modkey = modkey, keys = id_keys, modal = config.modal and true or false,
    ignore = awful.key.ignore_modifiers })
  for _, w in ipairs(path_warnings) do gears.debug.print_warning("vimado: " .. w) end
  for _, w in ipairs(key_warnings) do gears.debug.print_warning("vimado: " .. w) end
  for _, w in ipairs(user_warnings) do user_note(w) end
  bindings.installed = bound
  require("vimado.menus").shifted = require("vimado.digitrow").shifted
  local gkeys, ckeys = {}, {}
  local direct_undo  -- modal = false: mod+u's stack across presses
  -- a normal-mode key path, as a global runs it: through the modes, or
  -- directly with modal off (globals, desktop scroll)
  local function run_path(keys, c)
    if config.modal then return require("vimado.modes").run_once(keys, { client = c }) end
    local _
    _, direct_undo = bindings.direct(normal_kt, keys,
      { client = c, keys = keys, captures = {}, global = true }, direct_undo)
  end
  for _, b in ipairs(bound) do
    -- awful hands a client binding its client; the palette passes client.focus
    local k = awful.key(b.mods, b.key, function(c)
      if b.mode ~= "normal" then return b.fn({ client = c, keys = b.keys, captures = {}, global = true }) end
      run_path(b.keys, c)
    end, { description = b.description, group = b.group, vimado_global = not b.client })
    table.insert(b.client and ckeys or gkeys, k)
  end
  local globalkeys = gears.table.join(luacompat.unpack(gkeys))
  local clientkeys = gears.table.join(luacompat.unpack(ckeys))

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

  -- the modal layer (#154, ADR 0014); the entry key skips a combo bound above
  if config.modal then
    local modes = require("vimado.modes")
    modes.setup()
    modes.set_user_keys(user_keys)
    modes.register("normal", normal_kt)
    -- the globals keep working while a mode holds the keyboard
    modes.set_globals(bindings.index(bound))
    -- visual mode (#160): v / V in normal mode; Escape returns to normal
    require("vimado.visualmode").register(modes, cmd, shared)
    -- media mode (#165): M in normal mode, or mod+shift+m (its global); Escape returns to normal
    mediamode.register(modes, media_kt)
    -- pointer mode (#166): ^W p in normal mode, or mod+w p; Escape returns to normal
    require("vimado.pointer").register(modes)
    -- client mode (#161): z in normal mode, or mod+z (ADR 0016); Escape returns to normal
    require("vimado.clientmode").register(modes, cmd)
    -- kept by every mode, as Escape is (ADR 0016): ? opens the palette on the
    -- mode's own keys; the keyhint knob's key toggles its panel (#220)
    -- user modes (#656): a clash is skipped and toasted like mode_keys'
    for _, p in ipairs(uplans) do
      modes.register(p.name, p.keytable, { parent = "normal" })
    end
    modes.reserve("?", function(info) require("vimado.cmdpalette").open({ mode = info }) end)
    for _, m in ipairs(hint_key and modes.modes() or {}) do
      if hint_key and modal.uses(m.keytable, hint_key) then
        gears.debug.print_warning(("vimado: keyhint.key %s is a key of %s mode; the panel has no key"):format(
          hint_key, m.name))
        hint_key = nil
      end
    end
    if hint_key then
      -- the panel toggled on holds the mode's timeout until it goes: the key
      -- again, or the mode entered or left (the panel hides then)
      local panel = false
      modes.reserve(config.keyhint.key, function()
        panel = not panel
        if panel then modes.hold("panel") else modes.unhold("panel") end
        awesome.emit_signal("vimado::keyhint", "key")
      end)
      awesome.connect_signal("vimado::modal", function(ev)
        if ev ~= "state" and panel then panel = false; modes.unhold("panel") end
      end)
    end
    require("vimado.hintpalette").setup()
    local taken = { globalkeys, clientkeys }
    local enter = modes.entry_key(config.modal.key, "normal", taken)
    if enter then globalkeys = gears.table.join(globalkeys, enter) end
    modes.follow_layout(enter, config.modal.key, "normal", taken)
    for _, p in ipairs(uplans) do
      if p.combo then
        -- a snapshot: each entry is checked against the keys bound before it
        local seen = { globalkeys, clientkeys }
        -- entry_key reads a combo without `mod`: spell it with modkey first
        local mods, k = settings.key_combo(p.combo, modkey)
        local combo = table.concat(mods, "+") .. "+" .. k
        local key = modes.entry_key(combo, p.name, seen)
        if key then
          globalkeys = gears.table.join(globalkeys, key)
          modes.follow_layout(key, combo, p.name, seen)
        else
          user_note(("modes.%s.enter: %s is bound already; not bound"):format(p.name, p.combo))
        end
      end
    end
  end

  if not config.modal then
    for _, mode in ipairs({ "visual", "pointer" }) do
      if (config.mode_keys or {})[mode] then
        local m = ("mode_keys.%s: the modal layer is off (modal = false); not bound"):format(mode)
        gears.debug.print_warning("vimado: " .. m)
        user_note(m)
      end
    end
  end
  userkeys.report(user_msgs)
  root.keys(globalkeys)

  -- required only when enabled: vimado AI pings Ollama at startup
  if config.ai then require("vimado.ai").setup(config.ai) end
  -- likewise MCP: no socket unless config.mcp is set
  if config.mcp then require("vimado.mcp").setup(config.mcp) end
  -- likewise vimado tutor (#271): only in the nested vimado bin/vimado-tutor starts
  if os.getenv("VIMADO_TUTOR") then require("vimado.tutorrun").start(os.getenv("VIMADO_TUTOR")) end
  -- bin/vimado-dmenu's socket (#249); without it the script falls back to dmenu
  if config.dmenu then
    local ok, err = require("vimado.dmenusrv").start()
    if not ok then io.stderr:write("vimado: dmenu: no socket: " .. tostring(err) .. "\n") end
  end

  -- desktop (root window) clicks: right (or a long press, #575) (re)opens
  -- the desk menu at the pointer, left dismisses it; scroll steps through lines (#269)
  root.buttons(gears.table.join(
    awful.button({}, 3, function() deskmenu.show() end),
    require("vimado.hold").button(function() deskmenu.hide(); cmdpalette.hide() end,
      function() deskmenu.show() end, { now = true }),
    awful.button({}, 4, function() run_path(bindings.ROOT_SCROLL[4]) end),
    awful.button({}, 5, function() run_path(bindings.ROOT_SCROLL[5]) end)
  ))

  -- ── rules ────────────────────────────────────────────────────────────────
  local client_rules = require("vimado.client_rules")
  local vimado_rules = {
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
  -- user rules (#639) appended after vimado's own so compat.rules() / MCP
  -- list_rules see the whole set on every backend.
  local user_rules = client_rules.resolve(config.client_rules, awful, screen)
  -- raw `rules` (#657) last, callbacks guarded (vimado/guard.lua)
  local rawrules = require("vimado.rawrules")
  local raw = rawrules.guarded(config.rules, function(fn, knob)
    return require("vimado.guard").wrap(fn, knob, { title = T("t_rules") })
  end)
  compat.client_rules(rawrules.merge(vimado_rules, user_rules, raw))

  -- titlebars (+ the opt-in foot): floating clients always show them; tiled
  -- honor titlebars_on_tiled. Clients that ask for no decorations (Motif
  -- hints, e.g. frameless Electron/CSD apps) draw their own and get neither.
  -- only the bars vimado/titlebars.lua builds: awful.titlebar.show on a missing
  -- one runs new(c, nil), which rebuilds "top" at the default, font-derived size
  local titlebar_positions = require("vimado.clientbar").positions(config.titlebar.foot, config.zen.titlebar)
  local inset, insetmat = require("vimado.inset"), require("vimado.insetmat")
  local zenmode = require("vimado.zenmode")
  -- focus (insetmat's refocus): a framed mat client's sizes follow its border
  -- width; unchanged parts skip place() and the signal, the strips repaint on
  -- focus themselves (vimado/titlebars.lua) (#770)
  local function apply(c, focus)
    -- a scratchpad (#287) is a bare dropdown, floating or not
    local decorated = not c.requests_no_titlebar and not c.vimado_scratch
    local show = decorated and (c.floating or config.titlebars_on_tiled)
    -- zen (#331): one slim strip on its side, the other bar sized 0; with bar
    -- tabs (#701) the bar hides, so a tiled client gets the strip back too
    local zcfg = config.zen
    local zon = zenmode.on(c.screen)
    show = show or (decorated and zon)
    local sizes = show and zen.sizes(zon, zcfg.titlebar, palette.px(zcfg.size))
    titlebars.zen(c, sizes ~= nil, zcfg.titlebar)
    -- the mat and layers need all four bars: show() requests them (vimado/titlebars.lua) if not built yet
    if insetmat.frames() and not titlebars.bar_sizes(c) then awful.titlebar.show(c, "top") end
    local built = insetmat.frames() and titlebars.bar_sizes(c)
    if built then
      -- insets (#712): every side holds the mat beside the app, top and bottom
      -- their bar too; built only once the bars are (request::titlebars)
      -- layers (#733): a lifted or pinned client's border and lift outside both
      local bars = sizes or built
      local top, mat = show and bars.top or 0, insetmat.applies(c) and insetmat.size() or 0
      local parts = inset.sizes{ top = top, bottom = show and bars.bottom or 0, mat = mat,
        edge = insetmat.edges(c, top + mat) }
      if focus and inset.same(insetmat.placed(c), parts) then
        -- the sizes are unchanged, but a framed mat client's frame look (the
        -- focus tone and border) is not; titlebars' focus handler leaves those
        -- mats to place(), so repaint them here (#812)
        if insetmat.framed(c) and insetmat.applies(c) then titlebars.place(c, parts) end
        return
      end
      -- 4.3 grows a floating window to keep its content when a titlebar
      -- changes size; the frame must not: restore it after the change, so the
      -- wider focused border grows inward and the content shifts 1px, as the
      -- client's own border does (#812). A tiled frame comes from the layout.
      local keep = focus and c.floating and c:geometry() or nil
      -- built: a side's size is all show / hide set, and 4.3's show resets it
      -- to the build size first (new()), a second resize and shape pass (#770)
      for _, pos in ipairs({ "top", "bottom", "left", "right" }) do
        local n = parts[pos].size
        local _, now = c["titlebar_" .. pos](c)
        if now ~= n then c["titlebar_" .. pos](c, n) end
      end
      insetmat.place(c, parts)
      titlebars.place(c, parts)
      if keep then
        -- 4.3 honours the client's size hints on an explicit geometry change:
        -- the focused border's 1px would otherwise quantize the frame away a
        -- little each focus. keep is this frame, just before the titlebars
        -- moved, so the x/y follow a move and a resize follows a resize (#812)
        local honor = c.size_hints_honor
        c.size_hints_honor = false
        c:geometry{ x = keep.x, y = keep.y, width = keep.width, height = keep.height }
        c.size_hints_honor = honor
      end
    else
      for _, pos in ipairs(titlebar_positions) do
        if show then awful.titlebar.show(c, pos) else awful.titlebar.hide(c, pos) end
        -- show re-applies the skin's size first; the strip sizes it after
        if sizes then c["titlebar_" .. pos](c, sizes[pos]) end
      end
    end
    -- awful emits nothing on show / hide; a bare client's task carries its controls (#322)
    c:emit_signal("vimado::titlebar")
  end
  -- signals pass more than c (manage's context): never a focus flag
  local function update_titlebar(c) apply(c) end
  client.connect_signal(compat.signal("manage"), update_titlebar)
  client.connect_signal("property::floating", update_titlebar)
  client.connect_signal("property::requests_no_titlebar", update_titlebar)
  client.connect_signal("property::vimado_scratch", update_titlebar)
  client.connect_signal("property::screen", update_titlebar)
  awesome.connect_signal("vimado::zen", function(s)
    for _, c in ipairs(s.all_clients) do update_titlebar(c) end
  end)
  insetmat.setup(update_titlebar, function(c) apply(c, true) end)
  awesome.connect_signal("vimado::config_changed", function()  -- titlebars_on_tiled
    for _, c in ipairs(client.get()) do update_titlebar(c) end
  end)

  -- while a modal mode holds, the focused one takes its colour (#159)
  local mode_color
  -- border by state: focus (ink, .mt-window.focus) > frozen > agent > urgent > marked > ink_4
  require("vimado.freezer").setup()
  local function paint_border(c)
    c.border_color = states.border(c, c == client.focus, beautiful, mode_color)
  end
  -- property::marked, not marked/unmarked: awful 4.3 emits those before it stores c.marked (#212)
  for _, sig in ipairs({ "focus", "unfocus", "property::urgent", "property::marked", "property::vimado_agent", "property::vimado_frozen" }) do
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
  client.connect_signal(compat.signal("manage"), function(c)
    if awesome.startup and not c.size_hints.user_position
       and not c.size_hints.program_position then
      awful.placement.no_offscreen(c)
    end
  end)

  -- the user's `init` functions last, guarded (vimado/api.lua, ADR 0029)
  require("vimado.api").run_init(config.init)
end

return M
