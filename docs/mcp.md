# MCP: let an agent see and drive your vimado session

vimado can serve [MCP](https://modelcontextprotocol.io) tools to an agent such as Claude Code: list
windows, tags and screens, read vimado's state (theme, inks, layouts, wallpapers), its log, design
tokens and contrast, focus, move and retag windows, switch tags and layouts, open vimado's chrome,
and change live config. Off by default. Design and trade-offs: ADRs 0004 and 0005 on branch
`docs/adr`.

## Setup

1. Install `socat` (the stdio bridge); `gtk3` too for screenshots (the `screen` tier and the dev
   tier's `screenshot_diff`), and ImageMagick 7 for `screenshot_diff`.
2. Enable it in `~/.config/vimado/config.lua` and restart awesome:
   ```lua
   return { mcp = true }
   ```
3. Register the bridge with your MCP client, e.g. Claude Code:
   ```sh
   claude mcp add vimado -- /path/to/vimado/bin/vimado-mcp     # after make install: -- vimado mcp
   ```

`bin/vimado-mcp` connects to the socket of `$DISPLAY` (or `-d :N` for a nested Xephyr session).
The socket is `$XDG_RUNTIME_DIR/vimado/mcp-<display>.sock`; awesome's stderr (your session log)
gets one line per call: `vimado: mcp: call list_windows` (tool and argument names, never values).

## What the agent may do

Tools come in tiers; `mcp.allow` lists tiers and/or single tool names:

```lua
mcp = { allow = { "read", "act" } }            -- what `mcp = true` means
mcp = { allow = { "read" } }                    -- look, don't touch
mcp = { allow = { "read", "act", "private" } }  -- plus notifications, titles, the track
mcp = { allow = { "read", "act", "screen" } }   -- plus screenshots
```

<!-- gen:mcp:tiers:start -->
| tier | tools | default |
|------|-------|---------|
| `read` | `list_windows`, `list_tags`, `list_screens`, `vimado_state`, `vimado_config_validate`, `vimado_log`, `vimado_tokens`, `vimado_contrast`, `vimado_widget_tree`, `vimado_widgets_state`, `list_keys`, `list_rules`, `session_state`; the [resources](#resources) | on |
| `act` | `focus_window`, `move_window`, `resize_window`, `move_to_tag`, `view_tag`, `set_layout`, `add_tag`, `delete_tag`, `vimado_ui`, `vimado_notify`, `vimado_config_apply` | on |
| `private` | `list_notifications`; window titles and the player's track in the read tools ([withheld fields](#withheld-fields)) | off: messages, login codes, mail subjects, URLs |
| `screen` | `screenshot` (screen, wibar, sidebar or one window, PNG) | off: the screen can show secrets |
| `danger` | `kill_window` (thaws a [frozen](KEYBINDINGS.md#global-keys) client first, or it could not answer the close), `spawn` (an argv list, no shell) | off: data loss, arbitrary programs |
| `dev` | `set_screen_size`, `vimado_restart`, `spawn_test_client`, `send_keys`, `screenshot_diff` (its diff image only with `screen` too; otherwise the changed fraction alone), `fake_screen` | off, and only in a [nested session](#dev-tier-nested-sessions-only) |
<!-- gen:mcp:tiers:end -->

There is no eval tool in any tier, and a spec (`spec/mcp/rules_spec.lua`) fails if a tool's source
evals, runs a shell or writes a file. The exceptions are in `vimado/mcp/tools/dev.lua`, which
writes only to fixed paths per display, never one from the agent: `vimado_restart`'s overlay, and
`screenshot_diff`'s captures and snapshots
([ADR 0008](https://github.com/vimado/vimado/blob/docs/adr/0008-dev-tier-restart-overlay-and-binding-keys.md)). An unknown tier or tool name makes the config fail to load,
like any other bad key.

With `mcp` on, the top bar shows an **agent** cell, so control of your session is never
invisible. It uses its own `agent` colour (`danger` for a refusal), never the ink, accent or vimado
AI's colour, so it can't pass for vimado's own chrome:

| state | when | manga | nahui |
|---|---|---|---|
| listening | socket up, no agent | a dim `⇄` | a hollow ring |
| connected | 1+ agents | inverted `⇄ agent` chip (`×2` with two) | blue dot, `Agent` |
| acting | an act, screen or danger call, for 1.2s after the last | the verb: `⇄ move` | the verb, the dot pulses |
| denied | a refused call, for 4s | red `⇄ denied` chip | red dot, `Denied` |
| mcp error | the socket didn't start, until restart | red `⇄ mcp error` chip | red dot, `MCP error` |

A client that connects without finishing the MCP handshake (a health check) doesn't count as an
agent. Hovering the cell shows how many agents, what `mcp.allow` permits and the last tool called
(names only, never arguments). Read calls don't change the state. What the bar can't show is
acknowledged where it happens: a window an act call moves, resizes, retags or focuses gets a blue
border for 800ms (the focused window keeps its focus border); `kill_window` and `spawn` always
show a toast naming the program; a refused call shows an alert toast, and refusals within 10s
merge into one with a count. `vimado_state` reports the cell's state as `agent`.

### Withheld fields

Some read tools show text other programs wrote for your eyes. Without the `private` tier itself in
`mcp.allow` (naming `list_notifications` alone grants only that tool) vimado leaves it out and says
so:

- `list_windows` (and the window the `act` tools answer with): no `title`; the result has
  `withheld: ["title"]`. Titles hold mail subjects, browser URLs and, with a shell that titles the
  terminal, the command you typed. Ids, classes and geometry stay: they are what the act tools need.
  A window also carries `mark` (its letter marks, `vimado/marks`) and `marked` (the client-mode mark,
  #806); both survive a restart.
- `vimado_widget_tree`: a node that paints a window title (the manga tasklist's focused title, the
  nahui bar title, both skins' titlebars) or the player's track has `withheld: true` and no `text`;
  its geometry, font and colours stay. A side bar line's `cells` node is self-drawn: its `text` reads
  the cells as `HA/f` (label/class initial), `k` (an initial), `*` after the focused one, `^` before a
  raised (floating) one and `+n`; labels come from `minimap.labels` rules, never from the titles they match.
- `vimado_widgets_state`: the player cell's `output` (the track) is replaced by `withheld: true`.

## Live config

`vimado_config_apply` takes the same keys as `config.lua` and runs them through the same validation,
but only keys that can change without a restart (`settings.LIVE`): `global_ink`,
`wallpaper_mode`, `wallpaper_images`, `wallpaper_sfx`, `titlebars_on_tiled`. Anything else
(theme, density, keys, `mcp` itself) is refused with "needs a restart". Changes live in memory
only: the agent can't write your `config.lua`, and a restart reverts them. `vimado_notify`
notifications are labelled `agent`, so they can't pass as vimado's own.

Tags are the document's dynamic lines (ADR 0015). `add_tag {name?, layout?, screen?}` appends
an empty line on a screen (default: the focused one; up to `max_lines`; `name` as `:rename`,
layout scroll, on a portrait screen too); `delete_tag {tag, screen?}` removes one only if no
window is on it, never a screen's last line. Later lines move up an index. `list_tags` and
`vimado_state` give each line's `label` (`2 firefox`) and `name` (absent when unnamed).

`vimado_ui` opens and hides chrome an agent can't reach with keys: the launcher, command palette,
desk menu, power dialog, the gutter, the layout switcher (the Mod+Space popup, without the
keygrabber that waits for Mod's release) and the OSD card (`kind`, `level`, `muted` as given; no
mixer or backlight is touched, so a nested session can't change the host's volume). Those two stay
up until `hide`. The key hint has no entry: it shows itself on an empty desk when `keyhint` is on.

`vimado_notify {text, title?, preset?, actions?, icon?}` uses naughty's `low`, `normal` and
`critical` presets (an agent's critical one closes after 30 s; an app's stays until clicked), up to
3 action buttons and an icon *name* looked up in `/usr/share/pixmaps` and `hicolor`; paths are
refused. A click logs `vimado_notify: action N clicked` to `vimado_log`, N being the label's position
in the agent's list: awesome 4.3 lays the buttons out in hash order, so on screen they may not
follow it. `osd`'s `muted` is for `kind = "volume"` only. The layout switcher and OSD that
`vimado_ui` holds up close when the last agent disconnects; `vimado_state.held` says what is up;
`vimado_state.palette_open` says whether the command palette is, and `vimado_state.osk` says
whether vimado's on-screen keyboard is up and a key is held (`pressed`, `repeating`).

## Modal state

With `modal` on (see CUSTOMIZING), `vimado_state.modal` (read tier) reports the running mode, and is absent
when none runs: `mode`, `mode_label` (the root keytable's), `label` (the current table's, so a sub-state's),
`pending` (the count and keys typed so far, `"3g"`), `count`, `keys` (the pending sub-state keys) and
`help` (`{ key, label, sub, global }` rows for what the current table offers; `global` is the combo
bound for that entry after the `keys` knob, as `list_keys` prints it (`Mod4+j`), and absent when there
is none). While a mode holds, the global keys still run: a combo the
current table doesn't bind passes through to its global. Nothing is injected: tests drive
keys with `xdotool` (see `spec/mcp/integration/run.sh`), `send_keys` stays a dev tool with its own allow-list.

## Log, tokens, contrast

- `vimado_log {lines?, level?}`: vimado's own recent log lines, oldest first, from a 500-line ring in
  awesome: startup errors, runtime Lua errors (`debug::error`), warnings
  (`gears.debug.print_warning`), the audit lines above and the modal layer's `enter`/`exit` lines
  (source `modal`; keys are not logged). Lines are clipped; error text can quote
  window titles, so it is untrusted data like them. Two warnings are cut here and keep their text
  on stderr: naughty's no-screen warning loses the notification's title and text, and vimado AI's
  "not valid JSON" / "missing 'type'" warnings lose the reply excerpt (it echoes your chat).
- `vimado_tokens {theme?}`: a theme's role colours; for the live theme (the default) the colours as
  painted, the fonts and the metrics after density and skin.
- `vimado_contrast {theme?}`: the WCAG 2.x ratio of a theme's text pairs (`vimado/contrast.lua`),
  worst first, with AA (4.5:1) and AA-large (3:1) flags on the unrounded ratio. `painted` pairs
  are what the chrome draws (`where` names it, e.g. `sidebar: idle tag name`); `tokens` pairs are
  the design tokens' own `X_fg`/`X_bg`, which may not be painted.

## Widgets, watchers, keys, rules

- `vimado_widget_tree {bar, screen?, window?, position?, id?}`: the widget hierarchy of the top bar
  (`wibar`), the side bar (`sidebar`) or a window's vimado titlebar (`titlebar`: the focused window,
  or `window`; `top` or `bottom`). Per node: widget name, declarative id, x/y/width/height inside
  the bar, and text, font, fg, bg where the widget has them (colours `#rrggbb`, `#rrggbbaa` when
  translucent, `pattern` for gradients). `id` returns only the first subtree
  with that id (e.g. `num`, a side bar tag number). At most 400 nodes (`truncated`); text is
  clipped and untrusted; window titles and the track are [withheld](#withheld-fields) without the
  `private` tier. Reads awesome 4.3's
  private `_widget_hierarchy`, so a bar that was never drawn says "not drawn yet"; a titlebar
  hidden since the window appeared returns `visible: false` and no nodes. `screen` is for
  `wibar`/`sidebar`, `window` and `position` for `titlebar`; any other mix is refused.
- `vimado_widgets_state`: each polling cell (side bar cpu, mem, gpu, net, vol, the player; the nahui
  top bar's `sys`; cpu, mem, net and `sys` read `/proc` in-process; a hidden gutter's cells are
  paused, so their runs stop): command,
  interval, runs, last time, last output, error (stderr, else a non-zero exit). Fed by
  `vimado/widgets/watchers.lua`, which a new polling cell joins with `watchers.add` and
  `handle:report(stdout, stderr, reason, code)`. Output is other programs' stdout: untrusted. The
  player's output is [withheld](#withheld-fields) without the `private` tier.
- `list_keys`: every `awful.key` with combo, description and group, scoped `global`, `client`,
  `both` (the combo is installed in both scopes) or `other` (built, never installed), plus
  `conflicts`: combos bound twice in one scope, and every `both` combo as `global+client` (X
  activates the grab nearest the root: the global binding wins, the client one never fires).
  A binding a mode keytable exports (every vimado key: [KEYBINDINGS.md](KEYBINDINGS.md#one-source))
  carries `modal`, `{ mode, keys }`: the mode keys it feeds (ADR 0016: `mod+j` has
  `{ mode = "normal", keys = { "j" } }`, `mod+3` has `{ mode = "normal", keys = { "3", "G" } }`).
- `list_rules`: the client rules in order: matchers, properties (functions and objects by type
  only) and whether a callback runs.

While an agent is connected, log lines at `error` and above are also pushed as MCP logging
notifications; the client can change the level with `logging/setLevel`. Same gate as `vimado_log`.

## Notifications, session

- `list_notifications {limit?, active?}` (`private` tier, or name the tool in `mcp.allow`): the last
  50 notifications, newest first: vimado's own and those sent over D-Bus. Per notification: id, app, title, text, preset (`low`, `normal`,
  `critical`, or `custom`), action names, icon (whether it has one), timeout, the screen it showed
  on, time, `updates` (D-Bus replaces, which keep the id), `active` (naughty still shows it) and
  `closed` (`expired`, `dismissed_by_user`, `dismissed_by_command`, ...). `daemon` is
  `notifications.owner_state()`: whether vimado owns `org.freedesktop.Notifications` (`vimado`, `other`
  with pid and comm, `unknown`); absent until the startup check answers. Recording starts at vimado
  start, only when `mcp.allow` grants the tool: otherwise nothing is kept. Titles, text and app
  names come from other programs: untrusted.
- `session_state`: `systemd.units`, the load, active and sub state and result of each unit file
  in `systemd/user/` (`not-found` when not installed); `xrdb.dpi`, the `Xft.dpi` resource (absent
  when unset); `xrandr`, the screen's current size and each output (connected, primary, geometry,
  mm, mode, rate, preferred mode); on somewm `wlr_randr` instead (`wlr-randr --json`: the same
  fields, geometry in logical px, plus `enabled`, `scale` and `transform`). A section whose command
  failed holds only `error` (e.g. no user manager on the bus).

## Resources

With the `read` tier itself in `mcp.allow` (a read tool named alone doesn't grant them), the
server offers fixed MCP resources, read from the checkout:

| uri | what |
|-----|------|
| `vimado://docs/mcp.md` | this page |
| `vimado://docs/CONFIG.md` | every config key: type, values, default |
| `vimado://docs/CUSTOMIZING.md` | the guides to them |
| `vimado://docs/API.md` | `vimado.api`, for user modules |
| `vimado://tokens` | the design tokens of all themes, JSON |

## Dev tier: nested sessions only

Tools that reshape the session for testing vimado are in the `dev` tier. They are served only when
`mcp.allow` names them **and** awesome runs with `VIMADO_NESTED=1`, which `bin/test-xephyr.sh` and the
integration tests set. Your `config.lua` serves both the real and the nested session, so in the
real one the dev tools are just left out (with a warning in the log), not an error. The agent can't
set awesome's environment.

- `set_screen_size {width, height}`: `xrandr -s` on the nested screen, to test the bars'
  breakpoints and orientation. Only sizes the server lists (Xephyr: 1600x1200 down to 800x600,
  and 480x640 for portrait); read the result back with `list_screens`. On somewm a custom mode
  for the primary screen's output (`wlr-randr --output <name> --custom-mode WxH`), any size.
- `vimado_restart {overlay?}`: restart awesome with a session-only overlay over `config.lua`, for
  keys that need a restart: `theme`, `density`, the `tags` list, `gutter`, `keyhint` and the other
  looks (`settings.RESTART_KEYS`, an allow-list). Every other key is refused: those that run commands
  (`power`, `terminal`, `editor`, `file_manager`, `launcher_cmd`, `screenshot_cmd`), grant the agent more
  (`mcp`, `ai`), rebind keys (`modkey`, `modal`) or write outside the session (`kitty`, `gtk`, `qt`), and
  `warn_notify_owner`. The overlay is JSON in `$XDG_RUNTIME_DIR/vimado/overlay-<display>.json`
  (0600), read at startup only with `VIMADO_NESTED=1`, so a leftover file can't reshape your real
  session; `vimado_restart` without `overlay` removes it, and `bin/test-xephyr.sh` removes it before
  a fresh session. The MCP connection drops with the restart: reconnect, and `vimado_state.overlay`
  lists the overlay's keys in effect (minus any `setup{}` opts override). The handler validates it
  against defaults and `config.lua`, what the restart layers it on, not the live config.
- `spawn_test_client {class, name?, floating?, urgent?}`: a dummy window with that WM_CLASS (an
  xterm running `true` under `-hold`: no shell to type into), to test rules, line labels,
  urgent and floating borders and titlebars. Answers with the window id once vimado manages it.
- `send_keys {keys}`: runs keybindings by combo, as `list_keys` prints them (`Mod4+#11` is mod+2).
  It emits the binding's own `press`/`release`, never X input (`root.fake_input`), so it can't type
  into an app, a prompt, rofi or a password field. It runs only what an allow-list
  (`keymap.SEND`) names: view changes (lines, layouts) anytime, and bindings that move the cursor
  over the clients or act on the focused one (`mod+l`, `mod+tab`, move to tag...) only while a
  `spawn_test_client` window has focus; focus is checked before each combo. Refused: `launcher`
  bindings (they start programs: that is `spawn`, in `danger`), `media` ones (they would change the
  host's volume or brightness), vimado AI's prompt, the `modal` group (mode entries and the globals
  that open keys, `mod+w`, `mod+t`: a keygrabber `send_keys` can't reach), the changes (cut, put,
  join, undo, `.`), restart and quit,
  a combo bound twice, and any binding without a decision (a spec fails on those). What it doesn't test is the X keycode
  path (grabs, modifier maps): use `xdotool -d :N` for that. Mod+Space shows the layout switcher
  for a second (no Mod is held, so no release would close it).
- `screenshot_diff {target, baseline?, save?}`: capture like `screenshot`, compare it with a
  baseline through `magick compare -metric AE -fuzz 3%` (ImageMagick 7, which `bin/capture-ui.sh`
  already needs) and return the changed fraction, plus the diff image when the session also grants
  `screenshot` (the `screen` tier): the image is screen pixels. A baseline is a name, never a
  path: `screens/<file>.png` (a `bin/capture-ui.sh` capture; match its theme, size and tag with
  `vimado_restart`, `set_screen_size`, `send_keys`) or `snap/<name>`, a capture stored earlier with
  `save: <name>`, for before/after checks across a `vimado_restart`; `save` is written after the
  compare, so `baseline: snap/x, save: x` compares with the old `x`. At most 16 snapshots per
  display, in `$XDG_RUNTIME_DIR/vimado/diff-<display>/`; each call's capture and diff files are
  removed once it answers.
- `fake_screen {action, screen?, x?, y?, width?, height?}`: `add` a screen (answers its index),
  `remove` or `resize` screen `screen` (awesome's `screen.fake_add` / `fake_remove` /
  `fake_resize`), to test what happens when a monitor comes and goes. It sticks only without RandR:
  run `bin/test-xephyr.sh -m` (two Xinerama heads, RandR off), else awesome rescans RandR and undoes
  it. The last screen is never removed. `spec/mcp/integration/run_multihead.sh` uses it.
  On somewm it works on real outputs instead: `add` a headless output (somewm's headless or multi
  backend; the other outputs stay where they are), `remove` turns the screen's output off as an
  unplugged monitor would, `resize` gives it a custom mode and position with `wlr-randr`. somewm
  v2.1.0's `fake_remove` leaves the removed screen's wiboxes raising on every later redraw.

```sh
VIMADO_CONFIG=/tmp/vimado-dev.lua bin/test-xephyr.sh -d :5   # config: mcp = { allow = { "read", "act", "dev" } }
claude mcp add vimado-dev -- /path/to/vimado/bin/vimado-mcp -d :5
```

## Threat model

- **The agent** is what this guards against: a mistaken or prompt-injected agent can only use the
  allowed tools, with arguments checked against each tool's schema, and can't persist anything.
  Window titles, classes and notification text are set by other programs: results clip them and the
  server tells the agent to treat them as untrusted data.
- **What `private` shows:** notifications can carry private text (chat previews, login codes), and
  `list_notifications` keeps the last 50 in memory after they close. So it is opt-in, and without
  the grant vimado doesn't record them. The tier also shows window titles and the player's track in
  the read tools ([withheld fields](#withheld-fields)).
- **What `read` still shows:** window classes (which apps run); the cells' stderr
  (`vimado_widgets_state`); `vimado_log` error text, which can quote any value a Lua error saw (a
  title, a file path), and vimado AI's Ollama host, model and curl errors; wallpaper paths
  (`vimado_state`, which show your home directory); your own tag names, rules and key descriptions.
  Titles and the track are [withheld](#withheld-fields). If that is too much, list the read tools
  you want by name (that also drops the resources). Nothing reads the clipboard, the environment,
  command lines or files outside the three [resources](#resources).
- **Other users and the network** can't connect: the socket is `0600` in a `0700` directory, the
  peer's uid is checked, and there is no TCP listener.
- **Your own processes** are not kept out, and can't be: any X client of yours can already move
  windows, read keystrokes and grab the screen (xdotool, xinput, xwd).
- A client that stalls or floods can't freeze the WM: I/O is async, lines are capped at 1 MiB and
  at most 4 agents connect at once.

## Testing

`make test-integration-mcp` runs vimado in awesome under xvfb with a private D-Bus and runtime
dir, and drives the socket through `bin/vimado-mcp`. The dev tier runs in Xephyr on the xvfb
display (Xvfb can't change its screen size), so it needs `xorg-server-xephyr` too. The scripts
also need `socat`, `jq`, `xterm` (the harness's window and `spawn_test_client`'s) and `xdotool`.

### somewm

On somewm (`CONTRIBUTING.md` "somewm") the tools answer through `vimado/compat.lua`: window ids
are somewm's client ids (what `somewm-client` prints; a Wayland client has no X window),
`vimado_widget_tree` reads Clay's solved tree (widget names and boxes as on 4.3), `list_rules` and
`list_keys` read `ruled.client` and somewm's `awful.key`, and `screenshot` crops
`root.content()`. `set_screen_size`, `fake_screen` and `session_state` go through somewm's outputs
and `wlr-randr` (#402, `spec/somewm/screens.sh`). `vimado_restart` is
somewm's in-place reload: vimado releases its sockets, bus name and monitors on `exit` (#426), so
the reload neither crashes nor warns. `make test-somewm` checks them (`spec/somewm/mcp.sh`).

### Adding a tool

1. Logic in a pure module (no awful/wibox), with a busted spec; the tool is a thin handler in
   `vimado/mcp/tools/*.lua`. Runtime state goes through a pure container fed by a small runtime
   module (like `logring` and `log.lua`).
2. A tier in `vimado/mcp/policy.lua`: `read` to look, `act` to change the session, `private` for what
   other programs wrote for the user's eyes, `dev` for what only makes sense in a throwaway session.
   Strings from other programs go through `transport.clip`. A read tool's field that is such text
   is shown only if `policy.reveals_private(config.mcp)`; a bar widget that paints it gets
   `rawset(w, "vimado_private", true)`, a polling cell `watchers.add{ private = true }`.
3. Slow work (a command, a capture) yields a `start(done)` function from the handler instead of
   blocking: see `set_screen_size`.
4. A check in `spec/mcp/integration/`.
5. Regenerate the [tier table](#what-the-agent-may-do) (`make gen-mcp`), and give the tool a
   security note in `bin/gen-mcp.lua` if it needs one (a withheld field, a path it writes).
