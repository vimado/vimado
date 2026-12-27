---
status: accepted
amends: [12, 15]
---

# 20. Paragraphs are ink runs

Date: 2026-12-10

## Status

Accepted (plan approved by the maintainer on 2026-12-10, #229). Amends 0012's paragraph motions and
0015's "one ink for every line".

## Context

0012 gave the document vim's paragraphs: `{` / `}` and `ip` / `ap` over runs between empty
lines. 0015 made lines volatile, so an empty line is swept as soon as it empties and paragraphs
all but vanished: the whole document is one run. 0015 also parked per-line inks "to mark a
paragraph". Three delimiters were weighed: an ink per line, an explicit "starts a paragraph" flag
with the ink on the first line, and pinned empty lines as literal separators.

## Decision

**A paragraph is a maximal run of adjacent lines in one ink.**

- Each line keeps an ink name (`t.vimado_ink`); nil means `global_ink`, so a live `global_ink`
  change recolours the lines still on it. The ink is kept across a restart (docstate `ink`).
- The first line starts in `global_ink`. `t p` starts a paragraph at the cursor line: the rest of
  its paragraph takes a fresh ink (the first of red, green, yellow, blue, magenta, cyan the
  document doesn't use, else one unlike both neighbours). On a paragraph's first line `t p` joins
  it to the one above, as deleting vim's blank line would. `t a{r g y b m c w k}` inks the
  paragraph; a neighbour's ink merges the two. Both undo with `u`.
- New lines (new line, `o` / `O`, `>o` / `>O`, explode, a put) join the cursor line's paragraph;
  `mod+shift+n` past the end joins the last one.
- `}` goes to the last line of the cursor's paragraph, from there to the next one's last; `{` to
  its first line, from there to the previous one's first. They are linewise: `d}` takes the rest
  of the paragraph, vim's effect without the blank line.
- `ip` / `ap` take n paragraphs. They differ only in the register: `ap` keeps each line's ink, so
  `yap` `p` puts a paragraph of its own (vim's `ap` takes the blank line that parts it); `ip`
  lines join the paragraph they land in.
- Viewing a line takes its paragraph's ink as the accent (`ink.set`). nahui has one accent: the
  paragraphs exist there but look alike.
- The gutter shows nothing new until the vimado artifact's Gutter card specifies the look.

## Consequences

- One datum per line: delete, insert and `t i` need no rules for where a break flag goes, unlike
  the explicit-flag option. Two adjacent paragraphs can't share an ink, and a put or move next to
  a paragraph of the same ink merges with it.
- Empty lines are no longer separators; an empty line belongs to its paragraph.
- MCP `list_tags` / `view_tag` report each line's ink instead of `global_ink`.
- Pure rules in `vimado/lines.lua` (paragraph, toggle, recolor, fresh ink, insert ink);
  `vimado/document.lua` reads `doc.lines[i].ink`; `vimado/liner.lua` applies changes and signals
  `vimado::paragraphs`.
