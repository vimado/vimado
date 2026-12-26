---
status: accepted
amends: [11]
---

# 12. The desktop as a vim document

Date: 2026-11-27

## Status

Accepted (approved by the human on 2026-11-27). Amends 0011: it replaces the interim normal-mode
keymap from #157. Plan: `docs/plans` 2026-11-27-desktop-document.md.

## Context

vivid started from one idea: the desktop is a vim text document. Tags were lines, so `j`/`k`
changed tag. `w`/`b`/`e` walked clients across tags, `{`/`}` jumped to an empty tag, `o`/`O`
opened a tag, `dd`/`yy`/`p` cut, copied and pasted tags, and `zt`/`zz` reordered them
(vivid `vivace/movements.moon`, `vivace/cmd.moon`). The port under 0011 kept the engine
(`vimado/modal.lua`, `vimado/modes.lua`), but #157's normal mode works like an ordinary WM:
`hjkl` move focus by direction, and the `t…`/`s…` submaps tune tags and screens. The human set
the long-term direction: vimado becomes the vim-like WM vivid set out to be, and vivid's keys
are a reference that may be replaced.

vimado constrains the metaphor in two ways. Tags are fixed slots: a tag's index carries its ink,
`vimado::config_changed` re-inks by index (`vimado/init.lua`), and `app_tags` routes apps by index.
And the human uses the desktop as an ordinary desktop most of the time, so the modal layer
stays opt-in (`config.modal`).

## Decision

**Lines are tags, words are clients, and each screen is one document.**

- A screen has 9 fixed lines, numbered by tag index; the taglist is the gutter. Lines are never
  inserted, deleted or reordered, which keeps inks and app routing stable. Only the words on a
  line change.
- The words of a line are its focusable clients in `mod+j` order (`client.get(s)`).
  Minimized clients and clients held in a register are hidden and skipped. Sticky clients
  belong to every line, so word motions skip them. Floating clients are ordinary words.
- The cursor is the focused client on the cursor line (the primary tag). An empty line has no
  cursor word.
- Insert mode is the desktop as used today, outside the modal layer. `mod+;` is Escape, and `i`
  goes back to insert mode in the focused client.
- Screens work like vim tabpages: `gt`, `gT`, `{n}gt`.

**Keys follow vim wherever the metaphor holds:**

- Motions:
  - `j`/`k` move between lines. Focus returns to the line's last-focused client.
  - `{n}G`, `gg`, `G` go to a line by number, the first, or the last.
  - `h`/`l` move within a line; `0`/`$` go to its ends.
  - `w`/`b`/`e` cross lines.
  - `{`/`}` go to the previous or next empty line.
  - `f`/`F`/`;`/`,` find a client on the line by class letter.
  - `*`/`#` find the next or previous client of the same class.
  - `/` with `n`/`N` searches clients.
  - `<C-o>`/`<C-i>` and `''` use the jumplist.
- Vim's window commands carry what is spatial. `<C-w>hjkl` focuses by direction (#157's
  `hjkl`) and `<C-w>HJKL` swaps. `<C-w>q` is the only key that closes a client. `<C-w>` also
  takes master width, master count, columns, layout, floating, move to the next screen, and
  `<C-w>m` for client mode.
- Operators cut instead of destroying:
  - `d`/`x` move clients into a register and hide them; undo restores them.
  - `y` copies by adding a tag, so the client shows on both lines.
  - `p`/`P` put clients into the cursor line; a put never creates a line.
  - `J` joins the next line's clients onto this line. `c` is `d` then `a`.
  - Text objects: `iw`/`aw` (the client), `ip`/`ap` (a run of non-empty lines), and `ic` (the
    clients on the line that share the focused client's class).
  - Named registers: `"a`-`"z`.
- `a`/`A`/`I`/`o`/`O` launch an app and place its client after the cursor, at the end of the
  line, as master, or on the next or previous empty line. They leave the mode, because rofi has
  to grab the keyboard.
- `:` opens the command palette.
- Visual mode: `v` selects clients on a line, and `V` selects lines, which views them together.
  Visual mode returns to normal (`parent = "normal"`).
- Marks follow #164, plus `` ` `` and `''`.
- Kept: `ZZ`, `ZQ`, `M` (media mode), `u`.

**Dropped:** vivid's tag create, delete and reorder (`o`/`O` on tags, `dd` on tags, `zt`/`zz`/`zb`),
which fixed slots forbid. `H`/`M`/`L` are dropped too: with 9 lines, `gg`/`5G`/`G` cover them,
and `M` is media mode.

## Consequences

- #157's key meanings change before anyone relies on them. These move or change: `hjkl`, `gg`/`G`,
  `g<n>`, `dd` (close becomes cut), `t…`/`s…`, `/` (palette becomes client search) and `o`.
- Closing a client becomes a deliberate `<C-w>q`. A cut client stays alive in a register,
  hidden, until it is put back or closed; the bar can show register contents later.
- `vimado/modal.lua` collects counts at the root only, so `3dw` works and `d3w` does not. The
  operator submaps are generated from one motion table, which also feeds the keyhint labels.
- A pure `vimado/document.lua` (the snapshot plus motions) keeps the model under busted, as
  `vimado/modal.lua` does for the engine.
- The design system's Modal card may need an operator-pending chip state (`d`, `"a`) and a
  register indicator. It is a follow-up to #159, not a new token.
- Delivered as a new epic, "the desktop as a vim document", with 6 issues. It re-scopes #160,
  #161, #164, #159, #162 and #163.
