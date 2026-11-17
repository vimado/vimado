# 8. Dev tier: a restart overlay, and keys sent through bindings

Date: 2026-11-16

## Status

Accepted. Extends 0004 and 0005.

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
  0600 (Gio `replace_contents`, `PRIVATE`), and the file is gone at logout (tmpfs). Layering:
  defaults < `config.lua` < overlay < `setup{}` opts, validated like the user file. A bad overlay
  is skipped with the config warning.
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
  never a path from the agent: the overlay, and the captures that `screenshot_diff` stores
  under `$XDG_RUNTIME_DIR/vimado/diff-<display>/`.
- **`send_keys` runs bindings, not X input.** It finds the `awful.key` for each combo (in
  `list_keys` spelling) and emits that key's `press`/`release`. No X event is generated, so it
  can't reach an app or a keygrabber; this holds by construction, not by a focus check.
- **It still refuses some bindings** (`keymap.send_refusal`): `launcher` bindings (they start
  programs, which is `spawn`), `media` ones (host volume and brightness, `screenshot_cmd`), quit,
  and client-scope bindings unless the focused window came from `spawn_test_client` (a
  close binding would be `kill_window`). Focus is checked again before each combo.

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
- The refusals go by group name (and the quit binding's description). Renaming a group in
  `vimado/init.lua`, or putting a new launcher in another group, would let it through: such a
  change has to update `keymap.SEND_REFUSED` too. The spec covers the rules on fixtures, not
  vimado's live keymap.
