---
status: accepted
---

# 22. vimado owns its BSP layout

Date: 2026-12-12

## Status

Accepted (plan approved by the maintainer on 2026-12-12, #17).

## Context

manga's `bsp` mapped to awesome's `fair.horizontal` as a stand-in. #17 named bling and machi as
candidates. Checked on 2026-12-12: bling (MIT) ships mstab, centered, vertical, horizontal and
equalarea, no BSP, and its repo is archived (2024-12). machi (Apache-2.0) is a manual layout: an
interactive split editor plus a switcher, wants a compositor, and is developed against awesome git
("hopefully works with 4.3"). Neither gives bspwm-style automatic splits, and vendoring either brings
code vimado would not use.

## Decision

**`bsp` is a vimado layout: a pure tree (`vimado/bsp.lua`) and a small awesome layout around it
(`vimado/layouts/bsp.lua`).**

- A tree per tag, leaves are window ids, reconciled with the tiled clients on every arrange.
- A new window splits the tag's last focused leaf along its longer side, new one second; a gone
  window's sibling takes its parent's space; awesome's `swapped` signal swaps leaves.
- The root split follows `master_width_factor`, so the `<C-w>` width keys and docstate's saved width
  work unchanged; inner splits halve. Per-node resize is left out (YAGNI).
- The tree is not persisted: a restart rebuilds it from client order.
- Its pictogram is vimado's, outside the design system's Layouts contract, until the design adds one.

## Consequences

- No dependency, licence or upstream to track; the split rules are busted-tested.
- `bsp` becomes a real layout name (no longer renamed to `fairh`); `fairh` keeps its own glyph.
- Index focus moves and the document's words walk client order, not the tree; directional moves
  are geometric and follow the tree.
- A restart can reshape a BSP line (same windows and widths, splits rebuilt in client order).
