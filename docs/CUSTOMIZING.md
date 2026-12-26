# Customizing vimado

Defaults live in `vimado/defaults.lua`; don't edit the checkout. Override them in layers,
later wins:

1. `vimado/defaults.lua` — built-in.
2. User file — `$VIMADO_CONFIG`, else `${XDG_CONFIG_HOME:-~/.config}/vimado/config.lua`.
   Returns a table of just the keys you change (start from `config.example.lua`).
3. `require("vimado").setup{ ... }` in `rc.lua`.

Merging: maps merge (`wallpaper_sfx_jp`, `wallpaper_images`; set a key to `false` to drop it),
lists replace. `keys` merges too, but there `false` is kept: it unbinds that key.

Validation: an unknown key, wrong type or unknown theme/ink skips the *whole user
file* with a critical notification (the rice still starts on defaults + `setup` opts).
The same mistake in `setup{}` opts raises: awesome falls back to its default config.

Restart awesome (`ZR`, `mod+shift+z R`) after changes. Moving an existing awesome `rc.lua`
onto these knobs: [MIGRATING.md](MIGRATING.md).

Copyable configs in [`examples/`](../examples): `minimal/config.lua` (a handful of knobs) and `modular/` (a config dir with modules and a `cells` entry in `wibar.right`). Try one in a
nested session with `VIMADO_CONFIG=examples/minimal/config.lua bin/test-xephyr.sh`; `make check-examples`
loads and validates each.

## Config modules

