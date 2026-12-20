# Layouts

Tiling, named the awesomewm way. One vocabulary replaces manga's `mt-tile` names: `tile` ≈ `master`, `fair` ≈ `cols-2 × rows-2`, `max` ≈ `mono`.

**Provide** a `wm-tile` with `data-layout` = `scroll` | `tile` | `tileleft` | `tilebottom` | `fair` | `fairh` | `spiral` | `dwindle` | `max`, its clients as children, and the stack wrapped in `wm-stack` for the `tile*` layouts.

- The gap between clients is `--wm-gap` (8px in both skins); the screen edge is `--wm-gap-outer` (8px nahui, 10px manga). awesomewm applies `useless_gap` on every side, so set it to half the gap (4) and make up the edge with `s.padding`.
- `spiral` and `dwindle` are awesomewm's `spiral` and `spiral.dwindle`; `fairh` is `fair.horizontal`.
- manga's `bsp` has no awesomewm equivalent and is not in the contract; vimado maps it to `fairh` until it gains a real BSP layout.
- The layout cell's text is skin copy, not vocabulary: manga labels `tile` as `MASTER`, `max` as `MONO`.
- Clients never set their own size; the layout does.

## scroll (proposed, #606, ADR 0027)

A line as a strip (PaperWM, niri): its clients sit side by side in columns, one client per column, in `mod+j` order; each column keeps its own width fraction and the strip runs past the screen edge. The view follows the cursor and snaps (no animation). It is the default layout for new lines; a user's `layout` and a line's saved layout win.

**Provide** a `wm-tile data-layout="scroll"` with `data-edge="tabs"` (default) or `"cut"`, the on-screen clients as children with `--col` (their width fraction, e.g. `.5`), and a `wm-edge-tab` before the first and/or after the last client on each side with hidden words.

- **Left to right in both skins** (ADR 0027, amended for #610). Word 1 is at the left edge and new words go to the right, in manga too: the tasklist, the gutter minimap, tag order and `h` / `l` all run left to right, so a right-to-left strip moved focus left while the tasklist moved right. Consistency wins over manga's reading direction. `--wm-strip-dir` is `ltr` in both skins.
- **Off screen = parked.** A column that does not fit whole is not drawn (vimado parks it far away, never minimized or hidden: it stays a word in the gutter and tasklist).
- **Edge tab** (`wm-edge-tab`, `data-side="before" | "after"`, in strip terms): vimado's chrome at a screen edge with hidden words, the gutter's look in both skins: `aux-bg`, an `--wm-aux-hair` rule on its inner side (nahui `aux-rule`, manga `aux-fg` ink), a chevron pointing out (`aux-label`), the **next hidden word as a gutter piece** (label or class initial, its state ink: marked, urgent, agent) and **`+n`, the hidden words on that side**. Its width is `hit_min` (22 / 44 / 56px by density) and it runs the stage's height: one tap scrolls one column that way. The strip's viewport is the workarea less the tabs shown. No tab on an edge with nothing beyond it.
- **`edge = "cut"`** (opt-in, `scroll = { edge = "cut" }`): columns sit at their true strip x and the screen edge cuts the one that straddles it (niri). Only with a single screen; with several, vimado falls back to tabs (a cut part would show on the next monitor). Fully hidden columns are still parked.
- The gutter marks which of the line's cells are on screen: see Gutter.
