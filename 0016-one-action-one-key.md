---
status: accepted
amends: [14, 15]
---

# 16. One action, one key: globals are mod + the normal key

Date: 2026-12-01

## Status

Accepted (plan approved by the human on 2026-12-01, #220). Amends 0014: it removes the `space`
leader and replaces "a global's combo does not follow its mode key" and the `modal = false`
golden list. It also carries out the one-shot export that 0014 left under "Not done". Amends
0015's line keys: `space Control+o` becomes `t n`, `>o` / `>O` / `>{n}` lose their `space`
prefix, and mod+Control+o / mod+Shift+o change meaning. It keeps #218's `g>` / `g<`, the `t`
leader and client mode's `g1`-`g9`.

## Context

0014 gave every former global a home in some mode, but those homes came from history, not
design:

- **Duplicates.** Several actions are reachable from two or three keys: close (`^W q`, `^W c`),
  maximize (`^W o`, client `m`), floating (`^W f`, client `f`), ontop and fullscreen (`space`,
  client mode), next layout (`space space`, `^W space`) and master width (`space h/l`,
  `^W <`/`>`). Near-equivalents also kept separate entries: mod+j against `^W w`,
  mod+Left/Right against `k`/`j`, and mod+n against `{n}G`.
- **The `space` leader is a bag** of about 50 entries: every global that had no vim home.
- **Two keymaps.** `mod+j` focuses the next client while `j` moves a line, and `mod+t` is
  ontop while `t` is tag mode.

Prior art: vivid's `run_once(key)` runs a mode as if `key` had just been pressed, and
`export_keys(mod, keys)` binds `mod+<key>` to it (`vivace/init.moon:96-100`, vivid
`experimental`).

## Decision

**One home per action.** Each action lives in exactly one keytable. Where the metaphor holds,
the vim key wins (0012):

- `^W c` closes and `^W o` maximizes ("only"). `^W x` / `^W X` exchange with the next / previous
  client. `^W p` stays pointer mode (#166).
- Anything about one client goes to client mode, which moves from `^W m` to root `z` (vim's `z`
  commands set the window's view). It gains `m` mark (maximize stays on `^W o`), `n` minimize
  and `z` freeze. Floating is `z f`, and `^W f` goes: vim's `^Wf` edits a file, so no metaphor.
- Anything about a line goes to tag mode `t`: `t r` restores a minimized client, `t n` makes a
  new line (0015), and `t{n}` views line n alongside.
- `g u` jumps to the urgent client, next to `gt`/`gT`.
- Media mode holds the media and system keys: XF86 volume, brightness and player, and Print.
  The player keys become hardware aliases of media `space n p`, as `slash` already is of `/`.
- The desktop conventions become root keys: `r` launcher, `Return` terminal, `space` / `S-space`
  layout cycle, `Tab` previous client, `BackSpace` last line. In vim these keys either have no
  meaning or duplicate `l`, `j` or `^I`.
- What has no mode joins vim's quit family `Z`, next to `ZZ` / `ZQ`: `Zb` aux bar, `Zi`
  keyboard layout, `Zs` keybinds, `Zn` dismiss notifications, `ZR` restart, `Z^Q` quit.
- The `space` leader is removed.
- `` ` `` is dropped: vimado's marks have no column, so `` `a `` and `` `` `` did what `'a` and `''`
  do.

**Globals are derived: `mod+<key>` does what `<key>` does in normal mode.** `vimado/bindings.lua`
binds every root key of normal mode as `mod+<key>`:

- An uppercase key adds Shift (`G` becomes mod+Shift+g).
- A `Control+x` key keeps its Control.
- `^W` is `mod+w`, as #220 specifies: the window prefix wins over the `w` motion.
- A punctuation key binds its keysym (`:` becomes mod+Shift+colon).
- An entry opts out with `global = false` (`i`, `;`). A string `global` marks an **exception**,
  and the list is short:
  - mod+1..9 feeds `{n}G`, mod+Control+1..9 feeds `t{n}`, and mod+Shift+1..9 feeds `>{n}`.
    The digits are counts in normal mode, and #214's fold stays.
  - `modal.key` (mod+;) enters normal mode.
  - The XF86 and Print keys are the hardware's keys, not vimado's.

The `keys` overrides (0014) keep working by id. An action that survives keeps its 0014 id. A
derived prefix global's id is "`<label>` keys" ("window keys"), in group `modal`: send_keys
refuses it because it needs the keygrabber.

`keys` also maps a combo to a normal-mode key path (`["mod+F1"] = { "Z", "s" }`), which binds a
global of its own, run like a derived one. An action inside a sub-state (close, fullscreen,
restart, show keybinds) has no derived global and no id `keys` could move; this is how an old
override, or a `modal = false` user, gets it back. We rejected leaving it to an `awful.key` in
rc.lua: that duplicates the action's code outside the keytables, which is what 0014 removed.

**run_once.** A global feeds its key path to normal mode:

- A path that ends on an action runs that action directly, with no grab, so it also works with
  `modal = false`.
- A prefix enters normal mode with `once` (`mod+t` opens tag mode, `mod+w` opens `^W`). A
  completed action returns to insert.
- A mode can opt to stay, declared next to `timeout` in its keytable: `after = "normal"` stays
  modal, and `after = "insert"` stays until the mode's own exit, or with `after_timeout` until
  that many idle seconds.
  - Client and media mode use `insert` with 1.5 s.
  - Pointer and visual mode use `insert`: their click and operators end them.
- A mode that an action enters inside a once-run inherits `once`.

**A global pressed while a mode holds** first cancels the pending keys. In normal mode it is
just its key. In another mode that doesn't bind the key, the mode is left for normal mode and
the key is fed there.

**Discoverability.**

- The `keyhint` knob takes `false` (the default), `true` / `{ show = "always" }` (today's
  strip), `{ show = "timeout", timeout = ms }` (which-key style) or `{ show = "key", key = "F1" }`.
- With a timeout or a key, the hint shows every labelled key of the current mode or sub-state,
  in columns, as a panel.
- `?` opens the command palette scoped to the current mode. Its rows are runnable, with the key
  as the hint, and choosing one feeds its keys to that mode.
- `?` and the keyhint key are reserved in every mode, as Escape is.

**`modal = false`** keeps the leaf globals and the exceptions, and the prefix globals are
dropped. A new golden list replaces 0014's.

**Known clash:** with `ai` on, mod+g is vimado AI's chat key. The `g` globals are then reached
through mod+; g.

## Consequences

- There is one keymap to learn. The hotkeys popup, `list_keys` and the palette read the derived
  set, and busted checks two things: that no action id is reachable from two keytables, and
  that every derived global is mod + its normal key except the listed exceptions.
- About 25 globals change meaning. `docs/KEYBINDINGS.md` and the CHANGELOG list every old
  global next to its new key. Some examples: mod+j/k move a line; mod+f/m/n/t become `f{c}`,
  `m{a}`, `n` and tag mode; fullscreen is mod+z y; the palette is mod+: and mod+p puts.
- One-shot prefixes grab the keyboard until the action completes, which the old one-chord
  globals never did. A stuck grab ends with Escape, as in every mode.
- `vimado/mcp/keymap.lua`'s SEND table is keyed by the new ids.
