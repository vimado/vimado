# Layouts

Tiling, named the awesomewm way. One vocabulary replaces manga's `mt-tile` names: `tile` ≈ `master`, `fair` ≈ `cols-2 × rows-2`, `max` ≈ `mono`.

**Provide** a `wm-tile` with `data-layout` = `tile` | `tileleft` | `tilebottom` | `fair` | `fairh` | `spiral` | `dwindle` | `max`, its clients as children, and the stack wrapped in `wm-stack` for the `tile*` layouts.

- The gap between clients is `--wm-gap` (8px in both skins); the screen edge is `--wm-gap-outer` (8px nahui, 10px manga). awesomewm applies `useless_gap` on every side, so set it to half the gap (4) and make up the edge with `s.padding`.
- `spiral` and `dwindle` are awesomewm's `spiral` and `spiral.dwindle`; `fairh` is `fair.horizontal`.
- manga's `bsp` has no awesomewm equivalent and is not in the contract; vimado maps it to `fairh` until it gains a real BSP layout.
- The layout cell's text is skin copy, not vocabulary: manga labels `tile` as `MASTER`, `max` as `MONO`.
- Clients never set their own size; the layout does.
