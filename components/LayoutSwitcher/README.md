# LayoutSwitcher

The popup shown while `Mod+Space` is held: every layout as a pictogram, the current one highlighted.

**Provide** one `wm-layoutpop-opt` button per layout (a 28px outline pictogram and its awesomewm name), `is-current` on the active one.

- Layouts: `scroll` (the default for new lines, #606), `tile`, `tileleft`, `tilebottom`, `fair`, `fairh`, `spiral`, `dwindle`, `max`, `fullscreen`, `floating` — the names the WM uses.
- Current: `--wm-sel-*` with an `accent` edge. Pictograms are diagrams, drawn the same in both skins.
- `scroll`: one whole column between two columns cut by the frame (their outer edges left open: the strip runs on past the screen). The same in both skins; it does not show the direction.
