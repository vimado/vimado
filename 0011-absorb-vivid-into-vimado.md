---
status: accepted
extends: [1, 3]
---

# 11. Absorb vivid into vimado as Lua; vivid freezes

Date: 2026-11-26

## Status

Accepted. Plan: `docs/plans` 2026-11-26-vivid.md. Epic: #154 (sub-issues #155-#171).
vivid side: vivid#99. Applies 0001 (Lua is primary) and 0003 (skin dispatch).

## Context

vivid is the owner's earlier AwesomeWM config: "Vim-like Awesome WM and modal plugins",
in MoonScript. It has about 10k lines, 448 commits from 2017 to 2026, 50 open issues and PR #98.
Commits since 2025 touch only its theme and titlebar.

Inventory (the `experimental` branch plus `titletaskbar`):

- **Unique to vivid:** the modal layer. It is `key_control`, a keytable state machine over
  `awful.keygrabber.run` with sub-states, pattern keys, fallbacks, undo and help labels. On top
  of it sit the `vivace` normal mode, `visual` marks, `modes/client`, and the mouseless pointer
  grid. There is no count prefix and no operator composition (vivid #27, open since 2018).
- **Overlap:** vmenu/flunky correspond to the launcher and cmdpalette, taskbar/sidebar/titlebar
  to wibar, sidebar and titlebars, mpd/mpv to media and OSD, and the notifier to notifications.
  vimado's versions are richer and tested. A few vivid features are missing from vimado and
  worth keeping: client/tag jump, a process killer, tag rename, hiding the tasklist at one
  client, freeze/thaw, dismiss-all, and a dev hot-reload.
- **Health:** no tests and no CI. The modal core has undefined globals (vivace/init.moon:83,92;
  movements.moon:61,64,144) and an export typo (cmd.moon:449), and `focus_mark` never marks
  (visual/cmd.moon:57). Hard dependencies: the moonscript runtime, lain, rapidjson and lua-lru,
  plus a global `vicious` that is never required. The mode display mutates `beautiful.*` and
  calls `screen.my*._do_*_update` internals. Lua 5.3 itself is fine apart from one bare `unpack`.
- **vital theme:** a base16 `beautiful` theme (Atelier Forest active; chalk, seti and snazzy
  also included) with Inter, flat surfaces, one blue focus accent and a distinct colour per mode.

Options weighed:

1. **Compiled MoonScript committed**, the way the Fennel AI is. This adds a third toolchain
   (moonc and luarocks are not even installed here) and commits compiled output of untested,
   partly broken source together with its runtime dependencies. It contradicts 0001 ("any later
   migration goes toward Lua").
2. **vivid stays separate behind a plugin contract.** The contract would have exactly one
   consumer, and vivid's modes reach into host internals, so the contract would be vimado's
   internals under another name. Two repos would also keep theming the same chrome.
3. **Port into vimado as Lua.** The port is a rewrite against vimado's idioms: a pure automaton
   under busted, a runtime driver, ink- and skin-aware chrome, keyhint labels and MCP state.

## Decision

Option 3. vimado absorbs vivid:

- **Modal layer:** new Lua. `vimado/modal.lua` is pure, with counts added; `vimado/modes.lua` is the
  runtime. Normal, visual, client, media and pointer modes, letter marks, a bar chip, keyhint
  labels and an MCP state report are each one sub-issue. Off by default (`config.modal`).
  Tags stay fixed slots, so vivid's tag create/delete/yank is dropped (the index carries the ink).
- **vital:** becomes two **nahui themes**, not a third skin. Its look is nahui's language
  (Inter, one accent, flat surfaces), and what differs is colour. A third skin would need a
  dispatch branch in every chrome module (0003) for a colour difference (YAGNI). The themes are
  `nahui-forest` and `nahui-forest-light` from Atelier Forest (MIT). The colours were lifted or
  deepened until text reaches 4.5:1, and vital's per-mode colours became the `mode-*` tokens.
  The vimado artifact defines them first (version 1795752821-9bbc), and vimado generates from it.
- **Picked features:** one sub-issue each, as listed above. Not ported: the wallpaper
  slideshow (vimado wallpapers follow the ink), pomodoro, autotags, the stack layout, mpv IPC
  (MPRIS covers it), moon eval (vimado keeps no eval path), the KDE/LXQt wrappers, the other
  base16 palettes (on request only), and vivid's awesome-derived PNG icons and CC-BY-SA
  backgrounds.
- **vivid:** freezes. vivid#99 maps every open issue to its vimado issue or a reason, and
  proposes closing PR #98 and archiving the repo once the epic closes. The owner decides that.

## Consequences

- One language and one test stack for everything vivid contributes. No new toolchain, and no
  runtime luarocks.
- The modal layer is opt-in, so the default keymap and the skins don't change. Its entry key
  `mod+;` and the new `mod+shift+n` / `mod+shift+z` are free today (checked in `vimado/init.lua`).
- The design system grows by seven colour tokens (five `mode-*`, `client-border-frozen` and
  `task-mark`), two theme columns and one card (Modal). nahui-paper needed per-theme deepened `mode-*` values, because
  the tag-ink hues they alias have no Paper values.
- vivid's history stays readable in its repo. Nothing is copied over verbatim, so there is no
  licence carry-over beyond crediting Atelier Forest (MIT) in `docs/CREDITS.md`.
- Cost: about 16 small PRs. The modal chain (#155 to #157) is serial; everything else can run
  in parallel once its dependency lands.
