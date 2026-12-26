---
status: accepted
amends: [8, 11, 12]
---

# 14. One keybinding source: mode actions export the global keys; modal by default

Date: 2026-11-27

## Status

Accepted (plan approved by the human on 2026-11-27). Amended the same day after #211's review:
overrides win clashes, Escape never passes through, and shifted digits fold on a US layout only. Amends 0011 and 0012, which kept the modal
layer opt-in, and 0008, which named `vimado/init.lua` as the source the `send_keys` decision scan
reads.

Amended by 0016 (#220): the `space` leader is removed, globals are derived as mod + the
normal key, and the `modal = false` golden list is replaced.

## Context

vimado has two keymaps that know nothing of each other. 72 `awful.key` records are written
out in `vimado/init.lua`: the global and client keys, plus the tag loop. The modal keytables
(`vimado/modes/normal/*.lua`, visual, client, media, pointer) hold the vim-like keys. Some actions
exist in both with separate code, such as close, maximize and floating. Most exist only as
globals: the launcher, terminal, tags 1-9, the bars, media keys and screenshots. While a mode
holds the keyboard, `awful.keygrabber.run` grabs it, so every global goes dead (mod+j does
nothing in normal mode). That is one reason the layer stayed opt-in (`modal = false`).

The human asked for one keybinding source that works modally, with a subset bound as global
keys. The mode actions are to be the source of truth, so that `modal = true` can become the
default with no regression for people who use only global keys.

Prior art:

- vivid's `Vivace:export_keys(mod, keys)` (`vivace/init.moon`, vivid `experimental`) bound
  `mod+k` to "run the mode once with k", so a key that opens a sub-state left you one-shot in it.
- awesome 4.3's `awful.keygrabber{ export_keybindings = true }` binds each keygrabber key as a
  root key that starts the grabber.

Both export a whole table under a prefix, and that changes meanings here: in normal mode `j` is
"line down" (ADR 0012), while `mod+j` is "focus next".

## Decision

**Each keytable entry may carry its global.** The automaton's entry spec
(`{ fn, label=, exit= }`, `vimado/modal.lua`) gains optional fields:

- `global = "mod+shift+j"`: X modifier names, with `mod` standing for `modkey`.
- `group`: the hotkeys popup group.
- `client = true`: a per-client key that receives the client.
- `description`: defaults to the label.

The export is chosen **per action, not per keytable**, because a global's combo does not follow
its mode key.

**The action id is the old `awful.key` description** ("focus next", "view tag 3"). `send_keys`'
allow-list, the palette and `list_keys` already key on it, so every exported description stays
as it is.

**Every former global gets a mode home:**

- When a normal-mode entry runs the same command, it carries the global and nothing is
  duplicated: `^W q` (mod+shift+c), `^W o`, `^W f`, `^W T`, `gt`/`gT`, `:`, `M` and `^W p`.
- The rest live in a new normal-mode part, `vimado/modes/normal/desktop.lua`, under a `space`
  leader ("desktop"). Its mode keys are the global without `mod` (`space r` is the launcher,
  `space 3` views tag 3). `>{n}` moves a client to a tag, and `BackSpace` stands in for
  mod+Escape, because a bound Escape would no longer cancel.
- Near-equivalents keep separate entries rather than change behaviour. `^W w` raises and mod+j
  doesn't, and `^W space` has no switcher popup.

**Globals are derived.** A pure `vimado/bindings.lua` walks the registered keytables, resolves
`mod`, applies the user's overrides and returns the bindings. `vimado/init.lua` turns them into
root keys and client keys. With `modal = false` the derived set is exactly the old 72 records
(a busted golden list pins it), and the `modal` group (the mode entry keys) is dropped.

**Conflicts:**

- **Global with global:** a duplicate combo in the default set fails busted. At runtime the
  ids the user overrode are derived first, so an override beats a default. The binding that
  loses is skipped with a warning naming the default, and it is never installed, so
  `list_keys` doesn't show it.
- **Global with mode key:** separate namespaces. While a mode holds, `vimado/modes.lua` passes a
  press through to the global with that combo unless a table on the current stack binds that
  key exactly. The mode's own binding wins, as a buffer-local map does in vim, and the check
  runs before patterns and `*`. A global interrupts the pending keys. A global marked `exit`
  (the launcher) leaves the mode first, so rofi can grab; the palette's own grabber stacks over
  the mode. Escape never passes through, whatever modifiers are held: it is the way out of
  every mode, so `mod+Escape` leaves instead of viewing the last tag.
- **Keysyms, not keycodes:** awesome 4.3's keygrabber reports no keycode, and the tag keys bind
  keycodes. `mod+1..9` passes through where the digit row types digits. `mod+shift+1..9` folds
  `!@#…` back to the digits only on a `us` xkb layout (QWERTZ's shift+8 is `(`, US's shift+9).
  Elsewhere `space >n` is the mode key.
- **Entry keys** (`modal.key`) keep the warn-and-skip check against the derived set.

**User overrides:** a new `keys` knob maps an id to a combo, or to `false` to drop the global.
The mode key stays either way. An unknown id warns at startup and does not skip the whole
config, because settings can't load the keytables purely. This also makes mod+shift+m and
mod+shift+p rebindable.

**Modal on by default.** `modal = false` restores the previous keymap exactly.

**Not done:**

- vivid's one-shot sub-state export (mod+prefix leaves you in that sub-state for one command)
  waits until a key needs it (YAGNI). It fits as `global` on a sub-state table.
- vimado AI's chat key stays outside the source: it is Fennel and is bound after setup.

## Consequences

- There is one place to add a key: the keytable. The hotkeys popup, the palette, the keyhint
  and `list_keys` read the same records as before, so they need no change of their own.
- New default keys with the layer on: `mod+;`, `mod+shift+m` and `mod+shift+p`. While a mode
  holds, every global keeps working, which it didn't before.
- `list_keys` records gain the mode keys that reach the same action, and `vimado_state.modal`
  help rows gain their global. `send_keys` still runs `awful.key` presses.
- `spec/mcp/keymap_spec.lua` collects descriptions from the built keytables instead of scanning
  `vimado/init.lua` text (amends 0008's consequence).
- About 150 lines of `awful.key` leave `vimado/init.lua`, and their callbacks become `cmd.*`
  commands (`vimado/modes/cmd.lua`).
- Normal mode's `space` is taken for the leader.
