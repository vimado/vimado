---
status: accepted
amends: [12, 14]
---

# 15. Dynamic, unnamed lines

Date: 2026-11-30

## Status

Accepted (plan approved by the maintainer on 2026-11-30, #217). Supersedes 0012's "a screen has 9
fixed lines" and its "Dropped" paragraph (line create and delete come back). Amends 0014's tag
keys (`mod+1..9`, `>{n}`).

## Context

0012 made tags lines but kept 9 named, fixed slots, because the tag index carries the ink
(`t.manga_ink` from `config.tags[i]`, re-inked by index on `vimado::config_changed`), `app_tags`
routes apps by index, and `mod+1..9` reaches them. That keeps the metaphor half true:

- A document starts with one line and grows; vimado starts with nine, most empty, named for a
  workflow (`dev`, `ml`, `viz`...) the user may not have.
- Linewise operators lie: `dd` empties a slot, and `p` can only fill an existing one.
- A name is a label kept true by hand; what a line holds (its master client) is a better one.

awesome 4.3 has `volatile` tags, but its handler (`client_untagged` in `awful/tag.lua`) runs
synchronously inside a `c:tags()` retag, and `tag.object.delete` deletes even the last tag of a
screen when it is empty (it only refuses when clients remain and there is no fallback).

## Decision

**Lines are dynamic, unnamed and volatile.**

- A screen's document starts with one line. Lines are created by *new line*, `o`/`O`, a linewise
  put, *send to a new line*, and `mod+shift+n` past the last line. A line is deleted when it
  empties (its last client leaves, is cut or closes); the last line of a screen stays.
- Volatility is vimado's, not 4.3's `volatile` property: vimado checks the screen for empty lines in
  a `gears.timer.delayed_call` after `untagged`/`unmanage`, so a retag in flight never deletes a
  line, and the last line is kept.
- `max_lines` (default 20) only guards against runaway growth: past it, a create beeps and
  toasts.
- A new line gets the default layout (`tile`, `tilebottom` on portrait); layout and master width
  stay per line.
- A launch with no rule lands on the cursor line.

**New line and send:**

- *New line* doesn't pile up empties: stay if the cursor line is empty, else go to the next line
  if it is empty, else insert an empty line below and go there. Key `space Control+o`, global
  `mod+Control+o`.
- *Send to a new line* moves the focused client to a new line below and follows it (vivid's
  move-to-new-tag). Key `>o`, global `mod+Shift+o`: `>` is the shifted move family, as `>{n}` is
  `mod+shift+n`. `>O` (above) is mode-only.
- `o`/`O` open a line below/above the cursor line (reusing it when that neighbour is already
  empty) and launch there; they no longer fail for want of an empty line.

**Labels and rename:**

- A line has no name by default. Its label is `{index} {master class}` (e.g. `2 firefox`), the
  master being `awful.client.getmaster` on that tag, so the label follows `<C-w>` swaps. An
  empty line is just its number. `t.name` holds the label without the index, because the
  taglists print the index themselves.
- `:rename {name}` (the palette row that exists) names the cursor line; the name replaces the
  master in the label. A bare `:rename` clears it. No dedicated key: renames are rare and the
  palette is one key away (YAGNI).

**Addressing:**

- `mod+1..9` and `{n}G` address lines by number. Past the last line, a view goes to the last line
  (vim's `G` clamp); `mod+shift+n` moves the client to a new line at the end; `mod+ctrl+n` beeps.
  Line 10 and later is `G` only.
- The binding ids stay `view tag n`, `move to tag n`: `send_keys`, `list_keys` and the palette
  key on them (0014).

**Ink, `tags`, `app_tags`:**

- One ink for every line: `global_ink`. Per-line inks return later to mark a paragraph.
- `tags`, `app_tags` and `tag_inks` leave the defaults. A user config that still sets them is
  accepted and ignored, with a warning in validation and the log naming tag rules as their
  replacement. Per-tag wallpaper goes with them. Rejecting them would break the login of an old
  config; seeding lines from them would bring the fixed slots back.

**Operators become vim's:**

- `dd` cuts the line (clients and line) into a register, whose linewise entry keeps the line
  structure (`lines = { { ids, name }, ... }`); the line goes, being empty.
- `p`/`P` put a linewise entry as new lines below/above the cursor line. `yy` then `p` puts a new
  line holding the same clients (`y` adds a tag, as before).
- `J` empties the joined lines, so they go. Charwise operators (`dw`, `x`, word puts) are
  unchanged.
- Undo recreates deleted lines at their index.
- The jumplist shifts line numbers on insert and delete, like vim's marks; entries on a deleted
  line are dropped. Letter marks are per client and unaffected.

**Restart keeps the document.** awesome rebuilds tags from config and retags clients by
`_NET_WM_DESKTOP`, which would collapse it onto line 1. On `exit` with `restart`, vimado writes
each screen's line order, names, layouts and window ids to
`$XDG_RUNTIME_DIR/vimado/document-$DISPLAY.json` (mode 0600; the runtime dir dies with the
session). Startup reads it once, deletes it, rebuilds the lines and retags clients on `manage`
while `awesome.startup` is set.

**The aux bar becomes the document's minimap.** One row per line: the line number, then one cell
per word in `mod+j` order, master first and marked, the cursor word highlighted, register words
absent. A row that doesn't fit ends in a `+n` cell rather than widening the bar. Click a cell to
focus it, a number to go to its line. Portrait screens keep the bottom row. The AuxBar card in the
vimado design artifact changes first.

## Consequences

- Configs with 9 named tags and `app_tags` lose their routing until tag rules land; the warning
  says so. `docs/CUSTOMIZING.md` drops "Tags" and "Per-tag inks" for "Lines".
- MCP `add_tag` takes an optional name and appends a line; the 1..9 schema limit becomes
  `max_lines`; `vimado_state.tags` lists live lines. `vimado_config_apply` ignores `tags`.
- `settings.tags_add`/`tags_remove`/`retag` go: there is nothing in config to renumber.
- A pure `vimado/lines.lua` holds the line rules (new-line target, labels, index shifts, address
  clamps); `vimado/liner.lua` applies them at runtime and signals `vimado::lines`.
- Delivered as stacked PRs under epic #188: lines core + operators + labels + docs, then
  restart, then minimap. Follow-ups: tag rules (replace `app_tags`, bring named lines back as
  rules), paragraphs with ink (`{`/`}`, `ip`/`ap` by paragraph), line reorder (`:m`,
  `zt`/`zz`/`zb`), `:g` and folds.
