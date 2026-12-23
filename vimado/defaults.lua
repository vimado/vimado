-- vimado/defaults.lua — built-in knobs. Don't edit: override them from
-- ~/.config/vimado/config.lua or require("vimado").setup{...} (see docs/CUSTOMIZING.md).
-- Pure data: no AwesomeWM requires.
return {
  -- manga-kami (newsprint), manga-yoru (indigo night), manga-yami (sumi night),
  -- manga-kuro (true black), manga-shiro (true white) or manga-sakura (blossom);
  -- nahui-midnight, nahui-paper, nahui-vivid, nahui-vivid-light, nahui-aero or nahui-vaporwave pick the
  -- nahui skin (in progress, #32).
  -- Restart awesome to apply.
  theme    = "manga-kami",
  -- normal, touch or tv: bar height, hit targets, chrome font, gaps, borders
  -- (vimado/density.lua). Restart awesome to apply.
  density  = "normal",
  -- long press (a held button 1, 500 ms) on the chrome acts as its right
  -- click: "auto" = on for touch and tv densities, true / false to force (#575)
  long_press = "auto",
  modkey   = "Mod4",          -- Super
  terminal = "kitty",
  -- name a `terminal` client by the program in it (#710, ADR 0031): from its
  -- title (kitty's shell integration sets it), in the minimap ("vi" over
  -- "k", "$" at a prompt), the bar's tabs and chips and the windows list
  terminal_names = true,
  -- a new terminal (mod+enter, the launch role) starts in the focused terminal's
  -- working directory (its foreground process's), else in $HOME (#711)
  terminal_cwd = true,
  -- theme kitty from the active theme + tag ink: writes ~/.config/kitty/vimado.conf
  -- and reloads your kittys (SIGUSR1); needs `include vimado.conf` in kitty.conf
  kitty    = true,
  -- theme GTK 3/4 apps from the theme + tag ink (vimado/gtk.lua): writes the
  -- vimado-a/vimado-b themes, gtk-{3,4}.0/settings.ini and gtk-4.0/gtk.css (a file
  -- you wrote yourself is kept); live in GTK3 with vimado-xsettingsd.service
  gtk      = true,
  -- theme Qt6 apps via qt6ct (vimado/qt.lua), opt-in: needs qt6ct and
  -- QT_QPA_PLATFORMTHEME=qt6ct in the session env (docs/CUSTOMIZING.md#qt);
  -- writes ~/.config/qt6ct/{qt6ct.conf,colors/vimado.conf} (a file you wrote is kept)
  qt       = false,
  editor   = "nvim",
  -- "Files" in the desk menu and the palette; any command (a GTK/Qt file manager).
  -- Never pcmanfm-qt --desktop: it paints over the wallpaper and desk menu.
  file_manager = "thunar",
  -- launcher_cmd: unset => the palette's app list (vimado/launcher.lua); set => run instead (e.g. "rofi -show drun")
  -- screenshot_cmd: unset => Print saves a region, shift+Print the focused window,
  -- mod+Print the screen (vimado.screenshot); set => it replaces Print's action only

  -- flavor toggles (mirror mockup TWEAK_DEFAULTS)
  show_registration = false,
  show_margin_notes = false,
  show_toast        = true,
  -- warn (log + toast) when another daemon owns the notification D-Bus name;
  -- false for a deliberate dunst/mako setup. The check still runs (#78)
  warn_notify_owner = true,

  -- notification rules and per-skin toast templates (#654): rules is a list,
  -- first match wins; template = { manga = fn, nahui = fn }, each fn(ctx)
  -- returns the toast's widget. See docs/CUSTOMIZING.md
  notifications = { rules = {}, template = {} },

  -- restart awesome when the user config file is saved, if it validates; a bad
  -- save toasts the error and keeps the session (vimado/reloader.lua, #290)
  reload_on_save    = false,
  global_ink        = "red",  -- the ink of every line not given its own (paragraphs, #229)
  wallpaper_sfx     = "ZAWA ZAWA",
  -- "pattern" (Cairo halftone), "panel" (image in one koma on the desk) or
  -- "full" (image full bleed).
  wallpaper_mode    = "pattern",
  wallpaper_ink_print = true, -- grayscale + contrast on the image modes
  -- image per mode; relative paths resolve against this checkout, "~/" to $HOME
  wallpaper_images = {
    panel = "wallpapers/cat-warrior.svg",
    full  = "wallpapers/city.svg",
  },
  gutter           = "auto", -- side wibar: "auto" shows it with 2+ lines that hold clients (#765, #778); true / false at startup; Zb (mod+shift+z b) toggles
  gutter_side      = "left", -- the side bar's screen edge: "left" | "right" (portrait: bottom either way)
  -- the gutter's sections in order (#652): "taglist" (the minimap), "sys",
  -- "player", or function(ctx) -> widget for your own (docs/CUSTOMIZING.md).
  -- Those after "taglist" sit at the bar's end (bottom; right when portrait).
  -- "launcher", "palette", "osk", "kbd", "tray", "clock": the bar's items, in
  -- the side gutter while it shows when wibar.* lists them too (#766)
  gutter_sections  = { "launcher", "taglist", "sys", "player", "palette", "osk", "kbd", "tray", "clock" },
  -- your own polled cells (#655): { name, command = argv | fn = function(ctx),
  -- interval, parse = function(ctx) }, placed by name in wibar.left / center /
  -- right or gutter_sections (docs/CUSTOMIZING.md#user-cells)
  cells            = {},
  keyhint           = false,  -- bottom-centre key hint strip while no client has focus, or a modal mode holds
  -- vimado AI (Ollama chat, mod+g): false, true (its defaults) or its options
  -- table, e.g. { ollama = { model = "qwen2.5:3b" } }; see docs/ai.md
  ai                = false,
  -- MCP control of this session by an agent (Claude): false, true (tiers read
  -- + act) or { allow = { "read", "act", "screen", "spawn" } } (tiers in vimado/mcp/policy.lua)
  mcp               = false,
  -- bin/vimado-dmenu's per-display socket: the palette as dmenu (#249); false
  -- serves none, and the script falls back to dmenu / rofi -dmenu
  dmenu             = true,
  -- vim-like modal layer (vimado/modes.lua, #154, ADR 0014, 0016): true (mod+;
  -- enters normal mode; mod+<key> runs <key> once), false (only the globals
  -- that complete an action) or { key = "Mod4+semicolon" } (modifiers + keysym, X names);
  -- reveal = false keeps the bars under a fullscreen client while a mode holds (#328);
  -- bar_edge = false keeps the focused screen's bar edge out of the mode's ink (#518)
  modal             = true,
  -- keys: unset. A global by its id (the description Zs shows) -> a combo
  -- ("mod" is modkey) or false to unbind it; the mode key stays. A combo ->
  -- a normal-mode key path binds a global of its own (ADR 0016):
  -- keys = { ["next layout"] = "mod+F2", ["undo"] = false, ["mod+F1"] = { "Z", "s" } }
  -- or a combo -> an action of yours, { label, run = function(ctx) | "shell" | argv } (#288).
  -- mode_keys: unset. A mode (normal, visual, media, client, pointer) -> keys of
  -- your actions and sub-states, merged strictly into its keytable (ADR 0016):
  -- mode_keys = { media = { o = { label = "open with", run = "..." } } }
  -- modes: unset. Whole modes of your own: name -> { label, enter, timeout, keys }; enter is a
  -- combo or a key path under normal mode, keys the same actions as mode_keys (+ exit = true):
  -- modes = { music = { enter = "mod+y", timeout = 3, keys = { p = { label = "play", run = "mpc toggle" } } } }

  -- power dialog / launcher fallback commands (logout = awesome.quit)
  power = {
    lock     = "loginctl lock-session",
    suspend  = "systemctl suspend",
    reboot   = "systemctl reboot",
    shutdown = "systemctl poweroff",
    -- seconds idle before the X screensaver fires, which xss-lock locks on
    -- (600 is the X server's own default); somewm: swayidle locks; 0 = never
    idle     = 600,
    -- seconds idle before DPMS turns the screen off (xset dpms; skipped on a
    -- server without DPMS; somewm: swayidle); 0 = DPMS off
    blank    = 900,
    -- seconds after the idle lock (logind's IdleSinceHint, fed by
    -- vimado-xss-lock.service; somewm: swayidle) before `suspend` runs; 0 = never
    suspend_after = 0,
    -- at the critical battery crossing, after a one-poll grace:
    -- "suspend" | "hibernate" | "poweroff" | false
    critical_action = "suspend",
  },

  -- your own commands, run once per session, not again on a restart (#458): a
  -- list of shell strings or argv lists, e.g. { "kwalletd6", { "nextcloud", "--background" } }.
  -- XDG autostart entries (.desktop) start by themselves: INSTALL.md#autostart
  autostart = {},

  -- your startup code (#649, ADR 0029): a list of functions, each fn(ctx) run
  -- after setup on every start, a restart too; where api.on / subscribe calls
  -- go, never in a module's body. See docs/API.md
  init = {},

  -- the on-screen keyboard (#464, ADR 0026): Zk, the palette's `osk` and the bar
  -- button at touch / tv show it docked under the focused screen. enabled: false
  -- drops all three; layout: "terminal" (the only one). Its size is the density's.
  -- cmd: an external one instead (#466), a program name or an argv list, e.g.
  -- "onboard" (X11) or { "wvkbd-mobintl", "-L", "300" } (wayland). vimado themes it
  -- from the tokens and draws nothing itself: no vimado row.
  osk = { enabled = true, layout = "terminal" },

  -- the scroll layout (ADR 0027): edge "tabs" shows whole columns only; "cut"
  -- (one screen only, else tabs) lets a column straddle the screen edge.
  -- widths are the column-width presets (z H / z L cycles through them);
  -- sidescrolloff is how many columns follow keeps visible around the cursor.
  scroll = { edge = "tabs", widths = { 1 / 3, 1 / 2, 2 / 3 }, sidescrolloff = 0 },

  -- percent left, while discharging, at which the battery cell alerts and
  -- a toast shows (laptops only: no battery, no cell)
  battery = { low = 15, critical = 5 },

  -- monitoring widgets folded (#326): a letter and its value, polled less
  -- often; the group's toggle (▾ / ›) or Zf opens them all. false keeps one open
  fold = { cpu = true, mem = true, gpu = true, net = true, vol = true, bat = true },

  -- zen mode (#331): the bars, the gutter and the idle keyhint hide; a hover
  -- on the screen edge or any modal mode brings them back; clients keep one
  -- slim strip with the title. on: start in zen; scope: "global" (one flag)
  -- or "line" (each line remembers zen, switching lines applies it);
  -- titlebar: the strip's side, "top" | "bottom"; size: its height (px)
  zen = { on = false, scope = "global", titlebar = "top", size = 14 },

  -- a client docked to a screen edge with struts (#646, ADR 0028; client mode `z p`
  -- + h / j / k / l): size is the fraction of the workarea a tiled client takes when
  -- it docks (a floating one keeps its size); snap: a floating client dropped by the
  -- mouse within awful.mouse.snap's distance of a screen edge docks there (#653)
  dock = { size = 1 / 3, snap = false },

  -- the docs `help` (palette) and Zh open (#509), in a `terminal`: viewer is any pager or
  -- markdown viewer, "glow -p" or "mdcat %s" (%s places the file; without it
  -- the path comes last; no shell runs, so no pipes: wrap one in a script). Unset: $PAGER, else "less -R"
  docs = {},

  -- manga bar: hide the tasklist while the viewed tags hold fewer clients than
  -- tasklist_min (one entry repeats the titlebar); 0 = always show it.
  -- clock_format: strftime for the manga clock's time text, after the weekday chip (#327)
  -- focus_edge: with two or more screens, the focused one's bar carries an accent edge and the
  -- others' lose their marks (#519); false = every bar alike
  -- left / center / right: the bar's cells in order (#650, vimado/barslots.lua), built-in
  -- ids or function(ctx) -> widget; one list for both skins (aux is manga's, hint and sys
  -- nahui's: the other skin draws nothing for them)
  wibar = { tasklist_min = 2, clock_format = "%d %b %H:%M", focus_edge = true,
    left = { "launcher", "aux", "taglist", "layout", "mode", "reg" },
    center = { "hint", "tasks", "ctls" },
    right = { "sys", "tray", "palette", "osk", "kbd", "agent", "ai", "clock" } },

  -- manga bar tasks other than the focused one show the window name (or the
  -- class) cut to max_chars characters, an ellipsis last (#322)
  tasklist = { max_chars = 12 },

  -- foot: a second bar under each client with class, layout and the property
  -- glyphs, which otherwise sit on the left of the one titlebar (#522).
  -- props: the glyphs that may show, any of these ids; they always draw in
  -- this order, master first. {} = none
  titlebar = { foot = false,
               props = { "master", "floating", "docked", "sticky", "ontop", "maximized", "fullscreen",
                         "frozen", "marked", "scratch", "agent" } },

  -- middle-click on a tasklist task or a gutter minimap cell: that client's
  -- actions in the palette's pick list, in this order (#323); false = off.
  -- ids: floating, sticky, ontop, maximized, line, freeze, mark,
  -- client_mode (only with `modal`), close
  client_actions = { "floating", "sticky", "ontop", "maximized", "line", "freeze", "mark", "client_mode",
                     "close" },

  -- gutter minimap: labels tell windows of one app apart (#275). Each rule
  -- { class = "firefox", name = "Home Assistant", label = "HA" }: class
  -- exact (case-insensitive), name an optional Lua pattern on the title,
  -- label 1-2 columns; the first match wins, the class initial shows small.
  -- { program = "nvim", label = "nv" } labels a terminal running it (#710).
  -- rows: a line's cells wrap to this many rows of `cols`, then +n (#325; the
  -- portrait bar keeps 1); cols: cells a row, 3 by default, the gutter's
  -- width follows (#704); marks: a client's mark letter on its cell;
  -- labels entries and marks may also be functions (#652, docs/CUSTOMIZING.md);
  -- line_names: "off" | "named": a line you named (`t r`) shows its first 3
  -- columns under its number (#638; the hover tip always has the whole title)
  minimap = { labels = {}, rows = 2, cols = 3, marks = true, line_names = "off" },

  -- the command palette: lua = the ":lua <chunk>" and ":= <expr>" queries run
  -- Lua in awesome, as vanilla's mod+x prompt does (#270); false = plain text.
  -- view: pick lists as rows or a grid of cells (#510), "list" | "grid" for
  -- all, or by source { launcher =, dmenu =, media = }; C-t toggles while open.
  -- shell: the ":!cmd" (output as a toast) and ":term cmd" queries (#709);
  -- launcher_run: Enter on launcher text that matches nothing runs it by
  -- `sh -c`, as awesome's mod+r prompt did
  palette = { lua = true, shell = true, launcher_run = false, view = { launcher = "grid" } },

  -- titlebars on tiled clients? false (#701, ADR 0030): bar tabs, the focused
  -- client's tab its inlaid titlebar; true: titlebars and the old tasklist.
  -- Floating clients always get one (their drag handle).
  titlebars_on_tiled = false,

  -- GUI clients as insets (#712, ADR 0031 TUI first): a client whose class isn't
  -- a terminal's sits in a tone mat (manga screentone, nahui a hatch), as do its
  -- bar chip and minimap cell; fullscreen and maximized ones drop it. Terminals:
  -- the `terminal` knob's class plus `terminals`. false: no mat. Restart to apply.
  insets = { terminals = { "Alacritty", "foot", "org.wezfurlong.wezterm", "XTerm", "st" } },

  -- client layers (#733, epic #731): a floating client is lifted (manga a hard
  -- ink offset, nahui a hairline echo; deeper ontop) with a rule under its
  -- title, a sticky one pinned (its top-right corner folded, the sticky glyph
  -- on its chip); fullscreen and maximized ones drop both. false: neither.
  -- Restart to apply.
  layers = true,

  -- lines (tags) are dynamic (ADR 0015): a screen starts with one and grows
  -- up to max_lines, a guard against runaway growth only
  max_lines = 20,

  -- line rules (#228): route a new client to a named line, made if missing,
  -- e.g. { { class = "firefox", line = "web" } }; see docs/CUSTOMIZING.md
  line_rules = {},

  -- client rules (#639): user window rules appended to vimado's own; see
  -- docs/CUSTOMIZING.md
  client_rules = {},

  -- raw awful rules (#657): appended after client_rules, checked for shape
  -- only; callbacks are guarded. Prefer client_rules; see docs/CUSTOMIZING.md
  rules = {},

  -- big SFX word -> JP kana (wallpaper)
  wallpaper_sfx_jp = {
    ["ZAWA ZAWA"] = "ザワザワ",
    ["KATA KATA"] = "カタカタ",
    ["KIRA KIRA"] = "キラキラ",
    ["DOON"]      = "ドーン",
    ["SHIIN"]     = "シーン",
  },
}
