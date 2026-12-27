# Config keys

Every key `~/.config/vimado/config.lua` takes: its type, the values it accepts and its default. The why and the
examples are in the guides, [CUSTOMIZING.md](CUSTOMIZING.md), which each entry links to.

- An edit to `config.lua` always needs a restart (`ZR`, `mod+shift+z R`; [reload_on_save](#reload_on_save) does it
  for you). "Restart: not needed over MCP" marks the keys an agent can change in the running session
  ([mcp.md](mcp.md#live-config)).
- A table merges over its default one key at a time; a list replaces the default whole.
- An unknown key or a bad value skips the whole file, with a notification that names it.
- In a field's name, `[]` is each entry of a list, `<name>` an entry you name.

The entries are generated (`make gen-config`) from `vimado/knobs.lua` and the defaults in `vimado/defaults.lua`; edit
those, never the entries.

## Every key

<!-- gen:config:knobs:start -->

### ai

vimado AI, a chat with a local Ollama (`mod+g`). `true` takes the defaults; a table overrides some.

- Type: boolean or table
- Default: `false`
- Restart: needed
- Guide: [vimado AI: Configuration](ai.md#configuration)

| field | type | default | what |
|---|---|---|---|
| `keybinding` | list of a modifier and a key | unset | Toggles the chat. Unset: `{ modkey, "g" }`. |
| `ollama` | table | below | The server and the model. |
| `ollama.host` | string | `"127.0.0.1"` | Its address. |
| `ollama.port` | number, 1 to 65535 | `11434` | Its port. |
| `ollama.model` | string | `"qwen2.5:3b"` | Any model loaded in Ollama. |
| `ollama.timeout` | number | `30` | Seconds a request may take, above 0. |
| `ollama.history_limit` | number, 1 or more | `20` | Past messages sent to the model, at most. |
| `ollama.api` | `"ollama"`, `"openai"` | `"ollama"` | `/api/chat` or `/v1/chat/completions`. |
| `ollama.max_tokens` | number | `1024` | Cap on a reply's length. |
| `widget` | table | below | The chat's look. |
| `widget.type` | `"full"`, `"simple"` | `"full"` | `full`: a floating panel; `simple`: a one-line prompt for your own `rc.lua`. |
| `widget.width` | number | `600` | px; `full` only. |
| `widget.height` | number | `400` | px; `full` only. |
| `widget.prompt` | string | unset | The text before the input. Unset: vimado's own mark. |
| `spec_path` | string | unset | Your own AwesomeWM API reference for the model. Unset: the bundled one. |

### autostart

Your own commands, run once per session, not again on a restart.

- Type: list of shell strings or argv lists
- Default: `{}`
- Restart: needed
- Guide: [Customizing vimado: Core](CUSTOMIZING.md#autostart)

### battery

Percent left, while discharging, at which the battery cell alerts and a toast shows. `critical` must not be above `low`.

- Type: table
- Default: `{ critical = 5, low = 15 }`
- Restart: needed
- Guide: [Customizing vimado: Core](CUSTOMIZING.md#battery)

| field | type | default | what |
|---|---|---|---|
| `low` | whole number, 0 to 100 | `15` | The first alert. |
| `critical` | whole number, 0 to 100 | `5` | The toast that stays; `power.critical_action` follows. |

### cells

Polled cells of your own, placed by name in `wibar.left` / `center` / `right` or `gutter_sections`.

- Type: list of cells
- Default: `{}`
- Restart: needed
- Guide: [Customizing vimado: Core](CUSTOMIZING.md#user-cells)

| field | type | default | what |
|---|---|---|---|
| `[].name` | string (letters, digits, `_`, `-`) | required | What you place it by, and its label. Not a built-in id. |
| `[].command` | list of strings | unset | An argv list, run without a shell. Unset: `fn` is required. |
| `[].fn` | function | unset | `fn(ctx)`, instead of `command`; hands its output to `ctx.report`. Unset: `command` is required. |
| `[].interval` | number, 1 or more | `5` | Seconds between runs. |
| `[].parse` | function | unset | `parse(ctx)` turns the output into text, or `{ text, alert, level }`. Unset: the output's first non-blank line shows. |

### client_actions

What a middle-click on a task or a minimap cell lists for that client, in this order. `false` turns it off.

- Type: `false` or list of action ids
- Items: the ids in the default
- Default: `{ "floating", "sticky", "ontop", "maximized", "line", "freeze", "mark", "client_mode", "close" }`
- Restart: needed
- Guide: [Customizing vimado: Core](CUSTOMIZING.md#client_actions)

### client_rules

Window rules added after vimado's own, every name and value checked.

- Type: list of rules
- Keys of `[].rule`, `[].rule_any`, `[].except`, `[].except_any`: `class`, `instance`, `name`, `role`, `type`
- Default: `{}`
- Restart: needed
- Guide: [Customizing vimado: Lines](CUSTOMIZING.md#client_rules)

| field | type | default | what |
|---|---|---|---|
| `[].rule` | table | unset | Every matcher in it must match. Each is a string or a list of strings. Keys: listed above. Unset: not looked at. |
| `[].rule_any` | table | unset | One matcher in it is enough. Keys: listed above. Unset: not looked at. |
| `[].except` | table | unset | Excludes a client every matcher matches. Keys: listed above. Unset: excludes none. |
| `[].except_any` | table | unset | Excludes a client one matcher matches. Keys: listed above. Unset: excludes none. |
| `[].properties` | table | required | What a matching client gets; a property left out is awesome's choice. |
| `[].properties.x` | number | unset | Left edge, px. |
| `[].properties.y` | number | unset | Top edge, px. |
| `[].properties.width` | number | unset | Width, px. |
| `[].properties.height` | number | unset | Height, px. |
| `[].properties.border_width` | number | unset | Border width, px. |
| `[].properties.border_color` | string | unset | Border colour, `#rrggbb`. |
| `[].properties.opacity` | number | unset | 0 to 1. |
| `[].properties.floating` | boolean | unset | Float it, or keep it tiled. |
| `[].properties.ontop` | boolean | unset | Above every other client. |
| `[].properties.above` | boolean | unset | Above the normal clients. |
| `[].properties.below` | boolean | unset | Below the normal clients. |
| `[].properties.maximized` | boolean | unset | Fill the workarea. |
| `[].properties.maximized_vertical` | boolean | unset | Fill the workarea's height. |
| `[].properties.maximized_horizontal` | boolean | unset | Fill the workarea's width. |
| `[].properties.fullscreen` | boolean | unset | Cover the whole screen. |
| `[].properties.sticky` | boolean | unset | Show on every line. |
| `[].properties.hidden` | boolean | unset | Keep it off screen. |
| `[].properties.minimized` | boolean | unset | Start minimized. |
| `[].properties.urgent` | boolean | unset | Mark it urgent. |
| `[].properties.skip_taskbar` | boolean | unset | Leave it out of the tasklist. |
| `[].properties.titlebars_enabled` | boolean | unset | Give it titlebars. |
| `[].properties.size_hints_honor` | boolean | unset | Keep the size steps the app asks for. |
| `[].properties.honor_size_hints` | boolean | unset | Accepted, but awesome 4.3 does nothing with it; use `size_hints_honor`. |
| `[].properties.focus` | boolean | unset | Focus it when it appears. |
| `[].properties.raise` | boolean | unset | Raise it when it appears. |
| `[].properties.master` | boolean | unset | Accepted, but awesome 4.3 does nothing with it. |
| `[].properties.slave` | boolean | unset | Accepted, but awesome 4.3 does nothing with it. |
| `[].properties.new_tag` | boolean | unset | Open it on a new line of its own. |
| `[].properties.switch_to_tags` | boolean | unset | Switch to the line it lands on. |
| `[].properties.screen` | number or string | unset | A screen index or an output name. Unset: awesome's choice. |
| `[].properties.placement` | `"center_horizontal"`, `"center_vertical"`, `"centered"`, `"closest_corner"`, `"maximize"`, `"next_to_mouse"`, `"no_offscreen"`, `"no_overlap"`, `"under_mouse"` | unset | Where the client goes on its screen. Unset: vimado's own. |

### density

Bar height, hit targets, chrome font, gaps and borders.

- Type: string
- Values: `"normal"`, `"touch"`, `"tv"`
- Default: `"normal"`
- Restart: needed
- Guide: [Customizing vimado: Density](CUSTOMIZING.md#density)

### dmenu

Serve the palette as dmenu to `bin/vimado-dmenu`. `false`: the script falls back to dmenu or rofi.

- Type: boolean
- Default: `true`
- Restart: needed
- Guide: [Customizing vimado: dmenu](CUSTOMIZING.md#dmenu)

### dock

A client docked to a screen edge (client mode `z p`, then `h` / `j` / `k` / `l`).

- Type: table
- Default: `{ size = 1/3, snap = false }`
- Restart: needed
- Guide: [Customizing vimado: Core](CUSTOMIZING.md#dock)

| field | type | default | what |
|---|---|---|---|
| `size` | number, 0.05 to 0.95 | `1/3` | The fraction of the workarea a tiled client takes; a floating one keeps its size. |
| `snap` | boolean | `false` | Also dock a floating client the mouse drops near an edge. |

### docs

How vimado opens its own docs (`Zh`, the palette's `help`), in the `terminal`.

- Type: table
- Default: `{}`
- Restart: needed
- Guide: [Customizing vimado: Core](CUSTOMIZING.md#docs)

| field | type | default | what |
|---|---|---|---|
| `viewer` | string | unset | A pager or markdown viewer. The path goes where `%s` stands, else last. No shell runs. Unset: `$PAGER`, else `less -R`. |

### editor

The editor vimado opens, in the `terminal`: the launch letter `e`, the palette, `Zc`.

- Type: string
- Default: `"nvim"`
- Restart: needed
- Guide: [Customizing vimado: Core](CUSTOMIZING.md#terminal)

### file_manager

"Files" in the desk menu and the palette. Any command, not empty.

- Type: string
- Default: `"thunar"`
- Restart: needed
- Guide: [Customizing vimado: Core](CUSTOMIZING.md#file_manager)

### fold

Which monitoring widgets start folded (`Zf` opens them all). `false` keeps one open.

- Type: table
- Keys: `bat`, `cpu`, `gpu`, `mem`, `net`, `vol`
- Default: `{ bat = true, cpu = true, gpu = true, mem = true, net = true, vol = true }`
- Restart: needed
- Guide: [Customizing vimado: Core](CUSTOMIZING.md#fold)

### global_ink

The ink of every line not given its own.

- Type: string
- Values: `"black"`, `"blue"`, `"cyan"`, `"green"`, `"magenta"`, `"red"`, `"white"`, `"yellow"`
- Default: `"red"`
- Restart: not needed over MCP (`vimado_config_apply`)
- Guide: [Customizing vimado: Lines](CUSTOMIZING.md#global_ink)

### gtk

Theme GTK 3, GTK 4 and libadwaita apps from the theme and the ink.

- Type: boolean
- Default: `true`
- Restart: needed
- Guide: [Customizing vimado: GTK](CUSTOMIZING.md#gtk)

### gutter

The side bar. `"auto"` shows it with two or more lines that hold clients; `true` / `false` set how it starts.

- Type: boolean or string
- Values: `"auto"`
- Default: `"auto"`
- Restart: needed
- Guide: [Customizing vimado: Core](CUSTOMIZING.md#gutter)

### gutter_sections

The gutter's sections in order, each once. Those after `"taglist"` sit at its end.

- Type: list of section ids, `cells` names or `function(ctx)`
- Items: the ids in the default
- Default: `{ "launcher", "taglist", "sys", "player", "palette", "osk", "kbd", "tray", "clock" }`
- Restart: needed
- Guide: [Customizing vimado: Core](CUSTOMIZING.md#gutter_sections)

### gutter_side

The side gutter's screen edge.

- Type: string
- Values: `"left"`, `"right"`
- Default: `"left"`
- Restart: needed
- Guide: [Customizing vimado: Core](CUSTOMIZING.md#gutter_side)

### init

Your startup code: each `fn(ctx)` runs after vimado's setup, on every start and restart.

- Type: list of functions
- Default: `{}`
- Restart: needed
- Guide: [Customizing vimado: Core](CUSTOMIZING.md#init)

### insets

GUI clients sit in a tone mat, set off from terminals. `true` takes the default list, `false` draws no mat.

- Type: boolean or table
- Default: per field, below
- Restart: needed
- Guide: [Customizing vimado: Flavor toggles](CUSTOMIZING.md#insets)

| field | type | default | what |
|---|---|---|---|
| `terminals` | list of class names | `{ "Alacritty", "foot", "org.wezfurlong.wezterm", "XTerm", "st" }` | The classes that are terminals, beside the `terminal` knob's. Any case. |

### keyhint

Key hints: `true` is a strip at the bottom; a table picks a panel and what opens it.

- Type: boolean or table
- Default: `false`
- Restart: needed
- Guide: [Customizing vimado: Core](CUSTOMIZING.md#keyhint)

| field | type | default | what |
|---|---|---|---|
| `show` | `"always"`, `"key"`, `"palette"`, `"timeout"` | `"timeout"` | The strip (`always`), or the mode's keys after a wait (`timeout`), on a key (`key`) or in the palette (`palette`). |
| `timeout` | number | `600` | Milliseconds without a key, above 0. |
| `key` | string (a key that types nothing) | `"F1"` | Toggles the panel in any mode. |

### keys

Global keys. An id (its description in `Zs`) maps to another combo or `false`; a combo maps to a key path (`{ "Z", "s" }`) or to an action of yours, with the fields below.

- Type: table
- Default: unset (every key as in [KEYBINDINGS.md](KEYBINDINGS.md))
- Restart: needed
- Guide: [Customizing vimado: Keys](CUSTOMIZING.md#keys)

| field | type | default | what |
|---|---|---|---|
| `<id>.label` | string | required | The text in the keyhint, the palette and `Zs`. |
| `<id>.run` | function or string or list of strings | required | `function(ctx)`, a shell command (`sh -c`) or an argv list. |

### kitty

Theme kitty from the theme and the ink. Needs `include vimado.conf` in `kitty.conf`.

- Type: boolean
- Default: `true`
- Restart: needed
- Guide: [Customizing vimado: Kitty](CUSTOMIZING.md#kitty)

### launch

The launch letters (`s`): a letter or a role maps to a desktop ID, a shell line, an argv list or `false`.

- Type: table
- Keys: `terminal`, `files`, `web`, `mail`, `editor`, `music`
- Default: unset (the roles alone)
- Restart: needed
- Guide: [Customizing vimado: Your own letters](CUSTOMIZING.md#your-own-letters)

### launcher_cmd

A shell line `mod+r` runs instead of vimado's launcher.

- Type: string
- Default: unset (the palette lists the installed apps)
- Restart: needed
- Guide: [Customizing vimado: Core](CUSTOMIZING.md#terminal)

### layers

Floating clients are lifted and sticky ones pinned.

- Type: boolean
- Default: `true`
- Restart: needed
- Guide: [Customizing vimado: Flavor toggles](CUSTOMIZING.md#layers)

### line_rules

Route a new client to a named line, made if missing. The first rule that matches wins; one of `class`, `instance`, `role` is required.

- Type: list of rules
- Default: `{}`
- Restart: needed
- Guide: [Customizing vimado: Lines](CUSTOMIZING.md#line_rules)

| field | type | default | what |
|---|---|---|---|
| `[].class` | string or list of strings | unset | `WM_CLASS`'s class, exactly, any case. Unset: not looked at. |
| `[].instance` | string or list of strings | unset | `WM_CLASS`'s instance, exactly, any case. Unset: not looked at. |
| `[].role` | string or list of strings | unset | `WM_WINDOW_ROLE`, exactly. Unset: not looked at. |
| `[].line` | string | required | The line's name. |
| `[].pinned` | boolean | unset | Keep the line when empty. Unset: the line goes once empty. |
| `[].follow` | boolean | unset | View the line when a client goes there. Unset: the view stays. |

### long_press

A held button 1 on the chrome acts as its right click. `"auto"`: at touch and tv densities.

- Type: boolean or string
- Values: `"auto"`
- Default: `"auto"`
- Restart: needed
- Guide: [Customizing vimado: Density](CUSTOMIZING.md#long_press)

### max_lines

Lines per screen at most, a guard against runaway growth.

- Type: whole number, 1 to 100
- Default: `20`
- Restart: needed
- Guide: [Customizing vimado: Lines](CUSTOMIZING.md#max_lines)

### mcp

Let an agent see and drive the session over MCP. `true` takes the default tiers.

- Type: boolean or table
- Default: `false`
- Restart: needed
- Guide: [Customizing vimado: MCP](CUSTOMIZING.md#mcp)

| field | type | default | what |
|---|---|---|---|
| `allow` | list of tier or tool names | `{ "read", "act" }` | What the agent may use ([tiers](mcp.md)). Items: `"read"`, `"act"`, `"private"`, `"screen"`, `"danger"`, `"dev"`. |

### minimap

The gutter's minimap cells.

- Type: table
- Default: per field, below
- Restart: needed
- Guide: [Customizing vimado: Core](CUSTOMIZING.md#minimap)

| field | type | default | what |
|---|---|---|---|
| `labels` | list of rules or `function(ctx)` | `{}` | Label rules, the first match wins. Without one a cell shows the class initial. |
| `labels[].class` | string | unset | The window class, exactly, any case. Unset: `program` is required. |
| `labels[].name` | string (a Lua pattern) | unset | Searched in the title. Unset: any title. |
| `labels[].program` | string | unset | The program a `terminal` runs; without `class` and `name`. Unset: `class` is required. |
| `labels[].label` | string (1-2 columns) | required | What the cell shows. |
| `rows` | whole number, 1 or more | `2` | Rows a line's cells wrap to before `+n`. |
| `cols` | whole number, 1 to 8 | `3` | Cells a row; the gutter's width follows. |
| `marks` | boolean or function | `true` | Show a client's mark letter on its cell. |
| `line_names` | `"off"`, `"named"` | `"off"` | `named`: a line you named shows its name under its number. |

### modal

The vim-like modes. `false` leaves only the global keys that complete an action.

- Type: boolean or table
- Default: `true`
- Restart: needed
- Guide: [Customizing vimado: Modal layer](CUSTOMIZING.md#modal-layer)

| field | type | default | what |
|---|---|---|---|
| `key` | string (a combo) | unset | Enters normal mode. Unset: `modkey` + `semicolon`. |
| `reveal` | boolean | `true` | Raise the bars over a fullscreen client while a mode holds. |
| `bar_edge` | boolean | `true` | The focused screen's bar edge takes the mode's colour. |

### mode_keys

Your own keys in vimado's modes: a mode maps keys to actions, or to sub-states (`{ label, <key> = ... }`).

- Type: table
- Keys: `client`, `media`, `normal`, `pointer`, `visual`
- Default: unset (vimado's keys alone)
- Restart: needed
- Guide: [Customizing vimado: Keys](CUSTOMIZING.md#mode_keys)

| field | type | default | what |
|---|---|---|---|
| `<mode>.<key>.label` | string | required | The text in the keyhint, the palette and `Zs`. |
| `<mode>.<key>.run` | function or string or list of strings | required | `function(ctx)`, a shell command (`sh -c`) or an argv list. |
| `<mode>.<key>.global` | string (a combo) or `false` | unset | The action's global combo; `false` for none. Unset: normal mode's root keys get `mod` + the key. |

### modes

Whole modes of your own, by name.

- Type: table
- Default: unset (vimado's modes alone)
- Restart: needed
- Guide: [Customizing vimado: Keys](CUSTOMIZING.md#modes)

| field | type | default | what |
|---|---|---|---|
| `<name>.label` | string | unset | The word on the bar's chip and in the keyhint. Unset: the mode's name. |
| `<name>.enter` | string or list of key names | required | A combo, or a key path under normal mode (`{ "Z", "m" }`). |
| `<name>.timeout` | number | unset | Seconds without a key before the mode leaves, above 0. Unset: it stays until Escape. |
| `<name>.keys` | table | required | Actions and sub-states, as in `mode_keys`. |
| `<name>.keys.<key>.label` | string | required | The text in the keyhint, the palette and `Zs`. |
| `<name>.keys.<key>.run` | function or string or list of strings | required | `function(ctx)`, a shell command (`sh -c`) or an argv list. |
| `<name>.keys.<key>.exit` | boolean | unset | Leave the mode after the action. Unset: the mode stays. |

### modkey

The modifier vimado's keys start with: `Mod4` is Super, `Mod1` Alt.

- Type: string
- Default: `"Mod4"`
- Restart: needed
- Guide: [Customizing vimado: Core](CUSTOMIZING.md#modkey)

### notifications

Per-app notification rules, and a toast template per skin.

- Type: table
- Values of `rules[].urgency`, `rules[].preset`: `"critical"`, `"low"`, `"normal"`
- Default: `{ rules = {}, template = {} }`
- Restart: needed
- Guide: [Customizing vimado: Notifications](CUSTOMIZING.md#notifications)

| field | type | default | what |
|---|---|---|---|
| `rules` | list of rules | `{}` | The first rule whose matchers all hold wins; one without matchers matches every toast. |
| `rules[].app` | string | unset | Matcher. The sender's app name, exactly (`notify-send -a`). vimado's own toasts have none. Unset: any. |
| `rules[].title` | string (a Lua pattern) | unset | Matcher. Searched in the title. Unset: any. |
| `rules[].urgency` | one of the values above | unset | Matcher. The D-Bus hint; `normal` when the sender sets none. Unset: any. |
| `rules[].preset` | one of the values above | unset | Effect. The look and default timeout of that urgency; `critical` stays until clicked. Unset: the sender's urgency. |
| `rules[].ink` | `"black"`, `"blue"`, `"cyan"`, `"green"`, `"magenta"`, `"red"`, `"white"`, `"yellow"` | unset | Effect. The toast's accent (dot, ✦, critical frame; nahui's edge and tile). Unset: the look's own. |
| `rules[].timeout` | number, 0 or more | unset | Effect. Seconds on screen; `0` stays. Unset: the sender's or the preset's. |
| `rules[].ignore` | boolean | unset | Effect. Drop the toast; the sender still gets an id. Unset: it shows. |
| `template` | table | `{}` | By skin, a `function(ctx)` that returns the toast's widget, or `nil` for vimado's. Keys: `manga`, `nahui`. |

### osk

The on-screen keyboard (`Zk`).

- Type: table
- Default: `{ enabled = true, layout = "terminal" }`
- Restart: needed
- Guide: [Customizing vimado: On-screen keyboard](CUSTOMIZING.md#on-screen-keyboard)

| field | type | default | what |
|---|---|---|---|
| `enabled` | boolean | `true` | `false` drops the toggle, the palette row and the bar button. |
| `layout` | `"terminal"` | `"terminal"` | vimado's own keyboard's layout. |
| `cmd` | string or list of strings | unset | An external keyboard instead: a program name or an argv list. Unset: vimado's own keyboard. |

### palette

The command palette.

- Type: table
- Default: per field, below
- Restart: needed
- Guide: [Customizing vimado: Core](CUSTOMIZING.md#palette)

| field | type | default | what |
|---|---|---|---|
| `lua` | boolean | `true` | The `lua <chunk>` and `= <expr>` queries run Lua inside awesome. |
| `shell` | boolean | `true` | The `!<command>` and `term <command>` queries. |
| `launcher_run` | boolean | `false` | Enter on launcher text that matches nothing runs it by `sh -c`. |
| `view` | `"grid"`, `"list"` or table | `{ launcher = "grid" }` | Pick lists as rows or as a grid of cells: one string for all, or a table by source. A source left out keeps its default; `dmenu` and `media` are lists. Keys: `dmenu`, `launcher`, `media`. |

### power

The power dialog's shell commands, and the idle and battery actions. Logout always runs `awesome.quit()`.

- Type: table
- Default: per field, below
- Restart: needed
- Guide: [Customizing vimado: Core](CUSTOMIZING.md#power)

| field | type | default | what |
|---|---|---|---|
| `lock` | string | `"loginctl lock-session"` | Locks the session. |
| `suspend` | string | `"systemctl suspend"` | Suspends; `suspend_after` and `critical_action` run it too. |
| `reboot` | string | `"systemctl reboot"` | Restarts the machine. |
| `shutdown` | string | `"systemctl poweroff"` | Powers off; `critical_action = "poweroff"` runs it too. |
| `idle` | whole number, 0 or more | `600` | Seconds of inactivity before the session locks; `0` never. |
| `blank` | whole number, 0 or more | `900` | Seconds of inactivity before the screen turns off; `0` never. |
| `suspend_after` | whole number, 0 or more | `0` | Seconds after the idle lock before `suspend` runs; `0` never. Needs `idle` above 0. |
| `critical_action` | `"hibernate"`, `"poweroff"`, `"suspend"` or `false` | `"suspend"` | What runs once the battery is below `battery.critical`. |

### qt

Theme Qt 6 apps through qt6ct. Needs `QT_QPA_PLATFORMTHEME=qt6ct` in the session.

- Type: boolean
- Default: `false`
- Restart: needed
- Guide: [Customizing vimado: Qt](CUSTOMIZING.md#qt)

### reload_on_save

Restart awesome when `config.lua`, or a module it required, is saved and validates.

- Type: boolean
- Default: `false`
- Restart: needed
- Guide: [Customizing vimado: Core](CUSTOMIZING.md#reload_on_save)

### rules

Raw awful rules, after `client_rules`. Only their shape is checked; prefer `client_rules`.

- Type: list of rules
- Default: `{}`
- Restart: needed
- Guide: [Customizing vimado: Lines](CUSTOMIZING.md#rules)

| field | type | default | what |
|---|---|---|---|
| `[].rule` | table | unset | Every matcher must match. Unset: not looked at. |
| `[].rule_any` | table | unset | One match is enough. Unset: not looked at. |
| `[].except` | table | unset | Excludes a full match. Unset: excludes none. |
| `[].except_any` | table | unset | Excludes any match. Unset: excludes none. |
| `[].properties` | table | unset | What a matching client gets. Unset: sets none. |
| `[].callback` | function | unset | `function(c)`, run guarded. Unset: none runs. |

### scratch

Scratchpads: single windows a key shows and hides (`` ` `` then the entry's `key`).

- Type: table
- Default: unset (no scratchpads)
- Restart: needed
- Guide: [Customizing vimado: Scratchpads](CUSTOMIZING.md#scratchpads)

| field | type | default | what |
|---|---|---|---|
| `<name>.key` | string (one character) | required | The key after `` ` ``. |
| `<name>.cmd` | string | required | Run without a shell (quotes group words); `%line` is the line's label. |
| `<name>.class` | string | unset | Also claim a window by its class; with `instance`, both must match. Unset: the spawned window alone. |
| `<name>.instance` | string | unset | Also claim a window by its instance. Unset: the spawned window alone. |
| `<name>.placement` | `"bottom"`, `"center"`, `"top"` | `"top"` | Where it shows, centred horizontally. |
| `<name>.width` | number | `1` | Above 0. Up to `1`: a fraction of the workarea; above: px, scaled with density and DPI. |
| `<name>.height` | number | `0.4` | As `width`. |
| `<name>.sticky` | boolean | `true` | On every line; `false` moves it to the current line when shown. With `per_line` it starts as `false`. |
| `<name>.ontop` | boolean | `true` | Above tiled windows. |
| `<name>.opacity` | number, up to 1 | unset | Above 0. Unset: opaque, or what the app sets. |
| `<name>.per_line` | boolean | `false` | One instance per line, keyed by its label. |
| `<name>.hide_on_unfocus` | boolean | `true` | Hide it when another window takes the focus; its key shows it again. |

### screenshot_cmd

A shell command that replaces Print's action.

- Type: string
- Default: unset (Print saves a region)
- Restart: needed
- Guide: [Customizing vimado: Core](CUSTOMIZING.md#screenshot_cmd)

### scroll

The scroll layout's column strip.

- Type: table
- Default: per field, below
- Restart: needed
- Guide: [Customizing vimado: Scroll layout](CUSTOMIZING.md#scroll-layout)

| field | type | default | what |
|---|---|---|---|
| `edge` | `"cut"`, `"tabs"` | `"tabs"` | `tabs`: whole columns only, a tab where more are hidden; `cut`: a column may straddle the edge (one screen only). |
| `widths` | list of fractions above 0, up to 1 | `{ 1/3, 0.5, 2/3 }` | The column widths `z H` / `z L` step through. |
| `sidescrolloff` | whole number, 0 or more | `0` | Columns kept visible beside the focused one. |

### show_margin_notes

The page mark in the top-right margin (manga).

- Type: boolean
- Default: `false`
- Restart: needed
- Guide: [Customizing vimado: Flavor toggles](CUSTOMIZING.md#show_registration)

### show_registration

Print registration marks in the screen corners (manga).

- Type: boolean
- Default: `false`
- Restart: needed
- Guide: [Customizing vimado: Flavor toggles](CUSTOMIZING.md#show_registration)

### show_toast

The "ink loaded" toast at startup.

- Type: boolean
- Default: `true`
- Restart: needed
- Guide: [Customizing vimado: Flavor toggles](CUSTOMIZING.md#show_toast)

### tasklist

The names on the bar's tasks and tabs.

- Type: table
- Default: `{ max_chars = 12 }`
- Restart: needed
- Guide: [Customizing vimado: Core](CUSTOMIZING.md#tasklist)

| field | type | default | what |
|---|---|---|---|
| `max_chars` | whole number, 2 or more | `12` | Characters an unfocused client's name is cut to, an ellipsis last. |

### terminal

The terminal vimado starts (`mod+enter`) and runs programs in. Its program's name is the class vimado takes for a terminal.

- Type: string
- Default: `"kitty"`
- Restart: needed
- Guide: [Customizing vimado: Core](CUSTOMIZING.md#terminal)

### terminal_cwd

A new terminal starts in the focused terminal's working directory, else in `$HOME`.

- Type: boolean
- Default: `true`
- Restart: needed
- Guide: [Customizing vimado: Core](CUSTOMIZING.md#terminal_cwd)

### terminal_names

Name a `terminal` window by the program running in it, read from its title: in the minimap, the bar's tabs and chips, the windows list and unnamed lines.

- Type: boolean
- Default: `true`
- Restart: needed
- Guide: [Customizing vimado: Core](CUSTOMIZING.md#terminal_names)

### theme

The palette. The id's prefix picks the skin (manga, nahui); a table is a day / night pair.

- Type: string or table
- Values: `"manga-kami"`, `"manga-kuro"`, `"manga-sakura"`, `"manga-shiro"`, `"manga-yami"`, `"manga-yoru"`, `"nahui-aero"`, `"nahui-midnight"`, `"nahui-paper"`, `"nahui-vaporwave"`, `"nahui-vivid"`, `"nahui-vivid-light"`
- Default: `"manga-kami"`
- Restart: needed
- Guide: [Customizing vimado: Themes](CUSTOMIZING.md#themes)

| field | type | default | what |
|---|---|---|---|
| `day` | one of the values above | required | The theme by day. |
| `night` | one of the values above | required | The theme by night. |
| `at` | table | unset | When each starts, local time. Unset: only `Zt` and `bin/vimado-theme` switch. |
| `at.day` | string (`"HH:MM"`) | required | Start of the day theme. |
| `at.night` | string (`"HH:MM"`) | required | Start of the night theme; not the same time. |
| `defer` | `"idle"` or table or `false` | unset | Hold a scheduled switch: `"idle"` until the idle lock. Needs `at`. Unset: it switches on time. |
| `defer.idle` | whole number, 1 to 3600 | required | Seconds without input to wait for. |

### titlebar

A client's titlebars.

- Type: table
- Default: per field, below
- Restart: needed
- Guide: [Customizing vimado: Core](CUSTOMIZING.md#titlebar)

| field | type | default | what |
|---|---|---|---|
| `foot` | boolean | `false` | A second bar under each client with its class, layout and property glyphs. |
| `props` | list of property ids | `{ "master", "floating", "docked", "sticky", "ontop", "maximized", "fullscreen", "frozen", "marked", "scratch", "agent" }` | The glyphs that may show, each once; `{}` shows none. They draw in vimado's order. Items: the ids in the default. |

### titlebars_on_tiled

`true`: titlebars on tiled clients and the old tasklist. `false`: bar tabs, the focused one the titlebar.

- Type: boolean
- Default: `false`
- Restart: not needed over MCP (`vimado_config_apply`)
- Guide: [Customizing vimado: Flavor toggles](CUSTOMIZING.md#titlebars_on_tiled)

### wallpaper_images

The image of each wallpaper mode: a path, or a table that rotates a directory. `false` drops one.

- Type: table
- Values of `panel.order`, `full.order`: `"name"`, `"random"`
- Default: per field, below
- Restart: not needed over MCP (`vimado_config_apply`)
- Guide: [Customizing vimado: Wallpaper modes](CUSTOMIZING.md#wallpaper_images)

| field | type | default | what |
|---|---|---|---|
| `panel` | string or table | `"wallpapers/cat-warrior.svg"` | The framed image. Relative paths start at the checkout, `~/` at `$HOME`. |
| `panel.dir` | string | required | The directory whose images rotate. |
| `panel.portrait` | string | unset | The directory for screens taller than wide. Unset: `dir` serves every screen. |
| `panel.interval` | whole number, 5 or more | `60` | Seconds between images. |
| `panel.order` | one of the values above | `"random"` | `random` never shows the same image twice in a row. |
| `panel.recursive` | boolean | unset | Search subfolders too. Unset: only the top level is listed. |
| `full` | string or table | `"wallpapers/city.svg"` | The full-bleed image, as `panel`. |
| `full.dir` | string | required | The directory whose images rotate. |
| `full.portrait` | string | unset | The directory for screens taller than wide. Unset: `dir` serves every screen. |
| `full.interval` | whole number, 5 or more | `60` | Seconds between images. |
| `full.order` | one of the values above | `"random"` | `random` never shows the same image twice in a row. |
| `full.recursive` | boolean | unset | Search subfolders too. Unset: only the top level is listed. |

### wallpaper_ink_print

Print the image in ink: grayscale and contrast (manga).

- Type: boolean
- Default: `true`
- Restart: needed
- Guide: [Customizing vimado: Wallpaper modes](CUSTOMIZING.md#wallpaper_ink_print)

### wallpaper_mode

`pattern`: paper noise and halftone, no image; `panel`: the image framed on the desk; `full`: the image full bleed.

- Type: string
- Values: `"full"`, `"panel"`, `"pattern"`
- Default: `"pattern"`
- Restart: not needed over MCP (`vimado_config_apply`)
- Guide: [Customizing vimado: Wallpaper modes](CUSTOMIZING.md#wallpaper_mode)

### wallpaper_sfx

The big sound-effect word on the wallpaper (manga). `wallpaper_sfx_jp` holds its kana.

- Type: string
- Default: `"ZAWA ZAWA"`
- Restart: not needed over MCP (`vimado_config_apply`)
- Guide: [Customizing vimado: Wallpaper SFX](CUSTOMIZING.md#wallpaper-sfx)

### wallpaper_sfx_jp

Sound-effect word to kana. Your pairs are added; `false` drops one.

- Type: table
- Default: `{ DOON = "ドーン", ["KATA KATA"] = "カタカタ", ["KIRA KIRA"] = "キラキラ", SHIIN = "シーン", ["ZAWA ZAWA"] = "ザワザワ" }`
- Restart: needed
- Guide: [Customizing vimado: Wallpaper SFX](CUSTOMIZING.md#wallpaper-sfx)

### warn_notify_owner

Warn when another daemon owns the notification D-Bus name. `false` for a deliberate dunst or mako setup.

- Type: boolean
- Default: `true`
- Restart: needed
- Guide: [Customizing vimado: Flavor toggles](CUSTOMIZING.md#warn_notify_owner)

### wibar

The top bar.

- Type: table
- Items of `left`, `center`, `right`: `"launcher"`, `"aux"`, `"taglist"`, `"layout"`, `"mode"`, `"reg"`, `"hint"`, `"tasks"`, `"ctls"`, `"sys"`, `"tray"`, `"palette"`, `"osk"`, `"kbd"`, `"agent"`, `"ai"`, `"clock"`
- Default: per field, below
- Restart: needed
- Guide: [Customizing vimado: Core](CUSTOMIZING.md#wibar)

| field | type | default | what |
|---|---|---|---|
| `left` | list of cell ids, `cells` names or `function(ctx)` | `{ "launcher", "aux", "taglist", "layout", "mode", "reg" }` | The left cells in order. Each id once across the three lists. Items: listed above. |
| `center` | list of cell ids, `cells` names or `function(ctx)` | `{ "hint", "tasks", "ctls" }` | The middle cells; `"tasks"` goes only here and takes the free width. Items: listed above. |
| `right` | list of cell ids, `cells` names or `function(ctx)` | `{ "sys", "tray", "palette", "osk", "kbd", "agent", "ai", "clock" }` | The right cells. Items: listed above. |
| `focus_edge` | boolean | `true` | With two or more screens, mark the focused one's bar. |
| `clock_format` | string (a strftime format, not empty) | `"%d %b %H:%M"` | The manga clock's text after the weekday chip. |
| `tasklist_min` | whole number, 0 or more | `2` | With `titlebars_on_tiled`, hide the tasklist below this many clients; `0` always shows it. |

### zen

Zen mode (`Zz`): the bars hide and each client keeps a slim title strip.

- Type: table
- Default: per field, below
- Restart: needed
- Guide: [Customizing vimado: Core](CUSTOMIZING.md#zen)

| field | type | default | what |
|---|---|---|---|
| `on` | boolean | `false` | Start in zen. |
| `scope` | `"global"`, `"line"` | `"global"` | One flag for every screen, or one per line. |
| `titlebar` | `"bottom"`, `"top"` | `"top"` | The strip's side. |
| `size` | whole number, 4 to 64 | `14` | The strip's height in px, scaled with density and DPI. |

<!-- gen:config:knobs:end -->

## Retired and renamed

These still load, with a notification.

<!-- gen:config:retired:start -->
| old | now |
|---|---|
| `aux_bar` | renamed: [`gutter`](#gutter) |
| `theme = "nahui-forest"` | renamed: `"nahui-vivid"` |
| `theme = "nahui-forest-light"` | renamed: `"nahui-vivid-light"` |
| `app_tags` | ignored: lines are dynamic; line_rules route apps to named lines |
| `tag_inks` | ignored: every line takes global_ink |
| `tags` | ignored: lines are dynamic; line_rules name them |
<!-- gen:config:retired:end -->
