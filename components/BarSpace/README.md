# BarSpace

Bar and gutter space (#764, epic #762): how the top bar and the side gutter share the chrome. With the gutter on, the bar hands it the clock, tray, buttons and launcher; with it off, the bar's numbers grow into a stacked-card minimap; `gutter = "auto"` flips between them by line count.

**Picked: 1A foot block, 2A spine, 3A glyph chips, 4A nahui compaction, 5A plain swap.**

- **Gutter items** (#766). While the gutter shows, `launcher`, `clock`, `tray`, `kbd` (layout), `palette` and `osk` leave the bar for the gutter; they go back to their `wibar.*` slots when it hides.
  - Head: the launcher (the ビ mark, FullGutter 6: manga heavy strokes on the `launch-bg` block, nahui a hairline in `accent`), centred, above line 1.
  - Foot, top to bottom: the palette and osk buttons (`touch` / `tv` only, as in the bar), the layout cell, the tray, the clock.
  - Tray: the one `wibox.widget.systray`, `set_horizontal(false)`, `set_base_size(16)`, `systray_icon_spacing` 4: one centred column of 16px icons (4.3 draws a vertical systray as one column; it cannot wrap into rows).
  - Clock: two lines of digits, `%H` over `%M`, bold mono 20px, the day (`%a %d`) under them in 9px; manga on the `clock-bg` block with the `clock-day-bg` badge, nahui plain `aux-fg`. A fixed format: `wibar.clock_format` stays the bar's.
  - The bar keeps: manga `▮` · viewed line named · layout | tabs |; nahui viewed line named · layout | tabs |; mode, reg, agent and AI when they show.
- **Bar minimap with the gutter off** (#767). The bar's taglist becomes a deck on one vimado/draw canvas: each line a card (`aux-bg`, 1px `aux-fg`; nahui `border-strong`, 2px radius), bar height - 8px tall.
  - The viewed card is on top (1.5px edge, manga a 2px `fg-1` offset), its number in `accent`, then its clients as 13px shogi pieces (the gutter's, scaled).
  - Spine: lines before it peek out on its left, those after on its right, 15px slivers with the number (a closed fold its range), each 1.5px lower the farther from the viewed card.
  - Paragraph ink: a 2px top edge in `ansi-<ink>` (manga); nahui adds a 3px gap between paragraphs. Urgent: the card and number in `client-border-urgent`. A mark: the `task-mark` badge on the sliver's top-right.
  - Click a card or sliver: view its line; scroll over the deck: step lines. One line: one card.
- **Crowded line** (#768). bartab.plan gains one step: chips shrink to `--wm-task-min` (56px), then go glyph-only from the tail (app glyph + the 2-column minimap label, 40px, name in the tooltip, mark and urgent kept), then the tail folds into `+n`. `+n` opens a drop list under the bar of the folded clients (glyph, name, mark; click focuses; filled in `accent` while open). With the items in the gutter, 14 clients fit at 1280 px on the 56px floor.
- **nahui bar compaction** (#769). While the gutter shows: no `sys` cell (it is the gutter's), the `Mod+r launcher` hint becomes one 24-grid launcher glyph (the ビ, `launcher` in lineicons) (click: the launcher; tooltip `Mod+r`), cell padding 8 → 6px and gaps 4 → 2px. Gutter hidden: today's bar.
- **Auto gutter** (#765). `gutter = "auto"`: shown with two or more lines that hold clients (an empty line does not count), hidden with one. One repaint: the gutter shows, the items move (above), the deck gives way to the viewed line's tag; the page re-tiles once. Nothing marks a hidden gutter. `Zb` pins the choice until the next `Zb` (manga's `▮` reads pinned).
- No new tokens.
- **Not taken:** a head clock and a button row with a folio clock (1); a pile with a count and dotted slivers (2); two-row tabs and class groups (3); no launcher cell and a bare sys spark with a keycap hint (4); a 3px rail while hidden and the bar dropping its tag while the gutter shows (5).
