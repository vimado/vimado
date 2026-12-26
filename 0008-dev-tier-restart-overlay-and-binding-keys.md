---
status: accepted
extends: [4, 5]
---

# 8. Dev tier: a restart overlay, and keys sent through bindings

Date: 2026-11-16

## Status

Accepted. Extends 0004 and 0005. Amended the same day after the stack's review: an allow-list
for `send_keys`, and `screenshot_diff`'s diff image behind `screen`.

## Context

#91 asks for `dev` tools so that an agent can exercise vimado in a nested (Xephyr) session.
Two of them collide with rules from 0004:

- **`vimado_restart {overlay?}`.** Theme, density and the tag list only apply at restart. Testing
  the theme × density matrix (#32, #79) therefore needs a config the agent can change. 0004 says
  the agent never writes `config.lua`, and `spec/mcp/rules_spec.lua` enforces "no file writes"
  by scanning every tool source.
- **`send_keys`.** The issue sketched it on `root.fake_input` (XTest). XTest events go to whatever
  holds focus or a keyboard grab: an app, a password field, rofi, a prompt. Typing into rofi or a
  terminal is `spawn` (the `danger` tier) by another route. `policy_spec` also refuses any tool
  named "keys" except `list_keys` until it had "its own review".

The `dev` tier is served only with `VIMADO_NESTED=1`. The nested session still runs as the real user,
though, and shares `$XDG_RUNTIME_DIR` and `$HOME` with the real session.

## Decision

- **The overlay is a separate file, not `config.lua`.** `vimado_restart` writes JSON to
  `$XDG_RUNTIME_DIR/vimado/overlay-<display>.json`, beside the MCP socket. The write is atomic and
  0600 (Gio `replace_contents`, `PRIVATE` + `REPLACE_DESTINATION`, so a symlink planted there is
  replaced, not written through), and the file is gone at logout (tmpfs). `bin/test-xephyr.sh`
  removes it before a fresh session; only restarts within a session keep it. Layering:
  defaults < `config.lua` < overlay < `setup{}` opts, validated like the user file. A bad overlay
  is skipped with the config warning. The handler validates it against what the restart layers it
  on (defaults < `config.lua`), not the live config.
- **Read only when nested.** `vimado/init.lua` loads the overlay only with `VIMADO_NESTED=1`, so a file
  left behind can't reshape the real session that shares the runtime dir. `vimado_restart` with no
  overlay deletes the file.
- **An allowlist of keys** (`settings.RESTART_KEYS`): the looks that need a restart (theme,
  density, tags, app_tags, aux_bar, keyhint, inks, wallpaper keys, titlebars_on_tiled, show_*,
  battery). Excluded: keys that grant the agent more (`mcp`, `ai`), keys that run commands
  (`power`, `terminal`, `editor`, `screenshot_cmd`), `modkey`, and `kitty`, which writes the host's
  `~/.config/kitty`.
- **One named exception to "no file writes".** `rules_spec` now also bans Gio/GLib/pixbuf write
  calls. It allows them in `tools/dev.lua` only, where each target is a fixed per-display path,
  never a path from the agent: the overlay, and the captures and named snapshots (at most 16)
  that `screenshot_diff` stores under `$XDG_RUNTIME_DIR/vimado/diff-<display>/`.
- **`screenshot_diff`'s diff image is screen pixels,** which 0004 puts behind `screen`. With `dev`
  alone it returns the changed fraction and sizes; the image comes only where `screenshot` is
  granted too (`policy.shows_pixels`). A snapshot stays on disk for the next diff; it is never
  returned.
- **`send_keys` runs bindings, not X input.** It finds the `awful.key` for each combo (in
  `list_keys` spelling) and emits that key's `press`/`release`. No X event is generated, so it
  can't reach an app or a keygrabber; this holds by construction, not by a focus check.
- **It runs an allow-list only** (`keymap.SEND`, by binding description). `view` bindings (tags,
  layouts, screens, the bars) run anytime. `focus` bindings act on or pick a window, global or per
  client (close, move to tag, swap, restore, jump to urgent); they run only while a
  `spawn_test_client` window has focus, checked before each combo (a close binding would
  otherwise be `kill_window`). Refused outright: `launcher` (programs, which is `spawn`),
  `media` (host volume and brightness, `screenshot_cmd`), vimado AI's prompt, restart, quit, a
  combo bound twice, and any binding the list doesn't name.

## Consequences

- An agent can step through themes, densities and tag lists without anyone editing
  `config.lua`. The MCP connection drops when awesome restarts, and the agent has to reconnect.
- A nested session that doesn't set `VIMADO_NESTED=1` ignores the overlay. Only the launcher
  (`bin/test-xephyr.sh`, the integration harness) can set it.
- Each new restart key is a deliberate addition to `RESTART_KEYS`; nothing is overlayable
  by default.
- `send_keys` doesn't test the X keycode path: grabs, modifier maps, and keygrabbers waiting for a
  release. `xdotool -d :N` remains the tool for that. Mod+Space leaves the switcher's keygrabber
  running until `vimado_ui layoutswitcher hide`.
- A new or renamed binding is refused until someone decides on it. `spec/mcp/keymap_spec.lua`
  reads every `awful.key` description in `vimado/init.lua` and vimado AI's, and fails on one without a
  decision, so the list can't fall behind silently.
- An agent with `dev` but not `screen` can still learn *that* the screen changed, and how much,
  but not what it shows.
