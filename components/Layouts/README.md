# Layouts

Tiling, named the awesomewm way. One vocabulary replaces manga's `mt-tile` names: `tile` ≈ `master`, `fair` ≈ `cols-2 × rows-2`, `max` ≈ `mono`.

**Provide** a `wm-tile` with `data-layout` = `tile` | `tileleft` | `tilebottom` | `fair` | `max`, its clients as children, and the stack wrapped in `wm-stack` for the `tile*` layouts.

- The gap between clients is `--wm-gap` (beautiful.useless_gap: 8px in both skins); the screen edge is `--wm-gap-outer` (8px nahui, 10px manga).
- manga's `bsp`, `dwindle` and `spiral` have no awesomewm equivalent and are not in the contract. Add them as layouts only if the WM gains them.
- Clients never set their own size; the layout does.
