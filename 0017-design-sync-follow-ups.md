---
status: accepted
extends: [13]
---

# 17. Design sync follow-ups: the Splash spec, vimado-owned form rows, cards follow the WM

Date: 2026-12-01

## Status

Accepted. Follows ADR 0013 and settles the open decisions in #207.

## Context

The 2026-11-27 audit between vimado and manga (t)ui (ADR 0013) left three questions open that
`make check-design` can't answer:

1. **Splash vs MangaCover.** vimado's Splash follows manga (t)ui `MangaCover` for its manga side,
   but its values had drifted:
   - vol: 13px vs 14px
   - strap: 18px / 640px / 1.2 vs 22px / 720px / 1.05
   - strip: 12px with 10px 40px padding vs 14px with 10px 36px
   - markup: the outlined wordmark lines (`.lo` / `.hi`) and the strap `em` highlighter were missing.

   Upstream also contradicts itself on the box. Its component defaults are 60/56/70 padding and a
   540px min-height, while its own preview overrides them to 40/40/64 and 380px.
2. **Segmented and Settings rows.** Both come from nahui, and only vimado draws their manga side.
   The "new generic UI goes upstream" rule suggests moving them to manga (t)ui. Upstream's only
   relative is ReaderSettings' `.mt-book-seg` strip, which is reader-only.
3. **PromptBar and Launcher vs the WM.** The cards draw AI rows and a numbered `.idx` column.
   `vimado/launcher.lua` and `rofi/vimado.rasi` draw neither, and vimado AI asks through `awful.prompt`.

## Decision

1. **The Splash spec is upstream's type and upstream's preview box.**
   - Type and markup: vimado's manga side takes MangaCover's type values, its `.lo` / `.hi` wordmark
     and its strap `em` highlighter.
   - Box: 40/40/64 padding and a 380px min-height, from upstream's preview. A vimado card is a
     preview-sized card, and these values are the ones upstream itself shows.
   - Mechanism: all of it goes in as `--wm-splash-*` variables, so nahui's values don't change.
2. **Segmented and Settings stay vimado's** (`owner: vimado`). Their manifest notes name `.mt-book-seg`
   as the nearest upstream piece. If manga (t)ui ever grows generic settings UI, revisit this.
3. **The cards follow the WM.**
   - Launcher drops the `.idx` column and draws what `rofi/vimado.rasi` draws.
   - PromptBar stays as a concept card and says so: it is a direction, not a spec of what ships.

## Consequences

- Splash's manga side matches MangaCover again. A future MangaCover change is ported through the
  same variables.
- No upstream work is pending for Segmented or Settings. They are vimado's to change.
- Design cards for WM chrome describe what ships. Building AI rows in the launcher would need its
  own issue, and it would update PromptBar from "concept" to spec.
- `make check-design` gains `check-canon`: vimado's text canons must equal upstream's byte for byte.
  Value drift inside cards is still checked only by review: the #207 audit covered every `[m]` card once.
