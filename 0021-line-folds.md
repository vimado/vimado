---
status: accepted
extends: [12, 15]
---

# 21. Line folds are runs of a fold id

Date: 2026-12-10

## Status

Accepted (plan approved by the maintainer on 2026-12-10, #231). Follows 0012 and 0015; shaped like 0020.

## Context

0015 left `:g` and folds as follow-ups. vimado already has a fold (#326): the monitoring widgets
folded to a letter and a value (`vimado/fold.lua`, `Zf`, knob `fold`). That folds display density,
not the document. vim's manual folds are line ranges that every insert, delete and `:m` must shift;
lines in vimado are volatile (swept when empty) and reordered by `t i` and `:m`, so ranges would need
bookkeeping in every one of those paths. Root `z` is client mode and `Zf` is the widgets' fold, so
vim's `zf` / `zo` / `zc` can't sit at the root (0016: one action, one key). Paragraphs (0020, #229)
were not merged yet.

## Decision

**A fold is a maximal run of adjacent lines sharing one fold id (`t.vimado_fold`), open or closed
(`t.vimado_fold_closed`, the same on each of its lines).**

- No nesting: a new fold over part of one takes the whole of it.
- A line made or moved between two lines of one fold joins it; one moved out (or to a fold's edge)
  leaves it. Runs stay contiguous, so a sweep or a move needs no other rule; a split run (a restart's
  rows) gets a fresh id.
- A closed fold is one line: `j` / `k` step over it onto its first line, `dd` / `yy` take it whole,
  and its other lines set awful's `t.hide`, so the taglists and `viewidx` skip them. The gutter draws
  it on its first line: the range (`3›6`) and every window in it.
- Viewing a line inside a closed fold, other than its first, opens it (vim's `foldopen`); closing a
  fold from inside it views its first line (vim's `zc` cursor).
- Keys under the line leader: `t z f{motion}` (operator-pending, motions and text objects),
  `t z F`, `t z o` / `c` / `a`, `t z d`, `t z E`, `t z R` / `M`. Each returns its undo for `u`.
- `:g` in the palette: `g/pat/cmd`, `g!/pat/cmd`, `v/pat/cmd`. A line matches when its name, or a
  shown window's class or title, holds `pat` as plain text (smartcase). Commands: `d`, `y` (one
  register entry, as a linewise visual cut), `m0` / `m$` (each line in turn, vim's order), `fold`
  (each run). One undo for the whole `:g`. The row lists the matched lines before `enter`.
- Folds survive `awesome.restart()` in docstate (`fold`, `closed`, optional fields).

## Consequences

- Pure rules in `vimado/linefold.lua`; `vimado/liner.lua` applies them (`liner.folds`, `refold`) and
  signals `vimado::folds`. `vimado/fold.lua` stays the widgets' fold; the two share only the `›` mark.
- `t.hide` now belongs to line folds: anything else hiding tags must go through `liner.refold`.
- A `:g` command set beyond `d y m0 m$ fold` (`normal {keys}`, word-level variants) is not
  supported; adding one is a new rowsrc command, not a new syntax.
- The closed-fold gutter look is minimal until the vimado artifact's Gutter card specifies one
  (follow-up issue).
- Paragraphs (0020) and folds are separate data: `t z f a p` folds the cursor's paragraph; a fold
  may span paragraphs.