`config.lua` can `require` its own modules from its directory (#648): `require("mine.bar")`
loads `<config dir>/mine/bar.lua` (or `mine/bar/init.lua`), ahead of the system's modules of the
same name:

```
~/.config/vimado/
├── config.lua        return { scratch = require("mine.scratch"), keys = require("mine.keys") }
└── mine/
    ├── scratch.lua   return { term = { key = "t", cmd = "kitty --class vimado-term", class = "vimado-term" } }
    └── keys.lua
```

- `vimado.*` is vimado's namespace (ADR 0029): `require("vimado.…")` always loads vimado's own module,
  never one from the config dir, so a config kept in the checkout works. Name yours otherwise
  (`mine`, your handle).
- Loading the config has no side effects: `reload_on_save` loads it again inside the running
  session to check a save, so a module only defines tables and functions. It never connects
  signals, spawns or builds widgets when it is required: startup code goes in [`init`](API.md#init).
- A worked config dir: [`examples/modular/`](../examples/modular).
- A module that fails to load or raises skips the user file like any other error, and the
  toast names the module's file and line.
- `reload_on_save` watches `config.lua` and the modules it required while loading, not the
  whole directory. A module required later, from inside a function, isn't watched.

## Core
- <a id="modkey"></a>`modkey` — default `"Mod4"` (Super). Use `"Mod1"` for Alt.
- <a id="terminal_cwd"></a>`terminal_cwd` (default `true`): a new terminal (`mod+enter`, the launch `t` role, the palette's `:term cmd`) starts in the working directory of the focused terminal's foreground process (the foreground group of the tty of its shell, `/proc/<pid>/cwd`), and in `$HOME` when the focused client is not a terminal (class = the `terminal` program's name, case apart). kitty, foot and alacritty get their directory flag; any other terminal is started through a `cd` wrapper (`sh -c 'cd -- "$1" && shift && exec "$@"'`), the directory passed as an argument. A `terminal` with quoted arguments is split on whitespace. `false`: the terminal starts as before, in awesome's directory.
- <a id="terminal"></a>`terminal` (default `"kitty"`), `editor` (default `"nvim"`), `launcher_cmd` (unset: `mod+r` lists the installed apps in the palette; set: a shell line run instead, e.g. `"rofi -show drun"` or `"rofi -show run"`; the insert keys then place the first app window that maps while it runs or within 5 s of it exiting 0; a non-zero exit, such as rofi's Escape, places nothing).
- <a id="terminal_names"></a>`terminal_names` (default `true`, #710, ADR 0031): a `terminal` window (its class is the `terminal` knob's
  program, `kitty`) is named by the program running in it, read from its title (kitty's shell integration
  sets it to the command line, and to the cwd at a prompt; a `user@host: ` prefix is dropped). The minimap
  cell shows `vi` (nvim, vim), `ht` (htop), `bt` (btop), `@g` (`ssh garden`), `$` at a prompt, else the
  program's first two columns, over the class initial; `minimap.labels` rules win, and a `{ program, label }`
  rule changes one program's label. The focus tab reads `nvim · file.lua` and `ssh garden` instead of
  `kitty · ...`, a chip `nvim file.lua` or the prompt's cwd, with the program's glyph when vimado has one; the
  palette's windows list shows the same text and matches the program as it does a class. A line not named
  (`t r`, `line_rules`) takes its terminal master's program or prompt cwd as its title (`1 nvim`, `1 ~/src/x`,
  #730). A title that says nothing (empty, `kitty`) keeps the class. `false` names terminals by their class again.
- <a id="file_manager"></a>`file_manager` — default `"thunar"`; the "Files" entry in the desk menu and the palette. The palette pins `terminal`, `editor` (in the terminal) and `file_manager`
  above the installed apps. Any command works. Never run `pcmanfm-qt --desktop` alongside vimado: it paints
  over `vimado/wallpaper.lua` and `vimado/deskmenu.lua`.
- <a id="screenshot_cmd"></a>`screenshot_cmd` — shell command that replaces Print's action (pipes allowed); unset by default.
  Without it Print screenshots a region, `shift+Print` the focused window and `mod+Print` the screen
  (maim + xclip; [somewm](THEMES.md#somewm-wayland) needs wl-clipboard instead): a PNG goes to `Screenshots/` in the pictures dir (`$XDG_PICTURES_DIR`, else `~/.config/user-dirs.dirs`, else `~/Pictures`), to the
  clipboard, and a toast shows its path. The two other keys always use the built-in.
- <a id="power"></a>`power` — `lock`, `suspend`, `reboot`, `shutdown` shell commands run by the power dialog
  (desk menu, right-click the desktop) and the native launcher fallback. A map,
  so override just one: `power = { lock = "slock" }`. Logout always calls `awesome.quit()`.
  The default lock, `loginctl lock-session`, runs i3lock directly when awesome has no logind
  session ([session daemons](ASSETS.md#session-daemons)); on somewm it runs swaylock
  ([THEMES.md](THEMES.md#somewm-wayland)).
  `power.idle` (default `600`) is the seconds of inactivity before the X screensaver fires,
  which `vimado-xss-lock.service` locks on; `0` = never. vimado sets it with `xset s` at every
  start, so it overrides an `xset s` in `~/.xprofile`.
  `power.blank` (default `900`) is the seconds of inactivity before DPMS turns the screen off
  (`xset +dpms dpms`, one timeout for standby, suspend and off); `0` = DPMS off. Like `idle`, it
  is set at every start, so it overrides an `xset dpms` in `~/.xprofile`. Skipped, with a
  warning in awesome's log, on a server without DPMS (Xephyr, Xvfb, xpra).
  `power.suspend_after` (default `0` = never) is the seconds after the idle lock before
  `power.suspend` runs, once per idle period. vimado reads awesome's own logind session
  (`IdleHint`, `LockedHint`, `IdleSinceHint`), which an X session only gets while
  `vimado-xss-lock.service` runs: without xss-lock or a logind session (lingering xpra) it never
  fires (a warning in awesome's log says so), and it needs `power.idle` > 0 (validation rejects
  it otherwise). The system-wide alternative is a root `logind.conf.d` drop-in with `IdleAction=suspend`.
  `power.critical_action` (default `"suspend"`; `"hibernate"`, `"poweroff"` or `false`) runs one
  poll (60 s) after the battery crosses `battery.critical`, unless it is plugged in by then;
  once per crossing, also across a restart, `ZR` (a marker in `$XDG_RUNTIME_DIR/vimado/`).
  `suspend` and `poweroff` run `power.suspend` / `power.shutdown`. A nested or capture vimado
  (`VIMADO_SESSION=0` or `VIMADO_NESTED=1`, so also `bin/test-xephyr.sh -s`) never runs it nor
  `suspend_after`.
  A playing video pauses all three: vimado owns `org.freedesktop.ScreenSaver` (#146), and while an
  app holds an `Inhibit` cookie the X screensaver and DPMS are off (`xset s off`, `xset -dpms`)
  and `suspend_after` holds; the last `UnInhibit`, or the last holder quitting or crashing,
  restores `idle` and `blank`. Cookies survive a restart (`ZR`). Chromium and Electron apps only ask
  over D-Bus; Firefox, mpv and VLC also suspend the X screensaver themselves. If another program
  (a desktop's power manager) already owns the name, vimado leaves it alone and says so in awesome's
  log. A cookie lives as long as its caller's bus connection, so a one-shot
  `busctl --user call ... Inhibit` is dropped as soon as busctl exits. A nested vimado serves it
  only on its own bus (`dbus-run-session bin/test-xephyr.sh`), never on the host's.
  On somewm (Wayland, no `xset`) vimado runs `swayidle -w` instead, restarted with every reload:
  `timeout <idle>` runs the lock, `timeout <blank>` `somewm-client dpms off` (on again at the
  first input), and in a real session also `lock` (from `loginctl lock-session`), `before-sleep`
  and `idlehint <idle>`, which sets logind's `IdleHint`. An `Inhibit` sets `awesome.idle_inhibit`,
  which holds swayidle's timeouts like any Wayland idle inhibitor (mpv, browsers).
  `SimulateUserActivity` restarts the idle timers. swaylock sets no `LockedHint`, so there
  `suspend_after` counts from `IdleHint` alone, which rises with the idle lock. Without swayidle
  installed, awesome's log says `idle` and `blank` aren't applied.
- <a id="gutter"></a>`gutter` (default `"auto"`, #778) — `true` shows the gutter at startup, `false` hides it; `Zb` (`mod+shift+z b`) toggles it either way, on every screen. While hidden, its cells (sys, vol, player) stop polling. (`aux_bar` is the deprecated name: it still loads, with a toast.)
  `"auto"` (#765, the default): each screen shows its gutter with two or more lines that hold clients and hides it with one
  (an empty line does not count; scratchpads and pinned clients are on no line). `Zb` and the bar's `▮` cell then
  act on one screen (`Zb` the focused one) and pin the choice, the cell drawn in the theme accent: every `Zb` flips
  what shows, so a pin that auto disagrees with is dropped (back to auto), otherwise the flip is pinned. Pins last
  until the next `Zb` or a restart. A one-line session starts without the gutter; `gutter = true` keeps the old every-screen behaviour.
- <a id="gutter_side"></a>`gutter_side` (default `"left"`) — the screen edge the side gutter sits on, `"left"` or `"right"` (#706). Its
  strut, ink edge, zen's edge hover, the scroll layout's edge tabs, docks, the registration marks and the wallpaper's
  desk area and line stamp follow it, on every head. The portrait gutter stays at the bottom either way. Restart to apply.
- <a id="gutter_sections"></a>`gutter_sections` (default `{ "launcher", "taglist", "sys", "player", "palette", "osk", "kbd", "tray", "clock" }`)
  — the gutter's sections in order (#652): `"taglist"`
  (the minimap), `"sys"` (cpu, mem, gpu, net, vol, battery; left out on a screen under 540px tall), `"player"`, the
  bar's items (#766, below), and your own as `function(ctx)` returning a widget (an [`api.draw`](API.md#apidraw) canvas or row). Each id at most
  once; the list replaces the default whole, so leave an id out to drop that section. Sections up to and with
  `"taglist"` sit at the bar's start (top; left on the portrait bottom bar), those after it at its end; without
  `"taglist"` all sit at the start. A user section gets the gutter's rule before it, as the others do.
  The bar's items `"launcher"`, `"palette"`, `"osk"`, `"kbd"`, `"tray"` and `"clock"` (#766) sit in the side gutter
  while it shows and go back to their [`wibar.*`](#wibar-slots) slot when it hides (`Zb`): an item moves only while
  both lists hold it, so drop it from `gutter_sections` to keep it in the bar, or from `wibar.*` to have it nowhere
  (vimado's tray then never takes the icons from another tray program). The launcher is a 22px mark in the gutter's
  corner (#790), the bar-high cell above line 1 where the bar starts; neighbouring other items form one block, the foot the buttons (touch / tv only, as in the bar), the layout name, the
  tray as one column of 16px icons and a two-line clock (`%H` over `%M`, the day under them; `wibar.clock_format`
  stays the bar's). The portrait (bottom row) gutter keeps them in the bar.
  vimado calls the builder once per screen each time it builds the gutter (startup, and again when a screen
  crosses the portrait / compact breakpoints), and never undoes what it did: subscribe once in an `init` function
  and update the widgets your builder keeps (a weak-keyed table), not from the builder. A builder that raises or returns `nil`
  leaves its section out; the raise is logged with your file and line and toasted once per session (ADR 0029).
  - `ctx.screen`: the screen. `ctx.orient`: `"vertical"` (the left column) or `"horizontal"` (the portrait bottom
    bar). `ctx.skin`: `"manga"` | `"nahui"`. `ctx.size`: the bar's thickness in px (the column's width, the row's
    height): fit your widget to it across the bar.
  ```lua
  -- ~/.config/vimado/mine/gutter.lua
  local api = require("vimado.api")
  local M = {}
  function M.dot(ctx)
    return api.draw.canvas{
      size = function() return ctx.size, ctx.size end,
      paint = function(_, cr, w, h)
        cr:set_source(require("gears").color(api.ink.current().color))
        cr:arc(w / 2, h / 2, w / 4, 0, 2 * math.pi)
        cr:fill()
      end,
    }
  end
  return M
  -- config.lua: gutter_sections = { "taglist", require("mine.gutter").dot, "sys", "player" }
  ```
- <a id="user-cells"></a>`cells` (default `{}`) — polled cells of your own (#655), a lain / vicious replacement drawn
  with vimado's look. Each entry is `{ name, command | fn, interval, parse }`; place it by `name` in
  [`wibar.left` / `center` / `right`](#wibar-slots) or `gutter_sections`, as a built-in id. A cell listed nowhere
  never runs; each placement on each screen polls on its own and stops with its bar (a hidden gutter pauses it).
  - `name`: a word (letters, digits, `_`, `-`), not a built-in bar or gutter id; nahui's bar and the gutter show it as
    the cell's label.
  - `command`: an argv list run every `interval` s, no shell (`{ "mpc", "current" }`; wrap a pipeline in
    `{ "sh", "-c", "..." }` yourself). A run still going when the next is due skips that beat.
  - `fn(ctx)` instead of `command`: called every `interval` s; hand it the output with `ctx.report(output)`, now or
    later (from an [`api.spawn`](API.md#apispawnargv-on_exit) callback). `ctx.name`: the cell's name.
  - `interval`: seconds, 1 or more (default 5).
  - `parse(ctx)` (optional): `ctx.output` is the run's stdout (or what `fn` reported), `ctx.name` the cell's name.
    Return the text, or `{ text, alert, level }`: `alert = true` draws the value in the accent, `level` (0..100) adds a
    sample to the bar cell's sparkline (the gutter shows the text only). `nil` keeps the last value. Without `parse`
    the cell shows the output's first non-blank line.
  - A raising `fn` or `parse` (or a table without `text`) keeps the last value; it is logged with your file and line on
    every run and toasted once per session (ADR 0029). Each run, its output and error show in MCP's
    `vimado_widgets_state` (the output only with the `private` tier: it may be yours, a track or a mail count).
  - A bad spec, a repeated or built-in name, or a placed name with no cell refuses the config file.
  ```lua
  cells = {
    { name = "mpd", command = { "mpc", "current" }, interval = 5 },
    { name = "load", command = { "cat", "/proc/loadavg" }, interval = 2,
      parse = function(ctx)
        local l = tonumber(ctx.output:match("^(%S+)")) or 0
        return { text = ("%.2f"):format(l), level = math.min(100, l * 25), alert = l > 4 }
      end },
  },
  wibar = { right = { "mpd", "load", "tray", "clock" } },
  gutter_sections = { "taglist", "load", "sys", "player" },
  ```
- <a id="minimap"></a>`minimap` — `{ labels = {}, rows = 2, cols = 3, marks = true, line_names = "off" }`: the gutter's minimap cells.
  `rows` (whole number, 1 or more): a line's cells wrap to this many rows of `cols`; a longer line
  fills all but the last slot and ends in a `+n` cell (the portrait bottom bar always keeps one
  row). `rows = 1` is a single row. `cols` (whole number, 1 to 8): cells a row, 3 by default; the
  gutter's width follows it (never under the density's sidebar width), so `cols = 5` widens the bar and
  `cols = 2` narrows it. `marks`: a client's letter mark (`m{a-z}`) shows as a
  solid `task-mark` badge on the top-right corner of its cell (its first letter when it has several); `false` hides them.
  A one-character label or a class initial alone is set larger than a two-column label.
  `labels`: label rules, so windows of one app read apart. Each rule is `{ class = ..., name = ..., label = ... }`; the first match wins.
  `class` matches the window class exactly, case-insensitive; `name` (optional) is a Lua pattern on
  the window title; `label` is 1-2 display columns (`HA`, or one wide character such as `将`; `将棋`
  is rejected). A labelled cell shows the label with the class initial small under it; any other
  cell shows the class initial alone. Windows that already differ by class (`firefox --class HA`,
  Chromium `--app`) need no rule.
  ```lua
  minimap = { labels = {
    { class = "firefox", name = "Home Assistant", label = "HA" },
    { class = "firefox", name = "GitHub",         label = "GH" },
  } }
  ```
  A retitle repaints a cell only when its label changes. MCP's widget tree reads the labels and
  initials, never the titles.
  A rule may also be a `function(ctx)` (#652), asked in its place in the list: return a label (cut to 2
  display columns) or `nil` to go on to the next rule, then the class initial. `ctx.client` is the window. It
  is asked again when the window's title or class changes. One that raises counts as `nil` (vimado's label), is
  logged with your file and line and toasted once per session (ADR 0029).
  ```lua
  minimap = { labels = {
    function(ctx) return (ctx.client.name or ""):match("^%[(%u%u)%]") end, -- "[PR] fix ..." -> PR
    { class = "firefox", name = "GitHub", label = "GH" },
  } }
  ```
  A rule `{ program = "nvim", label = "nv" }` (no `class` or `name`) labels a `terminal` running that
  program; see `terminal_names` under [Core](#core). Your class, name and function rules still come first.
  `marks` may also be a `function(ctx)` (#652): `ctx.client` is the window, `ctx.mark` vimado's letter (or
  `nil`); return a letter (its first character shows), `false` for none, or `nil` for vimado's. It is asked
  when the window's marks, urgency or the minimap's words change. One that raises shows vimado's letter, toasted
  once as above.
  `line_names` (`"off"` | `"named"`, default `"off"`): with `"named"`, a line you named (`t r`) shows
  its name under its number, cut to 3 display columns (a wide character counts 2: `漫画` shows `漫`)
  with no ellipsis; the length follows `cols`: each cell a row above 3 adds the columns that fit its width
  (`cols = 5` shows about 9), fewer cells keep 3, in 8px type. Unnamed lines keep the bare number, even with a class title, and a
  closed fold shows its range only. Hovering a line's number always shows the whole `2 web` label in
  a tip (a fold lists its lines; an empty unnamed line has none), whatever this knob says.
  MCP's widget tree reads the shown name.
- <a id="reload_on_save"></a>`reload_on_save` (default `false`) — restart awesome when the user config file (`$VIMADO_CONFIG`,
  else `~/.config/vimado/config.lua`), or a [config module](#config-modules) it required, is saved,
  about 0.3 s after the last write. vimado first loads and
  validates it as a restart would: a file that doesn't load or validate shows a toast with the error and
  the session keeps running on the old config. Saving the same bytes, or deleting the file, restarts
  nothing. It watches the file's directory (and a symlink target's), so editors that save by renaming a
  temp file over it work. The document (lines, marks, jumplist) survives the restart (#225).
- <a id="autostart"></a>`autostart` (default `{}`) — your own commands, run once per session (#458). Each entry is a shell string or
  an argv list; a command with arguments as an argv needs its own braces:
  ```lua
  autostart = { "/usr/lib/pam_kwallet_init", { "nextcloud", "--background" }, "sleep 5 && syncthing-gtk" }
  ```
  They run in awesome's environment when vimado first starts, not on a restart (`ZR`), so an entry you add
  runs at the next login. A marker in `$XDG_RUNTIME_DIR/vimado/` tells the two apart; without a runtime dir
  vimado warns and runs none. A program that isn't found shows a toast and the others still run (a shell
  string's own errors go to awesome's stderr). vimado doesn't stop them on quit: apps end with the display,
  but run a daemon as a `.desktop` entry or a systemd unit instead. XDG autostart entries need no knob:
  [INSTALL.md](../INSTALL.md#autostart). A nested session with `VIMADO_SESSION=0` runs none.
- <a id="init"></a>`init` (default `{}`) — your startup code (#649): a list of functions, each called as `fn(ctx)` once vimado's
  setup is done, on every start including a restart (unlike `autostart`). Subscriptions (`api.on`), timers and
  widgets go here, never in a module's body: vimado loads your config again on every save to check it. A function
  that raises is logged and toasted once; the others still run. See [API.md](API.md#init).
- `osk.cmd` (unset by default) — an external on-screen keyboard instead of vimado's own (#466, ADR 0026; vimado's:
  [On-screen keyboard](#on-screen-keyboard)). `osk.cmd` is a
  program name or an argv list (a string with spaces is refused: use the list):
  ```lua
  osk = { cmd = "onboard" },                              -- X11
  osk = { cmd = { "wvkbd-mobintl", "-L", "300" } },       -- Wayland
  ```
  With `cmd` set vimado draws no keyboard, so there is no vimado row (`mod`, `Esc`, normal mode, palette, launcher):
  the modal layer is not reachable by touch alone. The program starts at the first show and vimado stops it on
  quit. Themed from the tokens of your `theme`:
  - **Onboard**: `onboard/vimado-<theme>.{theme,colors}` are copied to `$XDG_DATA_HOME/onboard/themes/` (a file
    without vimado's marker line is kept) and `org.onboard theme` is set through `gsettings`. Shown and hidden
    through Onboard's D-Bus interface; if that fails, vimado stops and starts it again. Its label font is yours.
  - **wvkbd**: vimado appends `--bg --fg --fg-sp --text --text-sp --press --press-sp --text-press --text-press-sp` and `--fn` (the chrome's mono font);
    a flag you pass yourself is kept. Shown by `SIGUSR2`, hidden by `SIGUSR1`.
  - Any other program is started and stopped, not themed.
  `Zk`, the palette's `osk` row and the bar's keyboard button show and hide it (`osk.enabled = false` drops
  them). Not yet run against a real Onboard or wvkbd. wvkbd 0.21 does not settle on somewm: it sizes itself from a
  probe surface somewm configures a frame later, so it remaps its surface forever (#467); vimado's own keyboard types there.
- <a id="keyhint"></a>`keyhint` (default `false`) — the key hints (#220):
  - `true` (or `{ show = "always" }`): a bottom-centre strip of five key hints (read from the keymap)
    while no client has focus. While a modal mode holds, it shows that mode's labelled keys (or the
    open sub-state's) instead, focus or not: every one, wrapped into rows, ending in `esc` and `? help`.
  - `{ show = "timeout", timeout = 600 }`: a panel of every labelled key of the mode or sub-state, in
    columns, shown when no key follows within `timeout` ms of entering it (which-key style). The
    default for a table.
  - `{ show = "key", key = "F1" }`: the same panel, toggled by `key` in any mode. The key is kept by every
    mode, so it must type nothing: an F-key (`"F1"`, `"Shift+F2"`) or Control / Mod1 / Mod4 + a keysym
    as the keytables write it (`"Mod4+h"`), not `Escape` or `?`. A key some mode binds (`"Control+w"`)
    is refused with a warning in the log, and the panel then has no key.

  - `{ show = "palette", timeout = 600 }` (opt-in, #511): the same `?` palette, opened for you. A mode or sub-state
    that holds with no key for `timeout` ms opens the command line on its keys: type to filter by label, Enter
    runs the key in the mode, Escape closes the palette and returns to the mode. Any key typed restarts the wait.
    The strip stays up; a mode with no labelled key to run (the query's own normal mode) never opens it.

  The table forms default to `timeout = 600` and `key = "F1"`. `?` in any mode opens the palette on
  that mode's keys, whatever `keyhint` says; the palette's `modes` section lists every mode's keys.
  The hints take taps (#465): a mode's strip or panel item feeds its key to the mode (a pattern such as
  `0-9` or `{c}` doesn't), an idle strip item runs its global. The bar's mode chip is a tap target too:
  it enters normal mode, and in a mode it is `esc`. At `touch` / `tv` density the bar also has a palette
  button (`cmd` in manga).
- <a id="palette"></a>`palette` — `{ lua = true, shell = true, launcher_run = false, view = { launcher = "grid" } }`: `lua`: the command palette's `lua <chunk>` and `= <expr>` queries (Neovim's
  `:lua` and `:=`; `lua =<expr>` too) run Lua inside awesome, like vanilla's `mod+x` prompt. `=`
  shows what the expression returns; `lua` shows only returned values. Results and errors toast.
  `false` makes them plain query text. No MCP tool reaches it, and `vimado_restart` can't overlay it.
  `shell` (#709): the `!<command>` and `term <command>` queries (vim's `:!` and `:term`; see
  [KEYBINDINGS](KEYBINDINGS.md#popups)) run a shell line by `sh -c`, toasting its output, or
  in a new `terminal` after the cursor's word; `false` makes them plain query text.
  `launcher_run` (default off): `enter` in the launcher (`mod+r`) on text that matches no app or
  window runs the text by `sh -c`, as awesome's own `mod+r` prompt did; the window is placed like a pick's.
  `view` (#510): how a pick list shows its matches, `"list"` (rows) or `"grid"` (cells, row-major in rank order,
  the card widened to up to 8 columns). One string for every pick list, or a table by source: `launcher` (`mod+r`),
  `dmenu` (`vimado-dmenu`), `media` (the media mode's library). The table merges over the default: a source
  left out keeps its default (the launcher a grid, dmenu and media a list); `view = "list"` turns the grid off everywhere. `C-t` toggles the open
  list; in a grid `Up` / `Down` move by row (`Left` / `Right` still edit the query), in the query's normal mode
  (`C-f`) `h` `j` `k` `l` and the arrows move by cell, `C-n` / `C-p`
  walk in rank order. The command palette itself and `/` stay lists.
- <a id="wibar"></a>`wibar` — `{ tasklist_min = 2, clock_format = "%d %b %H:%M", focus_edge = true, left = {...}, center = {...}, right = {...} }`: `focus_edge`: with two or more screens, the
  focused screen's bar (the focused client's, else the mouse's) carries an edge in the active ink (nahui the top gradient, manga a 2px
  rule along the bottom) and the other bars lose their marks (nahui text dims, manga tag numerals go plain); `false` leaves every bar
  alike; one screen never changes. `clock_format` is the strftime string of the manga bar clock's
  text after the weekday chip (shown upper-case; non-empty); `tasklist_min`: with `titlebars_on_tiled = true`, the manga bar hides the tasklist while the viewed tags hold fewer clients (a
  lone entry repeats the titlebar; a minimized client keeps it); `0` always shows it. Bar tabs always show.

  <a id="wibar-slots"></a>`left`, `center`, `right` (#650): the bar's cells in order, one list each, for both skins
  (defaults below reproduce the stock bars). Built-in ids: `launcher`, `aux` (manga's gutter toggle), `taglist`,
  `layout`, `mode`, `reg`, `hint` (nahui's `Mod+r launcher`; it shortens to `Mod+r`, then hides, while the bar tabs want its room; leave it out to never show it), `tasks` (the bar tabs, see `titlebars_on_tiled`; the old look: manga's tasklist, nahui's focused title),
  `ctls` (the focused client's □ ×; empty with bar tabs, whose focus tab carries them), `sys` (nahui's monitoring cells), `tray`, `palette`, `osk`, `kbd`, `agent`,
  `ai`, `clock`; an id the active skin has no cell for draws nothing there (per-skin looks:
  [THEMES.md](THEMES.md#the-top-bar-per-skin)). Each id at most once across the three lists; `tasks` only in
  `center`, where it takes the free width: center cells before it sit to its left, those after to its right
  (without `tasks` the center cells pack from the left of the middle). A list replaces its default whole, so
  `wibar = { right = { "tray", "clock" } }` drops the right side's other cells and keeps `left` and `center`;
  `center = {}` empties the middle. An unknown id or a repeat refuses the config file (toasted, as any bad knob).
  ```lua
  wibar = {
    left   = { "launcher", "aux", "taglist", "layout", "mode", "reg" },
    center = { "hint", "tasks", "ctls" },
    right  = { "sys", "tray", "palette", "osk", "kbd", "agent", "ai", "clock" },
  }
  ```
  Your own cell is a `function(ctx)` returning a widget (an [`api.draw`](API.md#apidraw) canvas, row or label, so
  it can follow the skin), or `nil` for none. vimado calls it once per screen when it builds that screen's bar and
  never undoes what it did: subscribe once in an `init` function, not in the builder. A builder that raises or
  returns something other than a widget leaves its slot empty; the error is logged with your file and line and
  toasted once per session (ADR 0029).
  - `ctx.screen`: the screen. `ctx.skin`: `"manga"` | `"nahui"`. `ctx.side`: `"left"` | `"center"` | `"right"`.
    `ctx.size`: the bar's height in px.
  ```lua
  -- ~/.config/vimado/mine/bar.lua
  local api = require("vimado.api")
  local M = {}
  function M.load(ctx)
    local lbl = api.draw.label{ font = ctx.skin == "manga" and "monospace 9" or "sans 9" }
    return api.draw.canvas{
      size = function() return 48, ctx.size end,
      paint = function(_, cr, w, h, pctx)
        cr:set_source(require("gears").color(api.ink.current().color))
        lbl:draw(cr, pctx, "load", 0, 0, w, h)
      end,
    }
  end
  return M
  -- config.lua: wibar = { right = { "tray", require("mine.bar").load, "clock" } }
  ```
- <a id="tasklist"></a>`tasklist` — `{ max_chars = 12 }` (whole number, at least 2): the manga bar's tasks other than the focused one show the window
  name (or the class without one) cut to `max_chars` characters, the last an ellipsis. The focused task shows only the class,
  since its titlebar has the title. A crowded line shrinks tasks to a minimum width, then folds the rest into a `+n` task
  (click it to focus the next folded client).
- <a id="titlebar"></a>`titlebar` — `{ foot = false, props = { "master", "floating", "docked", "sticky", "ontop", "maximized", "fullscreen", "frozen",
  "marked", "scratch", "agent" } }`: a client has one titlebar, with its property glyphs on the left and its title
  centred. `props` picks the glyphs that may show (each id at most once; `{}` = none); they always draw in this order,
  whatever the list's. `foot = true` adds a second bar under each client with its class, the layout and the glyphs,
  which then leave the top one (#522); it costs a second repaint per client, on every layout switch too.
- <a id="client_actions"></a>`client_actions` — `{ "floating", "sticky", "ontop", "maximized", "line", "freeze", "mark", "client_mode", "close" }`:
  what a middle-click on a tasklist task or a gutter minimap cell lists for that client, in this order, in the command
  palette's pick list (type to filter, `enter` runs). Toggles show their state (`on` / `off`); `freeze` reads `thaw` on a
  frozen client; `line` opens a second list of the other lines and a new one; `client_mode` focuses the client and enters
  client mode (only with `modal`). Any subset in any order, each id once; `false` turns the middle-click off. `close` is
  last so the first row, which `enter` runs at once, is never destructive: keep it off the top.
- <a id="battery"></a>`battery` — `{ low = 15, critical = 5 }` (`critical` must not exceed `low`): percent left, while discharging, at which the `bat`
  cell (side bar in manga, the bar in nahui) turns to the alert colour and a toast shows, once
  per crossing; critical stays up until dismissed. Read from `/sys/class/power_supply` every
  60 s; a machine without a battery gets no cell. The action at critical is
  `power.critical_action`.
- <a id="fold"></a>`fold` — `{ cpu = true, mem = true, gpu = true, net = true, vol = true, bat = true }`: which monitoring
  widgets start folded (#326). A folded widget shows one lower-case letter and its value (`c 47`, two to a
  row in the side gutter, one run on the nahui bar) and polls 3x less often; alerts colour the value only.
  The group's toggle (`▾` in the gutter, `›` on the bar) or `Zf` (`mod+shift+z f`) opens every widget
  (full label, nahui's sparkline) and folds them back; the open flag survives `awesome.restart()`.
  `false` keeps that widget open; all `false` drops the toggle.
- <a id="zen"></a>`zen` — `{ on = false, scope = "global", titlebar = "top", size = 14 }`: zen mode (#331), toggled with `Zz`
  (`mod+shift+z z`). The wibar, the gutter, the idle keyhint strip and the wallpaper's corner stamp hide and the
  clients take the room; each client keeps one slim strip with its title on the titlebar colours (no controls, no
  glyphs, no foot). A hover on the 2px strip along a hidden bar's screen edge, or any modal mode (whatever `modal.reveal` says),
  lays the bars back over the clients until the pointer leaves them or the mode ends. Notifications and OSDs still
  show. `on` starts in zen; `scope` is `"global"` (one flag, every screen) or `"line"` (each line remembers its own,
  new lines start at `on`, and switching lines applies it); `titlebar` puts the strip at the `"top"` or `"bottom"`;
  `size` is its height in px (4 to 64, scaled with density and DPI). The flags survive `awesome.restart()`.
- <a id="dock"></a>`dock` — `{ size = 1/3, snap = false }`: client mode's dock (#646, ADR 0028): `z p` then `h` / `j` / `k` / `l` (`mod+z p h` ...)
  floats the client flush to the left / bottom / top / right edge of the screen and gives that strip up as a strut,
  so the layout tiles the rest like a manga panel; the same key or `z p p` undocks. `size` is the fraction of the
  workarea (0.05 to 0.95) a tiled client takes; a floating one keeps its size. `H` `L` / `K` `J` resize a dock at its
  edge. It stays a floating word on its line: another line, a cut or minimize give the strip back. Two docks on an
  edge sit side by side, the older at the edge. It survives `awesome.restart()`. `snap = true` (opt-in) also docks a
  floating client the mouse drops within 8 px (awful's `awful.mouse.snap.default_distance`, the distance its own edge
  snap uses) of an edge of the workarea or the screen; off, a drop docks nothing. A dock the mouse drops farther than that from its own edge is
  undocked (its strip comes back), whatever `snap` says (#669). Never `c.dockable`: its strut
  ignores the gutter.
- <a id="docs"></a>`docs` — `{ viewer = nil }`: how vimado opens its own docs (#509), in the `terminal`. The palette's
  `help [doc [section]]` lists README, INSTALL, CONFIG, CUSTOMIZING, API, KEYBINDINGS, THEMES, mcp and MIGRATING
  from the checkout; `Zh` (`mod+shift+z h`) opens the README. `viewer` is any pager or markdown viewer,
  e.g. `"glow -p"`; the file's path is appended, or goes where `%s` stands (`"mdcat %s"`); no shell runs, so a pipe needs a script of your own. Unset: `$PAGER`, else
  `less -R`. A section (`help customizing scratch`) opens a `less` viewer at the shortest heading holding
  those words; other viewers open the top.
- Lid, power and sleep keys stay with logind (`HandleLidSwitch`, `HandlePowerKey`,
  `HandleSuspendKey` in `logind.conf`); vimado binds none of them. If you add a power daemon
  (xfce4-power-manager), leave its lid handling off or tell logind to ignore the lid, or both act.
- Keyboard layouts are X's, not vimado's: load them with `setxkbmap -layout us,es` (in
  `~/.xprofile`) or the X config. With more than one loaded the bar shows the active one before
  the clock; click it or press `Zi` (`mod+shift+z i`) for the next.

## TUI first

The terminal is vimado's normal window; a session of only kittys is the wanted case, and a GUI client
is the exception to make work ([ADR 0031](https://github.com/vimado/vimado/blob/docs/adr/0031-tui-first.md),
epic #714). The knobs and keys that serve it, each described under [Core](#core):

| to | knob (default) | key |
|----|----------------|-----|
| pick the terminal | `terminal` (`"kitty"`), `terminals` in `insets` for the other classes | `mod+enter`, `s t` ([launch substate](KEYBINDINGS.md#launch-substate)) |
| run a shell line, or a program in a new terminal | `palette.shell` (`true`) | `mod+:` then `!cmd` or `term cmd`; `tab` completes from `$PATH` and the history ([popups](KEYBINDINGS.md#popups)) |
| run unmatched launcher text as a command | `palette.launcher_run` (`false`) | `enter` in the launcher (`mod+r`) |
| name a terminal, and a line of terminals, by its program | `terminal_names` (`true`), `{ program, label }` rules in `minimap.labels` | none: the minimap, bar tabs and chips, the palette's windows list, an unnamed line's title (`1 nvim`) |
| open a terminal where the focused one is | `terminal_cwd` (`true`) | `mod+enter`, `s t`, `term cmd` |
| set GUI clients off from terminals | `insets` (on, `false` turns it off) | none |

Everything is on by default except `launcher_run`, and each turns off alone. Another `terminal` than
kitty keeps working: what it cannot report (a title that names the program, a shell's working
directory) degrades to the class and to `$HOME`, never breaks.

## Lines
Lines (tags) are dynamic and unnamed
([ADR 0015](https://github.com/vimado/vimado/blob/docs/adr/0015-dynamic-unnamed-lines.md)):
a screen starts with one and grows as you open lines; a line goes when its last client leaves.
Keys: [KEYBINDINGS](KEYBINDINGS.md#global-keys).
- <a id="max_lines"></a>`max_lines = 20` — lines per screen, 1..100; only a guard against runaway growth: past it a new
  line is refused with a toast.
- A new line takes `scroll`, on a portrait screen too (read when the line is made). The
  layout names are awesome's: `scroll, tile, tileleft, tilebottom, fair, fairh, bsp, spiral, dwindle, max`
  (`fair` is side-by-side columns, `fairh` is `fair.horizontal` rows, `dwindle` is
  `spiral.dwindle`; `bsp` and `scroll` are vimado's own, see [BSP](#bsp) and [Scroll layout](#scroll-layout)).
  `mod+space` cycles them in that order (plus `fullscreen` and `floating`) and shows a switcher popup
  while `mod` is held. The bar's layout cell shows manga's labels: `tile` reads `MASTER`, `max` reads
  `MONO`. Layout and master width stay per line.
- A line is labelled by its number and its master's class (`2 firefox`); `:rename <name>` in the
  palette names it, a bare `:rename` clears the name.
- Lines fold (#231): `t z f{motion}` folds the lines it covers, closed; a closed fold is one line to
  `j` / `k`, `dd` and the bars (the gutter shows its range, `3›6` (nahui `›3-6`), every window in it, and a folded page edge (manga) or band (nahui), #371). Viewing a line
  inside it opens it. The palette's `g/pat/fold` folds the lines a pattern matches. The monitoring
  widgets' `fold` knob is another thing.
- A restart (`ZR`) keeps the lines: their order, names, layouts, master width and count, folds,
  the viewed lines and which clients are on each, in `$XDG_RUNTIME_DIR/vimado/document-<display>.json`
  (0600, read once and deleted; only the restarted awesome reads it). The order of clients within a
  line isn't kept, so a line's master (and label) can change. A quit or a new login starts again on
  one line, and so does a session without `XDG_RUNTIME_DIR` (it warns).
- <a id="global_ink"></a>`global_ink` (default `"red"`), one of `red, green, yellow, blue, magenta, cyan, white,
  black`: the ink of every line not given its own. Lines in one ink are a paragraph (#229): `t p`
  splits one off in a fresh ink, `t a{ink}` inks it ([KEYBINDINGS](KEYBINDINGS.md#tag-leader)); a
  restart keeps the inks, and a live `global_ink` change recolours the lines still on it.
- <a id="line_rules"></a>`line_rules = {}` — route a new client to a named line (#228). An ordered list; the first rule
  that matches wins:

  ```lua
  line_rules = {
    { class = { "kitty", "Alacritty" }, line = "dev" },
    { instance = "jupyter", line = "ml", pinned = true },
    { class = "firefox", role = "browser", line = "web", follow = true },
  },
  ```

  `class` and `instance` (`WM_CLASS`, as `xprop` prints it) are a string or a list, matched exactly
  ignoring case; `role` (`WM_WINDOW_ROLE`) matches exactly. A rule sets at least one of them, and a
  client must match every one it sets. `line` is the line's name: the client goes to the first line
  of its screen with that name, and a missing one is made, keeping the rules' order (below the last
  line an earlier rule names, else above the first a later rule names, else at the end). A rule line
  is an ordinary named line: labelled `2 dev`, renamed by `:rename` (then the next match makes a new
  `dev`), and gone once empty unless the rule sets `pinned = true` (as `t v` pins). The view stays
  where it is unless the rule sets `follow = true`. Rules apply when a client maps, not at a restart
  (that keeps each client's line) or to scratchpads, transients and sticky clients; an insert key
  (`o`, `O`, `a`...) places its own launch where you asked.
- **Retired** (ADR 0015): `tags`, `app_tags` and `tag_inks`. A config that still sets them loads;
  they are ignored and a notification names them. Per-line inks are paragraphs now (#229);
  per-tag wallpapers are gone. To migrate `app_tags`, name the line each app had:
  `tags = { { name = "dev" }, { name = "web" } }, app_tags = { kitty = 1, firefox = 2 }` becomes
  `line_rules = { { class = "kitty", line = "dev" }, { class = "firefox", line = "web" } }`
  (app_tags' keys were classes with the first letter capitalized; rules ignore case).
- <a id="client_rules"></a>`client_rules = {}` — user window rules appended to vimado's own (#639). An ordered list of
  `{ rule = {...} | rule_any = {...}, except?, except_any?, properties = {...} }`.

  ```lua
  client_rules = {
    { rule = { class = "Pavucontrol" }, properties = { floating = true, screen = "DP-2" } },
    { rule_any = { class = { "firefox", "Thunderbird" } },
      properties = { titlebars_enabled = false } },
    { rule = { class = "mpv" }, properties = { floating = true, placement = "centered" } },
  },
  ```

  Matchers are `class`, `instance`, `name`, `role` and `type`; each is a string or a list of
  strings, matched exactly (AwesomeWM matches case-insensitively). Use `rule` when every matcher
  must match, `rule_any` when any matcher in it matches, and `except` / `except_any` to exclude.
  Properties are data-only: booleans, numbers, strings, plus `screen` as a screen index (number)
  or RandR output name (string), and `placement` as an argument-free placement name:
  `"centered"`, `"center_vertical"`, `"center_horizontal"`, `"no_offscreen"`, `"no_overlap"`,
  `"under_mouse"`, `"next_to_mouse"`, `"maximize"` or `"closest_corner"`.  `screen` is resolved
  when a client is managed, so unplugging or re-arranging outputs does not use a stale screen.
  Unknown rule fields, matchers or property keys are refused with a toast.

  `client_rules` sets client properties; use `line_rules` above to route a client to a line.
  For what it refuses (a `callback`, function-valued or arbitrary properties, `awful.placement`
  functions, `keys`, `buttons`), use `rules`.
- <a id="rules"></a>`rules = {}` — raw awful rules (#657), appended after vimado's own and `client_rules`, so a later
  rule wins a property. **Unvalidated:** only the shape is checked (a list of tables with `rule`,
  `rule_any`, `except`, `except_any`, `properties`, `callback`); matchers and property names go
  to awesome as written. Prefer `client_rules` for plain properties: it checks every name and
  value at load and survives awesome git / somewm, where raw properties may differ.
  ```lua
  rules = {
    { rule = { class = "mpv" }, callback = function(c) c:move_to_tag(c.screen.tags[3]) end },
    { rule = { class = "Gimp" }, properties = { floating = true, placement = awful.placement.centered } },
  },
  ```
  `awful` and `ruled` come from `require`, as in any config. Every function in a rule runs
  guarded: one that raises is skipped, the traceback goes to stderr (and the MCP log), and the
  first error per rule toasts its knob path and `file:line`. The rest of the rules go on. Loading
  the config must stay free of side effects: build nothing at the top level, only inside
  the functions. An endless loop in a callback still freezes awesome.

## Wallpaper modes
- <a id="wallpaper_mode"></a>`wallpaper_mode` — the screen default:
  - `"pattern"` (default) — Cairo paper noise + halftone, no image.
  - `"panel"` — the image framed as one manga koma on the desk, captioned `fig. NN · desk`
    (NN: the viewed line).
  - `"full"` — the image full bleed under the bars; the SFX word turns paper-on-ink.
- <a id="wallpaper_images"></a>`wallpaper_images` — image per mode: `{ panel = ..., full = ... }`. Defaults are the bundled
  `wallpapers/cat-warrior.svg` and `wallpapers/city.svg`. Relative paths resolve against this
  checkout, `~/` against `$HOME`; any format gdk-pixbuf reads (PNG, JPEG, SVG, WebP...).
  An image that doesn't load falls back to `pattern` with a warning in awesome's log.
  An entry may also rotate images (#289): a directory path, or
  `{ dir = "~/walls", portrait = "~/walls-portrait", interval = 60, order = "random", recursive = false }`.
  `portrait` (optional) serves screens taller than wide and is picked again on a resize;
  `interval` is whole seconds, at least 5 (default 60); `order` is `"random"` (default, never the
  same image twice in a row) or `"name"`. Each screen keeps its own timer and re-lists the
  directory on every tick, so new files join without a restart; hidden files and non-images are
  skipped. Only the top level is listed unless `recursive = true` (table form only), which also
  searches subfolders, symlinked ones included, and skips hidden ones; leave it off for a large
  tree such as `~/Pictures`, which would be walked on every tick. `Zw` shows the next image now. `wallpaper_ink_print` applies to each image.
- <a id="wallpaper_ink_print"></a>`wallpaper_ink_print` — `true` (default) prints the image in ink: grayscale + contrast.
- **nahui** themes draw none of the manga desk: `pattern` shows the theme's own picture
  (`wallpapers/nahui-midnight.svg`, `nahui-paper.svg`); `panel` and `full` show your
  `wallpaper_images` entry full bleed in its own colours, and the theme's picture while you set none
  (the bundled manga art is never used). An image that doesn't load warns once and shows the theme's. A 4% grain goes on top; there is no SFX, screentone, frame,
  registration mark or margin note, and an empty tag reads "Nothing here yet."

## Wallpaper SFX
- `wallpaper_sfx` — default `"ZAWA ZAWA"`; any word; `wallpaper_sfx_jp` has the kana of some (`"ZAWA ZAWA"`, `"KATA KATA"`,
  `"KIRA KIRA"`, `"DOON"`, `"SHIIN"`). Add your own `word = "かな"` pairs.

## Flavor toggles
- <a id="show_registration"></a>`show_registration`, `show_margin_notes` (default `false`): manga's print-page registration marks in the
  screen corners and the page mark in the top-right margin.
- <a id="show_toast"></a>`show_toast` (default `true`): the "ink loaded" toast at startup.
- <a id="titlebars_on_tiled"></a>`titlebars_on_tiled` (default `false`): bar tabs (#701). Tiled clients have no titlebar; the
  bar's middle is a row of tabs, one per client on the viewed lines in line order. The focused
  client's tab takes the rest of the bar (at least 40%) as its inlaid titlebar: app glyph,
  property glyphs, `app · title`, mark bubble, then `– □ ×` (minimize, maximize, close). The
  others are chips: glyph, name cut to `tasklist.max_chars`, a `×` on hover (always at `touch` /
  `tv`); past the bar they shrink to 56px, then go glyph-only from the tail (glyph and minimap
  label, the name in a tooltip), then fold into `+n`, whose click opens a drop list of the
  folded clients. A click on a chip focuses it, a click on
  the focused tab does nothing; long press or middle-click opens the client actions. Floating
  clients keep their titlebar (their drag handle); in zen tiled clients get the zen strip.
  `true` brings back the titlebars on tiled clients, the old tasklist (nahui: the focused
  title) and the `ctls` cell; `wibar.tasklist_min` applies to that look only. Clients that
  request no titlebar (Motif hints, e.g. frameless Electron apps) never get a titlebar.
- <a id="insets"></a>`insets` (default `{ terminals = { "Alacritty", "foot", "org.wezfurlong.wezterm", "XTerm", "st" } }`):
  GUI clients as insets in a terminal page (#712, ADR 0031). Every client whose class is not a
  terminal gets a 5px tone mat round it (manga: screentone dots; nahui: a 135° hatch, in the line's
  ink on focus), a 1px keyline on its edge, a hairline border unfocused (its own width on focus);
  its bar chip and minimap cell are toned the same way. Tiled and floating clients both; fullscreen
  and maximized ones drop the mat, scratchpads never get it; a terminal's dialogs and transients
  count as GUI. `terminals` lists the terminal classes (case-insensitive; the `terminal` knob's
  program is always one); a list here replaces the default, `true` keeps it. `false` turns insets off. Restarts.
- <a id="layers"></a>`layers` (default `true`): floating clients lifted, sticky ones pinned (#733). A floating client
  sits on an offset (manga: a hard ink offset, 4px, 6px ontop; nahui: a hairline echo 3px behind,
  a second at 6px ontop) with a rule under its title; a sticky one gets a folded top-right corner
  (a 9px band on top when it has no titlebar) and its bar chip shows the sticky glyph after the
  floating one. Its border is drawn with the frame. A lifted client's minimap cell is raised the
  same way, at its mod+j place (#735). Fullscreen and maximized clients drop both;
  docked clients and scratchpads are never lifted. `false` turns layers off. Restarts.
- <a id="warn_notify_owner"></a>`warn_notify_owner` (default `true`) — at startup vimado checks who owns the notification D-Bus
  name and, if it isn't vimado, logs a warning and shows a toast naming the daemon (docs/ASSETS.md
  "Notifications"). `false` keeps a deliberate dunst/mako setup quiet; the check still runs.

## Notifications

`notifications` (#654) holds per-app rules and a toast template per skin. Both apply on awesome 4.3 and
somewm alike, to every toast: an app's over D-Bus (`notify-send`) and vimado's own.

```lua
local api = require("vimado.api")
return {
  notifications = {
    rules = {
      { app = "Slack", preset = "low", ink = "blue", timeout = 5 },
      { title = "^Build failed", preset = "critical" },
      { app = "Spotify", ignore = true },
    },
    template = { manga = require("mine.toast").draw },
  },
}
```

**Rules** are a list; the first rule all of whose matchers hold wins, the rest are not looked at.

| Field | Kind | Meaning |
|---|---|---|
| `app` | matcher | the sender's app name, exactly (`notify-send -a`); vimado's own toasts have none, so only a rule without `app` reaches them |
| `title` | matcher | a Lua pattern searched in the title (`"^Build failed"`) |
| `urgency` | matcher | `"low"`, `"normal"` or `"critical"` (the D-Bus hint; `normal` when unset) |
| `preset` | sets | the look and default timeout of that urgency: `"low"`, `"normal"`, `"critical"` (critical stays until clicked) |
| `ink` | sets | one of the 8 inks (`global_ink`'s names): the toast's accent (dot, ✦, critical frame; nahui's edge and tile) |
| `timeout` | sets | seconds on screen, `0` stays; over the sender's own and the preset's (a rule's `preset` alone brings the preset's) |
| `ignore` | sets | `true` drops the toast: never shown, the sender still gets an id |

A rule without matchers matches every toast. The settings check refuses an unknown field, a wrong type, a
broken pattern, an unknown urgency, preset or ink, a negative timeout (the whole file, as any bad knob).

**Templates** draw the toast yourself: `template = { manga = fn, nahui = fn }`, used under that skin only.
vimado calls `fn(ctx)` for every toast; return a widget (an [`api.draw`](API.md#apidraw) canvas or row) to
show it in place of vimado's, or `nil` to keep vimado's for that toast. The widget is laid out at
`ctx.look.width` px wide and as tall as it asks; a click on it closes the toast. A template that raises is
logged with your file and line, toasted once per session, and that toast falls back to vimado's own (ADR 0029).

- `ctx.look`: the colours vimado would use, after the rules. `skin` (`"manga"` | `"nahui"`), `accent` (the
  ink), `bg`, `fg`, `edge` (the frame), `critical` (boolean), `width` (px).
- `ctx.notification`: what it says. `app` (`"awesome"` for vimado's own), `title`, `message` (may hold Pango
  markup), `icon` (a cairo surface or `nil`), `urgency` (`"low"` | `"normal"` | `"critical"`), `actions` (a list
  of `{ name, run }`; `run()` invokes it).

```lua
-- ~/.config/vimado/mine/toast.lua
local api = require("vimado.api")
local M = {}
local lbl = api.draw.label{ font = "monospace 10" }
function M.draw(ctx)
  local n = ctx.notification
  if n.app ~= "Slack" then return nil end   -- vimado's toast for the others
  return api.draw.canvas{
    size = function(w) return w, 32 end,
    paint = function(_, cr, w, h, pctx)
      cr:set_source(require("gears").color(ctx.look.accent)); cr:paint()
      cr:set_source(require("gears").color(ctx.look.bg))
      lbl:draw(cr, pctx, n.title or "", 8, 0, w - 16, h)
    end,
  }
end
return M
```

## vimado AI
- `ai` — `false` (default), `true`, or vimado AI's options table (`{ ollama = { model = "…" } }`).
  Needs a local Ollama; `mod+g` toggles the chat. All options: [ai.md](ai.md).

## MCP
- `mcp` — `false` (default), `true` (tiers `read` + `act`) or `{ allow = { ... } }` listing tiers
  (`read`, `act`, `private`, `screen`, `danger`, and `dev`, served only in a nested session) and/or tool names. Lets an agent drive the session over
  `bin/vimado-mcp`: [mcp.md](mcp.md).

## dmenu
- `dmenu` — `true` (default) or `false`. Serves `$XDG_RUNTIME_DIR/vimado/dmenu-<display>.sock`, through which
  `bin/vimado-dmenu` (needs socat) shows its stdin in the palette's pick list and prints the pick:
  `printf 'a\nb\n' | bin/vimado-dmenu -p pick`. Enter prints the row (the typed text when nothing matches,
  Shift+Enter always the text) and exits 0; Escape, or another palette opening, exits 1.
  `-p` prompt, `-l` rows shown (at most 16), `-i` accepted (matching is always case-insensitive); dmenu's
  look flags (`-b -f -fn -m -nb -nf -sb -sf -w`) and unknown ones are ignored with a warning.
  Symlink it as `dmenu` early in `PATH` for passmenu, clipmenu and co. With no vimado on `$DISPLAY`
  (or `dmenu = false`, or no socat) it runs the real `dmenu` with the same flags, else `rofi -dmenu`, else exits 1.

## Keys
Every vimado key is one action in a mode keytable, and a global is `mod` + its normal-mode key
([KEYBINDINGS.md](KEYBINDINGS.md#one-source), ADR 0016).
- `keys` — unset by default. Maps a global's id to another combo, or `false` to unbind it:
  `keys = { ["next layout"] = "mod+F1", ["undo"] = false }`. The id is the description the keybinding
  help (`Zs`) and the palette show (`"view tag 3"`, `"enter media mode"`, `"window keys"` for `mod+w`);
  `mod` stands for `modkey`. A combo is
  modifiers (`Shift`, `Control`, `Mod1`, `Mod3`-`Mod5`) + a keysym, like `modal.key`; only `keys`
  also takes `mod` for `modkey` (`modal.key` names the modifier: `"Mod4+semicolon"`).
  Modifiers match in any case (`mod+shift+c` is `mod+Shift+c`) and take the aliases `ctrl`
  (`Control`), `alt` (`Mod1`) and `super` / `win` (`Mod4`); `alt` and `super` mean `Mod1` / `Mod4`
  whatever `modkey` is. The keysym keeps its case: `mod+J` is not `mod+j`. Key path entries
  (`"Control+w"`) are the keytables' names and take neither.
  This changes the global only: the mode key (`j`) stays. A bad combo skips the user config,
  like any other bad value; an unknown id, or a combo another key holds already, is skipped with a
  warning in awesome's log.
  A combo can also map to a **key path** of normal mode, which binds a global of its own: an action
  inside a sub-state has no global, so this is how it gets one, with or without the modal layer:
  `keys = { ["mod+F1"] = { "Z", "s" }, ["mod+Shift+c"] = { "Control+w", "c" } }`. Key names are the
  keytables' (`"Control+w"` for `^W`, `"Return"`, `"G"`). A path to an action runs it at once; one
  that stops on a prefix (`{ "t", "l" }`) enters normal mode there, and needs the modal layer. A path
  goes on into client and media mode: `{ "z", "y" }` toggles fullscreen and `{ "M", "space" }` plays
  or pauses, at once, without entering the mode. Visual and pointer mode need the mode itself, so
  a path into them (`{ "v", "d" }`) is skipped with a warning. A path is one action: one that binds
  nothing, has a key that does nothing, or has keys after its action is skipped with a warning too.
  A count goes on into the mode (`{ "3", "z", "l" }` moves 3 steps).
  `keys = require("vimado.keys.vanilla")` is a ready-made table that brings back awesome's stock client
  and layout keys ([KEYBINDINGS.md](KEYBINDINGS.md#coming-from-vanilla-awesome)).
  A combo can also map to an **action** of yours, `{ label = ..., run = ... }`:
  `keys = { ["mod+F12"] = { label = "top", run = "kitty -e btop" } }`. `run` is a function, a shell
  command (run with `sh -c`) or an argv list (`{ "playerctl", "next" }`). The label is required: it is
  the global's text in `Zs` and the palette (group `user action`; MCP `send_keys` refuses it: it runs your code). Such a global has no mode key, so the keyhint
  doesn't list it; for that, add the action to `mode_keys` and map a combo to its key path. A combo
  another global holds already keeps it: the action is skipped and listed in a startup toast.
- <a id="mode_keys"></a>`mode_keys` — unset by default. Adds your actions to a mode's keytable (`normal`, `visual`, `media`,
  `client`, `pointer`), in the shape vimado's own keytables use: a key maps to an action
  `{ label, run [, global] }` or to a sub-state `{ label = ..., <key> = ... }`:
  `mode_keys = { normal = { ["\\"] = { label = "mine", w = { label = "work vm", run = function(ctx) ... end } } },
  media = { o = { label = "open with", run = "..." } } }`. They show in the keyhint, the palette and `Zs`
  like vimado's. A function gets `ctx`: `client` (the focused one), `screen`, `count` (`3\w`), `key`,
  `keys`; its return value is ignored. An error in it is caught and toasted (`vimado · keys`). A new key at
  normal mode's root gets its global as vimado's do (`J` is `mod+Shift+j`; `global = false` opts out,
  `global = "mod+F9"` picks another); in media mode `global = "XF86Tools"` binds a system key. Keys can go
  into vimado's sub-states (`Z = { x = { ... } }`). One action, one key (ADR 0016): a key vimado binds
  already, a key a `*` or a pattern takes there (`m{a}`), Escape, `?`, `keyhint.key` and a digit at normal
  mode's root (a count) are skipped, never overridden, and listed in one `vimado · keys` toast at startup;
  the rest still bind. A bad shape (no label, an unknown mode or field) skips the user config, like any
  bad value. With `modal = false` the modes don't run: normal mode's root actions still bind as
  globals and key paths reach the rest; visual and pointer keys are skipped (listed in the toast).
- <a id="modes"></a>`modes` — unset by default. Whole modes of your own (#656): a name maps to a keytable entered from a
  key, with the keyhint, the bar's mode chip and the palette's `modes` section like vimado's own:
  `modes = { music = { label = "music", enter = "mod+y", timeout = 3, keys = { p = { label = "play / pause",
  run = { "mpc", "toggle" } }, n = { label = "next", run = "mpc next" }, q = { label = "quit", run = "true",
  exit = true } } } }`.
  - `enter` (required): a combo (a global, like `modal.key`) or a key path under normal mode
    (`{ "Z", "m" }`, which also gets its `mod+...` global as vimado's keys do).
  - `keys` (required): the actions and sub-states of `mode_keys`: `{ label, run }` with `run` a function
    (`function(ctx)`), a shell command or an argv list. `exit = true` leaves the mode after the action; there is
    no `global` here. Every key runs through the same guard as `keys` actions: an error is caught and toasted.
  - `timeout`: seconds without a key before the mode leaves (unset: it stays until Escape). `label`: the
    word on the bar's chip and in the keyhint (default the name).
  - Escape leaves it (to normal mode), `?` opens its keys in the palette. Its chip takes normal mode's colour.
  - A mode can't be named like vimado's own (`normal`, `visual`, `media`, `client`, `pointer`; add keys to those
    with `mode_keys`). One action, one key (ADR 0016): an `enter` combo or path another binding holds, and a
    key the mode can't take (Escape, `?`, `keyhint.key`), are skipped, never overridden, and listed in the
    startup `vimado · keys` toast; a mode left with no key is not registered. With `modal = false` no user mode runs.

## Launch substate

`s` then a letter (`vimado/launchroles.lua`) starts the default app for a role. A role takes the
first source that gives an app:

| letter | role | from | then |
|--------|------|------|------|
| `t` | terminal | `terminal` | none |
| `f` | files | the default for `inode/directory` | `file_manager` |
| `w` | web | the default for `x-scheme-handler/https` | `$BROWSER` (its first `:` entry) |
| `m` | mail | the default for `x-scheme-handler/mailto` | none |
| `e` | editor | `editor`, in `terminal` | the default for `text/plain` |
| `p` | music | the default for `audio/mpeg` | none |

A default is read from the XDG `mimeapps.list` files (`$XDG_CONFIG_HOME`, `$XDG_CONFIG_DIRS`,
then `applications/` under `$XDG_DATA_HOME` and `$XDG_DATA_DIRS`, each with its
`$XDG_CURRENT_DESKTOP-mimeapps.list` first): Default Applications, then Added Associations minus
Removed Associations, then the installed apps that list the type (`mimeinfo.cache`). Set one with
`xdg-mime default firefox.desktop x-scheme-handler/https`. The desktop ID must be an app the launcher
lists (installed, not `NoDisplay`). vimado reads the files each time normal mode opens, so a change
shows up on the next `s`, without a restart.

### Your own letters

`launch` (unset by default) maps a letter or a role name to an app:

```lua
launch = {
  s = "steam.desktop",              -- a desktop ID: the app the launcher lists
  b = { "blender", "--factory" },   -- an argv list, run as is
  n = "kitty -e nvim ~/notes.md",   -- a string: a shell line, like launcher_cmd
  web = "chromium.desktop",         -- a role name (or its letter, w) replaces its sources
  mail = false,                     -- false drops a letter
}
```

- A key is one character or a role name from the table above. `a A I o O` (the placements) and `?`
  (the mode palette) are taken; a role name and its letter can't both be set.
- A value ending in `.desktop` with no space is a desktop ID. Any other string runs through the shell,
  and a list runs without one.
- Overridden roles keep their place and name (`web: Chromium`). Added letters follow the roles in
  key order and show the app's name in the keyhint and the palette `modes` section.
- `setup{ launch = ... }` merges over `config.lua` one letter at a time. A bad key or value skips
  `config.lua` (or makes `setup{}` raise), as any bad knob does. A desktop ID that isn't installed or
  is `NoDisplay` doesn't stop vimado: it gets a warning toast once the app scan finishes, and its letter
  shows `none`.

## Scratchpads

`scratch` (unset by default) names toggled single-instance windows: a dropdown terminal, a monitor,
notes (#287). `` ` `` then an entry's `key` toggles it
([KEYBINDINGS.md](KEYBINDINGS.md#scratchpads)): spawn when absent, show and focus on the focused
screen when hidden or elsewhere, hide when shown and focused. It also hides when another window
takes the focus (`hide_on_unfocus`).

```lua
scratch = {
  term  = { key = "t", cmd = "kitty --class vimado-term", class = "vimado-term" },  -- top, full width, 40%
  top   = { key = "h", cmd = "kitty --class vimado-top -e htop", class = "vimado-top",
            placement = "center", width = 0.7, height = 0.7 },
  notes = { key = "n", cmd = "kitty --class vimado-notes -e nvim ~/notes.md", class = "vimado-notes",
            placement = "center", width = 900, height = 600, opacity = 0.95 },
  line  = { key = "l", cmd = "kitty --class vimado-line -e tmux new -A -s vimado-%line", class = "vimado-line",
            per_line = true },
}
```

| field | default | |
|-------|---------|-|
| `key` | required | one character after `` ` `` |
| `cmd` | required | run without a shell (quotes group words); `%line` is the line's label |
| `class`, `instance` | unset | also claim a window by WM_CLASS (both must match when both are set) |
| `placement` | `"top"` | `"top"`, `"center"` or `"bottom"`, centred horizontally |
| `width`, `height` | `1`, `0.4` | up to `1`: a fraction of the screen's workarea; above: px (scaled with density and DPI) |
| `sticky` | `true` (`false` with `per_line`) | on every line; `false` moves it to the current line when shown |
| `ontop` | `true` | above tiled windows |
| `opacity` | unset | 0..1 |
| `per_line` | `false` | one instance per line, keyed by its label |
| `hide_on_unfocus` | `true` | hide it when another window takes the focus; its key shows it again |

- `hide_on_unfocus` keeps it shown while the focus is on one of its own transients (a dialog or
  file picker it opened) or on no window (vimado's popups, the palette), and when it moves to another
  screen while a mode holds. A scratchpad that hasn't had the focus since it was shown stays.
- A scratchpad floats, stays off the taskbar and is never a word: motions, operators, the minimap
  and line titles skip it. It keeps being one across a restart, and a hidden one stays hidden.
- vimado claims the window the spawn maps (its pid, a child of it or its startup id) within 10 s. Apps
  that hand off to a running process (kitty `--single-instance`, Firefox, Electron) or detach map
  under another pid: give them a `class` (kitty `--class`) so the window is claimed by WM_CLASS.
- `%line` and `per_line` use the line's title when renamed (`:rename`), else its number, with
  anything but letters, digits, `_` and `-` turned into `-`: one argv word and a valid tmux session
  name. `tmux new -A -s vimado-%line` attaches the line's session or makes it.
- `setup{ scratch = ... }` merges over `config.lua` one entry, and one field, at a time.

An editor on the config, toggled with `` ` c ``. `cmd` has no shell, so `sh -c` expands `$EDITOR`
(`$VIMADO_CONFIG` is set only when you set it); with `reload_on_save = true` a save restarts vimado on it:

```lua
reload_on_save = true,
scratch = {
  config = { key = "c", class = "vimado-config", placement = "center", width = 0.7, height = 0.7,
             cmd = [[kitty --class vimado-config -e sh -c 'exec "${EDITOR:-vi}" "${VIMADO_CONFIG:-$HOME/.config/vimado/config.lua}"']] },
}
```

Without a scratchpad, the palette's `open vimado config` (and the desktop menu's) opens the same file in
the `terminal` and `editor` knobs, and `Zc` (`mod+shift+z c`) does it from normal mode. `Zc` is a key inside a sub-state,
so it has no global: map a combo to it with `keys = { ["mod+F2"] = { "Z", "c" } }`.

## Modal layer
- `modal` — `true` (default), `false` or `{ key = "Mod4+semicolon", reveal = true, bar_edge = true }`. The key (`Shift`, `Control`,
  `Mod1`, `Mod3`-`Mod5` in any case, or `ctrl` / `alt` / `super` + a keysym; default `modkey` + `;`) enters normal mode and Escape leaves it.
  The keysym is what you type, on any layout: when the layout types it with Shift (de `;` is `shift+,`) the key
  takes Shift too (`mod+shift+,` there; us and fr have `;` unshifted), and it follows `setxkbmap` while awesome runs.
  Awesome reads the first layout group; a keysym only AltGr reaches is bound as written and never fires.
  Without Control or a Mod it must be a key that types nothing (F-keys, XF86 keys, Print...). A key
  bound already is not taken (warned in the log). While a mode holds, the bar shows its chip (word plus pending
  keys; `mode-*` colour) and the focused client's border takes the mode colour, and the global keys keep
  working. Over a fullscreen client the bar and the gutter (when shown) rise above it while the mode
  holds and drop back on exit; focus and fullscreen stay put. `reveal = false` keeps them under it.
  The focused screen's top bar takes the mode colour on its edge (nahui: the top-edge gradient; manga: a
  3px rule along the bottom); the gutter keeps its own, and on two heads it replaces the focused bar's accent edge. `bar_edge = false` leaves the bar as it is.
  Modes, keys and signals: `vimado/modes.lua`.
  `false` binds only the globals that complete an action (`mod+j`, `mod+r`, `mod+1..9`); the ones that
  open more keys (`mod+w`, `mod+t`, `mod+z`) need the modes.
  Media mode (`M` in normal mode, or `modkey+Shift+m`): mpd first, playerctl for what MPRIS can do
  (no library search or repeat there); the mode's colour is the `mode-media` token.
  Pointer mode (`^W p` in normal mode, or `mod+w p`; Escape returns to normal): a recursive 3x3 grid in `mode-pointer` over the screen
  holding the pointer; the grid stops narrowing at a 24px cell. Client mode: `z`, or `mod+z`.
  A global that opens a mode runs one command there, then returns to insert; client and media mode
  wait 1.5 s for another key first ([KEYBINDINGS.md](KEYBINDINGS.md#one-source)).

### Migrating (ADR 0016)
- Moving a whole rc.lua: [MIGRATING.md](MIGRATING.md).
- Globals are `mod` + their normal-mode key now: about 25 old globals moved or changed meaning
  (`mod+j` is the next line, fullscreen is `mod+z y`, the palette is `mod+:`). The full table:
  [KEYBINDINGS.md](KEYBINDINGS.md#global-keys).
- `keys` ids of actions that kept a global are unchanged. An id whose global is gone (`"fullscreen"`,
  `"focus next"`, `"toggle mark"`) now warns "no action" in the log: the action has a mode key, not a
  global. To keep the old combo, map it to the action's key path:
  `["mod+Shift+c"] = { "Control+w", "c" }` (close), `["mod+f"] = { "z", "y" }` (fullscreen; `mod+f`
  is then no longer find by class), `["mod+Shift+r"] = { "Z", "R" }` (restart).
- `modal = false` no longer restores the pre-0014 keymap: it binds the leaf globals only, plus the key
  paths `keys` maps.

### Migrating (ADR 0014)
- With `modal` unset you now get `mod+;` and the mode keys as well.
- Keys you added in `rc.lua` after `require("vimado").setup()` (`root.keys(gears.table.join(root.keys(), ...))`)
  still work. To move or drop one of vimado's own keys, use `keys` instead of patching `vimado/init.lua`.
- The `awful.key` descriptions didn't change, so palette searches and MCP `send_keys` combos still
  match.

## Scroll layout
`scroll` is vimado's own column-strip layout (ADR 0027). Set it with `t l c`, `mod+space`, `layout = "scroll"`
or MCP `set_layout`. A line's windows become columns side by side on a strip that runs past the screen
edge; the view follows the focused window.

In both skins the strip runs **left to right** (manga switched to LTR when ADR 0027 was amended, so `h` /
`l`, the tasklist and the gutter all read the same way). `gh` / `gl` scroll the strip one column toward
its start / end, `gs` / `ge` / `gm` put the focused column at the start / end edge or centre it, and client
mode `z H` / `z L` step the focused column through the width presets.

On a **portrait** screen (taller than wide, read from the live geometry, so `xrandr` flips it) the strip
runs **top to bottom** in both skins, one window per row across the full width (#630). `gk` / `gj` scroll
it one row up / down (`{n}gk`: n rows; `gh` / `gl` act only on a horizontal strip, `gk` / `gj` only on a
vertical one), `gs` / `ge` / `gm` align the focused row, and `z K` / `z J` (or `z H` / `z L`) step its
height through the same presets. The edge tabs sit on the top and bottom edges, `hit_min` high.

- `scroll = { edge = "tabs", widths = { 1/3, 1/2, 2/3 }, sidescrolloff = 0 }`
  - `edge`: `"tabs"` (default) shows only whole columns and reserves a tab at any edge with hidden
    columns; the tab is `hit_min` wide (so it follows `density`) and shows the next column's gutter piece
    plus how many are hidden, and a tap scrolls one column. `"cut"` lets a column straddle the screen
    edge instead, but only on a single screen — with several heads, or once a second head is plugged in,
    it falls back to tabs.
  - `widths`: the column-width presets that `z H` / `z L` cycle through. A new column starts at `1/2`
    (the default middle preset). Each preset is a fraction of the strip's unit width (the workarea less
    any tabs).
  - `sidescrolloff`: how many columns `follow` tries to keep visible on each side of the focused column
    (default `0`). It is reduced when they do not fit.

## BSP
`bsp` is binary space partitioning, bspwm style, vimado's own layout (`vimado/bsp.lua`; neither bling nor machi
ships an automatic one). Set it with `t l s`, `mod+space`, `layout = "bsp"` or MCP `set_layout`.
- A new window splits the line's last focused window along its longer side; the new one goes right or below,
  each half the space.
- The first split follows the line's master width (`<C-w>` keys, kept across restarts); inner splits halve.
- A closed, minimized, floated or moved-away window gives its space to its sibling; one coming back splits
  the focused window again.
- Swaps (`swap.byidx`, `swap.bydirection`) exchange two windows' places. Directional focus moves are
  geometric; index moves and the document's words walk the line's client order, not the tree.
- Lines viewed alongside share the selected line's tree. A restart (`ZR`) rebuilds the tree from client order.

## Colors
Colors come from the vimado design system's `tokens.json` (orphan branch `docs/vimado-design`), generated into
`vimado/tokens.lua` by `make gen-tokens` (`TOKENS_JSON=path` reads a local file instead; `make check-tokens`
reports drift). Don't edit `vimado/tokens.lua`; fonts and metrics live in `vimado/palette.lua`.

## Density
`density` — `"normal"` (default), `"touch"` or `"tv"`: bar height, hit targets, chrome font, gaps and
borders (`vimado/density.lua`); restart to apply. Sizes per density: [THEMES.md](THEMES.md#density).

<a id="long_press"></a>`long_press` — `"auto"` (default), `true` or `false`: a held button 1 (500 ms, the pointer still) on the chrome
does what its right click does, for a finger or a one-button remote (#575). `"auto"` turns it on for the `touch` and
`tv` densities (a tv is usually driven by an air mouse or remote with one button) and off for `normal`; restart to apply.
On: a long press on the desktop opens the desk menu, on a tag toggles it into view, on the layout glyph steps the
layout back, on a task or a gutter minimap cell opens the client's action list (`client_actions`), and on a titlebar
starts the resize drag. A tap then acts on release instead of press, a titlebar move starts once the pointer has
left a slop of a quarter of `hit_min`, and a slide off a target past that slop does nothing. Off, every button is
exactly as before: button 1 acts on press. Buttons 2 and 3 work either way. Tablet setup: [INSTALL.md](../INSTALL.md#tablets).

## On-screen keyboard
`osk` — `{ enabled = true, layout = "terminal" }`: vimado's own on-screen keyboard (#464, ADR 0026). `Zk`
(`mod+shift+z k`), the palette's `osk` row and the bar's keyboard button (at `touch` and `tv` only: the word
`kbd` in manga, a keyboard pictogram in nahui) show it docked at the bottom of the focused screen, holding its
height as a strut, until the same toggle, its `▾` key or that screen going away hides it. It never takes focus:
its keys are pressed through XTEST, so they reach the focused client, or a mode's grabber while one holds. On somewm
(#467) they go through `root.fake_input` to the focused Wayland client, and to a mode's grabber by somewm's
`_keygrabber.inject`; a press first taps a modifier nobody holds, because a virtual keyboard that quit (wtype, wvkbd)
leaves the seat without a keyboard until a modifier changes.
- Rows: the vimado row (`mod`, `esc`, normal mode, the palette, the launcher, the keyboard layout, hide), then the
  terminal layout: digits, three letter rows, and `?123` (the symbol layer), `ctrl`, `alt`, space and the arrows.
  The caps show the active xkb group's keysyms (with `es` the home row gains `ñ`).
- `mod`, `⇧`, `ctrl` and `alt` are sticky: one tap holds them for the next key (latched), a second keeps them down
  (locked), a third lets go. A held key repeats after 400 ms, 25 times a second.
- The key size is the density's `hit_min`: 44px at `touch`, 56px at `tv` (the strip is 300px / 386px tall).
- `enabled = false` drops the toggle, the palette row and the button. `layout` has one value for now.
- `cmd` (an external keyboard, [above](#core)): with it set vimado draws nothing, and the toggle shows and hides that program.

## Themes
Set `theme` in your config and restart awesome (`ZR`): `manga-kami` (default), `manga-yoru`,
`manga-yami`, `manga-kuro`, `manga-shiro` or `manga-sakura`. The id prefix picks the skin: `nahui-midnight`,
`nahui-paper`, `nahui-vivid`, `nahui-vivid-light`, `nahui-aero` and `nahui-vaporwave` select the nahui skin, which so far changes the colours, the launcher accent, the
8px screen edge, the top bar, the titlebars and the wallpaper (see *Wallpaper modes*). The old ids `paper` and `night` were renamed to `manga-kami` and
`manga-yoru`; using them skips your config with a notification naming the new id. `nahui-forest` and `nahui-forest-light`
(#520) still load as `nahui-vivid` and `nahui-vivid-light`, with a toast naming the new id, until a later release.

`theme` also takes a day/night pair (#286):
`{ day = "<id>", night = "<id>", at = { day = "HH:MM", night = "HH:MM" }, defer = "idle" }`.
`at` (local time) is optional: without it the pair switches only by `Zt` or `bin/vimado-theme`.
`defer = "idle"` (needs `at`; default `false`, switch on time) holds a scheduled switch until the idle
lock engages; `defer = { idle = 5 }` waits instead for 5 s without input (1..3600, needs `xprintidle`,
falls back to `"idle"` with a warning when it is missing). Each switch restarts awesome; GTK, libadwaita (gsettings `color-scheme`), kitty and Qt
follow. Details, the sunrise/sunset tools and the portal: [THEMES.md](THEMES.md#day-and-night).

## Kitty
With `terminal = "kitty"` and `kitty = true` (default), vimado writes `~/.config/kitty/vimado.conf` (the theme's
colours, the tag ink on the cursor) at startup and on every ink change, then sends `SIGUSR1`
to your kitty processes so they reload. Add `include vimado.conf` to your `kitty.conf` (install.sh prints it;
it never edits kitty.conf). Each reload also resets a font size changed with ctrl+shift+=. In manga
themes it also sets the font to the bundled Iosevka Charon Mono (kitty takes monospace faces only, so not
the chrome's Iosevka Charon). To keep another, put your own `font_family`, `bold_font`, `italic_font` and
`bold_italic_font` after the include: vimado.conf sets all four. It needs the font installed (install.sh does). `kitty = false`
turns it off. `kitty/vimado-<theme>.conf` (linked into `~/.config/kitty/themes/`) are the colour-only themes
for `kitten themes`, generated by `make gen-kitty`; no remote control (`allow_remote_control`) is needed.

## GTK
On somewm the live settings go through `gsettings` instead of xsettingsd
([THEMES.md](THEMES.md#somewm-wayland)); what follows about xsettingsd is X only.

With `gtk = true` (default), vimado themes GTK 3, plain GTK 4 and libadwaita apps from the theme and the tag ink
(`vimado/gtk.lua`), at startup and once the ink settles after a change (150 ms, so a quick run of
tag switches flips once):

- **GTK 3**: two theme dirs, `$XDG_DATA_HOME/themes/vimado-a` and `vimado-b` (Adwaita plus a colour
  layer of selector rules). GTK 3 never re-reads a stylesheet it loaded, so vimado writes the new CSS
  and flips `Net/ThemeName` between the two in `$XDG_RUNTIME_DIR/vimado/xsettingsd.conf`, then reloads
  `vimado-xsettingsd.service` (enabled by install.sh): open windows repaint in under a second,
  tree view cells included.
- **plain GTK 4** (no libadwaita, e.g. `gtk4-widget-factory`): the same two dirs' `gtk-4.0/gtk.css`,
  GTK 4's built-in Adwaita (light or dark, from the theme) plus a colour layer. These apps follow the
  flip live too; libadwaita apps ignore it.
- **libadwaita** (GTK 4): `~/.config/gtk-4.0/gtk.css`, as libadwaita's named colours. libadwaita
  reads it at start only: a running app keeps its ink, a newly started one gets the current one.
- `~/.config/gtk-3.0/settings.ini`: `gtk-theme-name=vimado-a` (the fallback without xsettingsd),
  the font (Inter 10) and `gtk-application-prefer-dark-theme` for dark themes.
  `~/.config/gtk-4.0/settings.ini`: `gtk-theme-name=vimado-a` and the font.

vimado rewrites only files that start with its marker line, checked before every write; a
`settings.ini` or `gtk-4.0/gtk.css` you wrote yourself is kept, with one warning. Your own
`gtk-3.0/settings.ini` also turns the GTK 3 and plain GTK 4 part off: vimado writes an empty xsettingsd config, so
your theme and font win. A nested vimado (Xephyr: `VIMADO_SESSION=0` or `VIMADO_NESTED=1`) writes no
GTK files unless `XDG_CONFIG_HOME`, `XDG_DATA_HOME` and `XDG_RUNTIME_DIR` all point away from
yours, and never reloads the session's xsettingsd (nor writes `gsettings`, unless a test with its
own session bus sets `VIMADO_GSETTINGS=1`). To stop: `gtk = false`, then delete the
marked files and `systemctl --user disable --now vimado-xsettingsd.service`. Without xsettingsd, GTK 3
and plain GTK 4 apps take the ink of the moment they start. `gtk/vimado-<theme>.{gtk3,gtk4-theme,gtk4}.css`
are the committed renders (theme accent), generated by `make gen-gtk`. Icon and cursor themes are left to the system.

## Qt
Opt-in: vimado does not pull Qt in. With `qt = true` (default `false`) vimado themes Qt 6 apps through
[qt6ct](https://github.com/trialuser02/qt6ct) from the theme and the tag ink (`vimado/qt.lua`):

1. Install `qt6ct`.
2. Uncomment `QT_QPA_PLATFORMTHEME=qt6ct` in `~/.config/environment.d/90-vimado.conf` (seeded by
   install.sh; vimado never rewrites that file), then log in again.
3. Set `qt = true` in `config.lua` and restart awesome.

vimado writes `~/.config/qt6ct/colors/vimado.conf` (all 21 QPalette roles for the active, disabled and
inactive groups: Window = surface-0, Base/Button = surface-1, Highlight = the ink) and then
`~/.config/qt6ct/qt6ct.conf` (`color_scheme_path`, `custom_palette=true`, `style=Fusion`, the
`Inter 10` font), each atomically, at startup and once the ink settles (150 ms). qt6ct watches its
config dir, not the scheme, hence the order: open Qt windows repaint about 3 s after a tag switch,
qt6ct's own debounce. Selection colours and links follow the ink; windows started later take the
current one.

Both files are rewritten only while they start with vimado's marker line, checked before every write;
a `qt6ct.conf` you wrote (or saved from qt6ct's own dialog) is kept, with one warning. If you keep
your own `qt6ct.conf` but pick the "vimado" scheme in it, `colors/vimado.conf` still follows the ink, but
open windows repaint only when `qt6ct.conf` changes (qt6ct does not watch `colors/`): they take the
new ink at their next start. A nested vimado
(Xephyr: `VIMADO_SESSION=0` or `VIMADO_NESTED=1`) writes nothing unless `XDG_CONFIG_HOME`, `XDG_DATA_HOME`
and `XDG_RUNTIME_DIR` all point away from yours. To stop: `qt = false`, delete the marked files and
comment the env line out. `qt/vimado-<theme>.conf` are the committed schemes (theme accent), generated
by `make gen-qt`; copy one into qt6ct's colours dir to use it by hand. The icon theme is the one in your `gtk-3.0/settings.ini` (`gtk-icon-theme-name`), if any; qt6ct
otherwise falls back to hicolor and apps lose their icons.

## Use as a library

The whole rice from your own `rc.lua`, with the checkout anywhere:
```lua
package.path = "/path/to/vimado/?.lua;/path/to/vimado/?/init.lua;" .. package.path
require("vimado").setup{ terminal = "foot", modkey = "Mod1" }   -- overrides config.lua
```
Or just pieces (these read the defaults, not your `config.lua`):
```lua
beautiful.init("/path/to/vimado/theme.lua")
local wibar = require("vimado.wibar")      -- ensure the repo is on package.path
awful.screen.connect_for_each_screen(function(s) wibar.setup(s) end)
```
