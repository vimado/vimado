# Migrating an awesome `rc.lua` to vimado

vimado is not an `rc.lua` you edit. `rc.lua` calls `require("vimado").setup{...}`, and everything
you change lives in a data file (`$VIMADO_CONFIG`, else `~/.config/vimado/config.lua`;
[CUSTOMIZING.md](CUSTOMIZING.md)). A `setup{}` table overrides that file. An unknown key,
a wrong type or a bad value skips the user file (the rice still starts on defaults and a
toast names the mistake), so a half-finished migration starts; it doesn't leave a black
screen. See [CUSTOMIZING.md](CUSTOMIZING.md#customizing-vimado) for the layers and validation.

This guide maps an existing awesome `rc.lua` onto that data: what moves to a knob, what
vimado already replaces and you delete, and what has no home yet. The worked example is the
vivid rc (`rc.custom.lua` + `vdesk.moon`, about 2900 lines: lain, menubar, MoonScript,
custom modules) and its current vimado port. [KEYBINDINGS.md](KEYBINDINGS.md) is the source
of truth for every key; [CUSTOMIZING.md](CUSTOMIZING.md) for every knob.

Keep the old rc as reference. Copy one knob at a time and check it in a nested session
before you log out. `bin/test-xephyr.sh` runs the checkout's `rc.lua` with your config, on
a private X server that never touches the real session:

```bash
bin/test-xephyr.sh                                    # ~/.config/vimado/config.lua
VIMADO_CONFIG=$PWD/config.test.lua bin/test-xephyr.sh   # a config elsewhere
```

Reload a live session with `ZR` (`mod+shift+z R`, a plain `awesome.restart()`). A user file
that doesn't load or validate is skipped, so a bad edit still restarts, on defaults plus any
`setup{}` opts. `reload_on_save = true` is the exception: it validates the file first and
refuses the restart with a toast, keeping the running session on the old config.

## The map

| in the old `rc.lua` | in vimado |
|---------------------|---------|
| `awful.key` globals, `root.keys(globals)` | `keys`: a combo to a global's id, a key path of normal mode, or an action of yours |
| `awful.key` client keys, `clientkeys` | vimado's client mode (`mod+z`) and `^W` key paths; `mode_keys`/`keys` for yours |
| `awful.rules.rules`, `require("rules")` | `client_rules` (window properties, #639), `line_rules` (route to a line), `scratch` (toggled windows); a raw `rules = {...}` passthrough is not here yet (#657) |
| `tags`, `app_tags`, `tag_inks`, `awful.tag.add` | lines (ADR 0015): dynamic and unnamed; `line_rules` names them, `global_ink` inks paragraphs |
| `awful.layout.layouts`, lain layouts | vimado's layouts; `mod+space`, `t l` |
| `menubar`, `menubar.show()`, `mymainmenu`, `mylauncher` | the command palette (`mod+:`) and the launcher (`mod+r`); the desk menu |
| `awful.hotkeys_popup` | `Zs`, `?` in any mode, the palette's `modes` section |
| `wibox`, a status bar, `mytaglist`, `mytasklist`, their `.buttons` | vimado's bars and gutter; user bar slots are not here yet (#650) |
| dev/status widgets (lain, vicious, a theme's `widget.*`) | vimado's cells; user cells are not here yet (#655) |
| `awful.autofocus`, `client.connect_signal("manage"/"focus"/"unfocus", ...)` | vimado's own focus, placement and state colours |
| `awful.titlebar`, a titlebar module | vimado's titlebars (`titlebar.props`) |
| `run_once`, `run_background`, background timers | `autostart` (#458); daemons as systemd user units |
| a wallpaper script | `wallpaper_mode` / `wallpaper_images` (directory rotation, #289) |
| `beautiful.init`, a theme module | `theme` and the design tokens; a whole skin is not a knob |
| `require("moonscript")`, `.moon` files, custom modules | compile to Lua (below); a config dir on `package.path` is not here yet (#648) |
| `naughty.config.*` | vimado's notifications; user rules and templates are not here yet (#654) |

## Keys

vimado has one keymap: every action is a key in a mode, and a global is `mod` + its
normal-mode key, run once and back to insert (ADR 0016). An `awful.key` list therefore
does not map key for key. Two knobs take over:

- `keys` — a combo (with `mod` for `modkey`) to:
  - a **global's id**: move it or drop it. The id is the description `Zs` and the palette
    show (`"next layout"`, `"undo"`, `"show keybinds"`, `"window keys"`). `false` unbinds.
    The action's mode key stays.
  - a **key path** of normal mode: this binds a global of its own. An action inside a
    sub-state has no global, so this is how it gets one.
  - an **action** of yours, `{ label = ..., run = ... }`, where `run` is a function, a
    shell line or an argv list.
- `mode_keys` — a mode (`normal`, `visual`, `media`, `client`, `pointer`) to a fragment of
  your actions or sub-states, merged strictly into vimado's keytable (ADR 0016). A new root
  key in normal mode derives its own global.

The old idioms, in order of how often they show up:

```lua
-- old: a global running a command
awful.key({ modkey, "Shift" }, "c", function(c) c:kill() end)
-- vimado already binds close at `^W c` (`mod+w c`); keep the old combo with a key path
keys = { ["mod+Shift+c"] = { "Control+w", "c" } }
```

```lua
-- old: a one-off command
awful.key({ modkey }, "F12", function() awful.spawn("kitty -e tm") end)
-- vimado: an action on the combo (no mode key, so the keyhint won't list it)
keys = { ["mod+F12"] = { label = "tmux", run = "kitty -e tm" } }
```

```lua
-- old: your own key cluster, entered from a leader
-- vimado: a mode_keys sub-state; `\` gets its global `mod+\`
mode_keys = {
  normal = {
    ["\\"] = { label = "vivid",
      p = { label = "projects", d = { label = "dot", run = "kitty --class proj-dot -e nvim ~/dev/dot/" } },
      x = { label = "x2x", w = { label = "wio", run = { "awex2x", "wio" } } },
    },
  },
}
```

To bring back awesome 4.3's stock client and layout combos wholesale, vimado ships a
preset: `keys = require("vimado.keys.vanilla")`. It maps `mod+j`/`mod+k` back to focus,
`mod+h`/`mod+l` to master width, `mod+shift+c`, `mod+ctrl+enter` and the rest as key
paths, and moves the lines to `mod+left`/`mod+right`. The vimado globals it displaces
(join, find, mark, the tag leader, `o`, undo) keep their normal-mode keys.

Every old global and its new key is in
[KEYBINDINGS.md](KEYBINDINGS.md#global-keys), and the vanilla traps in
[KEYBINDINGS.md](KEYBINDINGS.md#coming-from-vanilla-awesome). A key vimado binds already
or another mode holds stays vimado's; your entry is skipped and named in one startup toast.
`keys` ids of actions that lost their global warn "no action" in the log; map the old
combo to the action's key path instead.

## Rules: `client_rules`, `line_rules`, `scratch`

Three knobs replace most of an `awful.rules.rules` list, and each one draws a line
between data and code:

- `client_rules` (#639) — window **properties** for a matcher. An ordered list of
  `{ rule | rule_any, except?, except_any?, properties }`. The matchers `class`, `instance`,
  `name`, `role`, `type` (string or list, matched exactly, case-insensitive like awesome) go
  inside `rule` (all must match), `rule_any` (any matches), `except` / `except_any` (exclude).
  Properties are data only: booleans, numbers, strings, plus `screen` (index or RandR name)
  and `placement` (an argument-free name such as `"centered"` or `"under_mouse"`). Unknown
  fields are refused with a toast.

```lua
client_rules = {
  { rule = { class = "Pavucontrol" }, properties = { floating = true, screen = "DP-2" } },
  { rule_any = { class = { "firefox", "Thunderbird" } }, properties = { titlebars_enabled = false } },
  { rule = { class = "mpv" }, properties = { floating = true, placement = "centered" } },
}
```

- `line_rules` — route a new client to a **named line** (tag), made if missing. Each rule
  sets a `class`/`instance`/`role` and a `line`, optionally `pinned = true` (the line
  outlives its clients) and `follow = true` (view it). This replaces the old
  `app_tags`/`testproject` idiom: name the line each app had.

```lua
line_rules = {
  { class = { "kitty", "Alacritty" }, line = "dev" },
  { class = "proj-dot", line = "d/rc", follow = true },
}
```

- `scratch` — toggled single-instance windows: a dropdown terminal, a monitor, notes.
  `` ` `` then the entry's `key` spawns, shows or hides it. This replaces a scratchpad
  module and the old `scratchdrop`/`drop{...}` calls; `per_line = true` keys one per line
  and `%line` expands the line's name in `cmd`.

```lua
scratch = {
  term = { key = "t", class = "vimado-term", width = 0.66, cmd = "kitty --class vimado-term" },
  top  = { key = "h", class = "vimado-top", placement = "center", width = 1, height = 0.6,
           cmd = "kitty --class vimado-top -e htop" },
  line = { key = "l", class = "vimado-line", placement = "bottom", per_line = true,
           cmd = "kitty --class vimado-line -e tm %line" },
}
```

The full field tables are in [CUSTOMIZING.md](CUSTOMIZING.md#scratchpads).

A rule that needs a function or an object (`callback`, `keys`, `buttons`, a raw tag
object, `focus`/`unfocus` hooks) has no data form yet. Keep the Lua escape hatch: append
to `awful.rules.rules` (4.3) or call `ruled.client.append_rules` (awesome git / somewm)
after `require("vimado").setup()`. A plain `rules = {...}` passthrough merged after vimado's
own is not here yet (#657 below), so this append is the only route for those today.

## Tags become lines

Lines are dynamic and unnamed (ADR 0015): a screen starts with one and grows as you open
lines; a line goes when its last client leaves. There is no `tags = { ... }` list to write.

- The retired knobs `tags`, `app_tags` and `tag_inks` still load, are ignored, and a
  toast names them. Port `app_tags` to `line_rules` (name the line each class had); port
  per-tag inks to paragraphs (`global_ink`, `t p`, `t a{ink}`).
- `max_lines` (default 20) is only a guard against runaway growth.
- `mod+1..9` views a line, `mod+ctrl+1..9` views it alongside, `mod+shift+1..9` moves the
  focused client to it. The old `for i = 1, 9 do` tag loop and the keycode-digit block
  both disappear.
- A layout and a master width live per line, and a restart keeps the document (order,
  names, inks, folds, viewed lines) - so the old `shifty` volatile-tag bookkeeping has no
  replacement and shouldn't be reimplemented.

## Autostart

`run_once` and background spawns become the `autostart` knob (#458): a list of shell
lines or argv lists, run once per session, not again on a restart.

```lua
autostart = { "/usr/lib/pam_kwallet_init", { "nextcloud", "--background" }, "sleep 5 && syncthing-gtk" }
```

A program that isn't found shows a toast and the rest still run. vimado doesn't stop them
on quit: run a daemon as a systemd user unit or an XDG `.desktop` entry instead
([INSTALL.md](../INSTALL.md#autostart)). vimado also ships session units
(`systemd/user/`); drop any rc.lua line that starts one of them.

## What vimado replaces, and so should be dropped

These have no knob because vimado owns them. Leaving the old code in is at best dead and at
worst a second focus/border/wallpaper handler fighting vimado.

- **Layouts** — vimado has its own set and a switcher (`mod+space`, `t l`, `layout = ...`).
  The `awful.layout.layouts` list, lain layouts and a per-tag layout array go.
- **Menubar** — `menubar`, `menubar.show()`, `menubar.utils.terminal` and the classic
  `mymainmenu`/`mylauncher` avatar launcher. Use the palette (`mod+:`) and the launcher
  (`mod+r`); the desk menu is a right-click on the desktop.
- **`hotkeys_popup`** — `Zs` lists the live globals, `?` in any mode lists that mode's
  keys, and the palette's `modes` section searches them.
- **Focus logic** — `awful.autofocus`, `client.connect_signal("focus"/"unfocus")` and
  hand-rolled sloppy focus. vimado focuses, raises and colours clients itself; the old
  border/opacity code is replaced by the theme and the line states.
- **Titlebars and bars** — `awful.titlebar`, a `statusbar` or widget module, `mytaglist` /
  `mytasklist` and their `.buttons`. vimado draws both skins' bars, the gutter and the
  titlebars; mouse bindings (`client_actions`, the desk menu, the layout cell) are built
  in.
- **Wallpaper and theme** — a `beautiful.init` theme module and a wall-rotating script.
  `theme` and `wallpaper_mode`/`wallpaper_images` replace them; colors come from the
  design tokens and must not be hardcoded.
- **Notifications** — `naughty.config.defaults`. vimado themes and positions its own toasts;
  user rules are a later extension point (#654).

## MoonScript and Fennel

vimado loads the user file with `loadfile` (`vimado/settings.lua`), so the file itself must be
Lua. Compile a `.moon` or `.fnl` config to Lua first:

```bash
moonc config.moon                     # writes config.lua next to it
fennel --compile config.fnl > config.lua
```

Point vimado at the result (`VIMADO_CONFIG=~/.config/vimado/config.lua`, or the file's default
path) and keep the source next to it. The config dir is not on `package.path` yet (#648), so
a config that `require`s its own modules fails; you can work around it one file at a time by
prepending the dir yourself in the compiled config and keeping the modules precompiled:

```lua
package.path = (os.getenv("HOME") .. "/.config/vimado/?.lua;" .. package.path)
return require("mine.config")   -- a compiled mine/config.lua
```

With `reload_on_save = true`, vimado watches only the config file, not the modules it
`dofile`s or `require`s (also #648): recompiling the source is a step of your build, so
either write the compiled file over `config.lua` (which triggers the restart) or reload by
hand.

## Worked example: the vivid rc

The reference is a real ~2900-line config: `rc.custom.lua` (imperative awesome), its
`vdesk.moon` (MoonScript), and custom modules (`sublimetag`, `project_tag`, `rc_utils`,
`lain`, `keymaps/extra`, `virtual_keyboard`, `vdesk`). Its vimado port is a single
`config.vivid.lua`. That port is the user's private config and is not in this repo; the
`examples/` directory that should hold the finished version is #658 below.

The table says how each feature of the old rc fared. **ported** means a knob already does
it (the port uses it); **dropped** means vimado replaces it and the code should go; **gap**
means no extension point exists yet, and the section below names it.

| vivid feature (old rc / `vdesk.moon`) | vimado now | status |
|--------------------------------------|----------|--------|
| `require("moonscript")`, `vdesk.moon` | compile to Lua; a config dir on `package.path` is #648 | gap |
| `lain` widgets (`lain.util.markup`, cpu/mem/battery/mpd cells) | vimado's cells and OSD; user cells are #655 | gap |
| `lain.layout.*` | dropped: vimado's layouts | dropped |
| `menubar` + `menubar.show()` | dropped: palette `mod+:`, launcher `mod+r` | dropped |
| `awful.hotkeys_popup` | dropped: `Zs`, `?`, palette `modes` | dropped |
| `awful.autofocus`, manage/focus/unfocus signals | dropped: vimado's focus and state colours | dropped |
| `require("rules")`, `awful.rules.rules` | `client_rules` + `line_rules` + `scratch`; a raw `rules` passthrough is #657 | gap |
| `sublimetag`, `project_tag`, `rc_utils` | `line_rules` + `launch` cover the data; the modules are #648/#649 | gap |
| `keymaps/extra`, `zone_keys` | `mode_keys`/`keys` cover the actions; the modules are #648 | gap |
| `vdesk` (`msgr`, `flunky`/`vmenu`, `indicator`, `*_term`) | the port keeps the terminals as `scratch` and the leader as `mode_keys`; the menus are #648/#649 | gap |
| `virtual_keyboard` | `osk` (#464), or `osk.cmd` for an external one | ported |
| `vivid.widget.statusbar()` | vimado's bars; user bar slots are #650 | gap |
| `vivid.titlebar` | vimado's titlebars (`titlebar.props`, `titlebar.foot`) | dropped |
| `scratchdrop`/`drop{...}` | `scratch` (the port's terminal, htop, glances, llm, py, note, qute, line) | ported |
| `beautiful.init(vivid.vital.theme)` | `theme` + the design tokens | ported |
| `run_once`, `run_background`, `background_timers` | `autostart` (#458); daemons as systemd units | ported |
| `startup_errors`, `debug::error` handling | dropped: vimado's own error handling and `ZR` | dropped |
| `border_colors`/`random_color`, opacity, `solid` | dropped: vimado's palette and states; the port keeps opacity as a `mode_keys` action | dropped |
| `naughty.config.defaults` | vimado's notifications; user rules/templates are #654 | gap |
| `screen_gammas`, `set_gamma_cmd`, `gammaupdate` | a `keys`/`mode_keys` action on the focused screen (the port keeps it) | ported |
| `awful.layout.layouts` and the `layouts` list | dropped: vimado's layouts (incl. `bsp`, `scroll`) | dropped |
| `tags`, `tag_names`, volatile tags, `shifty` | lines (ADR 0015); `line_rules` names them; retired `tags`/`app_tags`/`tag_inks` | ported |
| `myawesomemenu`, `mymainmenu`, `mylauncher` | dropped: desk menu, palette, launcher | dropped |
| keyboard map changer (`kbdcfg`, `setxkbmap`) | vimado's bar keyboard cell and `Zi` | ported |
| `mytaglist.buttons`, `mytasklist.buttons` | vimado's mouse: view/toggle a line, `client_actions`, the desk menu | ported |
| `globalkeys` (brightness, volume/media, Spotify, Home Assistant, `mod+Insert` help) | vimado's media globals; the rest are `keys` actions (the port's `mod+F12`, `mod+Insert`, hardware keys) | ported |
| `clientkeys` (master width, swap, columns, screens, fullscreen/maximize/floating/close) | vimado's client mode (`mod+z`) and `^W` key paths; vivid-specific ones dropped or in `keys` | ported |
| `vivace` (`mod+;`, `vivid.vivace`) | vimado's `modal` layer (ADR 0014; `modal.key` defaults to `mod+;`) | ported |
| `rc_utils.open_project` / `project_tag` | `line_rules` (`follow = true`) + `launch`; the port does exactly this | ported |
| `vivid.wallpaper` (random `pos_walls`/`por_walls`) | `wallpaper_images` directory rotation (`portrait`, `interval`, `order`) | ported |
| `autotags` / `behaviors` | `line_rules` route or name; no per-client auto-tag module | ported |

The port itself is small because it only writes what vimado lacks. Its keys and leader:

```lua
mode_keys = { normal = { ["\\"] = { label = "vivid",
  p = projects,                                     -- sub-state with app launches
  x = { label = "x2x", w = { label = "wio", run = x2x("wio") } },
  g = { label = "gamma up", run = gamma_step(0.05) },
} } },
keys = {
  ["mod+F12"] = { "`", "t" },                -- a scratchpad by key path
  ["mod+bracketleft"]  = { "Control+w", "<" },  -- master width
  ["mod+Insert"] = { "Z", "s" },             -- keybinding help via a key path
  ["XF86Tools"]  = { label = "Spotify", run = raise_or_spawn("Spotify (Launcher)") },
}
```

## Not yet

The pluggable epic (#504) covers the rest; its children below are filed but not built, so they carry
no API yet. Don't invent one: keep the feature in the old rc, or drop it knowingly.

- **#648, a modular config.** The config dir is not on `package.path`, so `require("mine/bar")`
  fails and `reload_on_save` watches only the config file. This blocks every "move this
  custom module to the config dir" row above.
- **#649, the public API (`vimado.api`).** `vimado::*` signals are internal, and there are no
  documented client/line/toast/palette/spawn/draw helpers. This blocks custom modules and
  the richer `vdesk` menus.
- **#650, bar slots.** `wibar = { left = {...}, center = {...}, right = {...} }` as data is
  planned; today the bar's cells are fixed. This blocks the vivid status bar.
- **#655, user cells.** `watchers.add` + the `vimado::*` refresh is not a public extension
  point yet, so a lain/vicious replacement can't register a widget.
- **#657, the rules passthrough.** `rules = {...}` merged after vimado's own is planned; today
  only the `awful.rules.rules` / `ruled.client.append_rules` escape hatch exists.
- **#658, `examples/`.** The finished vivid port has no home in the repo until this lands.

The epic's other children are the same kind of gap: **#652** (gutter sections), **#654**
(notification rules and templates, which the vivid table's `naughty` row needs) and **#656**
(whole user modes).

## Verifying the port

- `make check` — syntax, luacheck, generated-file drift and the unit specs (no X server).
- `bin/test-xephyr.sh` — a real nested session for your migrated config (the checkout's
  `rc.lua` plus your `config.lua`, or `VIMADO_CONFIG=...`); it prints a private
  `awesome-client` display address. `make xephyr` is the same run.
- `awesome -k -c "$PWD/rc.lua"` parses only; it never runs the config body.
- `busted` proves the pure modules, not Lua 5.3: `make syntax` is the 5.3 gate.
- The vivid port's own check was a nested session plus `bin/capture-ui.sh` for the chrome;
  see [CONTRIBUTING.md](../CONTRIBUTING.md).

When a row above is a gap and you need it, say so on #504 rather than growing a private
patch: the guide will drop the row as the child lands.
