# BarTabs

The bar's tasklist as window tabs (#701, with #697; ADR 0030): tiled clients drop their titlebars and the focused tab carries the window, as if its titlebar were inlaid in the bar. One behaviour in both skins, each with its own look.

**Provide** a `wm-bar` whose middle is a row of tabs, one per client on the viewed lines in their line order (the gutter minimap's order). The **focus tab**: the app glyph (nahui: the 5px focus dot in `accent`), the property glyphs (see PropGlyphs), `app · title` centred, the mark bubble when set, then the window controls `– □ ×` (minimize, maximize, close). A **chip**, every other tab: the app glyph (nahui: the dot in `fg-4`), the name cut to `tasklist.max_chars`, the `floating` glyph for a floating client, the mark bubble, a `×` shown on hover (always at `touch` / `tv`). The overflow is one `+n`.

- **Widths.** Chips take their natural width, at most `--wm-task-max`. The focus tab takes the rest, at least 40% of the middle; with one client it is the whole middle. Too many: chips shrink to `--wm-task-min` (widest first), then the tail folds into `+n`. The focus tab never folds.
- **Room** (#707). Nothing beside the tabs keeps room they want: nahui's `Mod+r launcher` hint shortens to `Mod+r`, then hides, once the chips and the focus tab's whole title would not fit beside it; an empty tray takes no cell. A chip keeps its hover `×`'s room and centres glyph and name in it while the `×` is hidden, so its two sides match.
- **Focus mark.** manga: `task-bg-focus` with the 2px `task-rule-focus` underline, the app name uppercase in mono, controls in mono (`ctl-close-fg` close, hover inverts as on the titlebar). nahui: `task-bg-focus` with a 2px `accent` top bracket (the focused tag's mark), sentence case; controls are 24-grid pictograms in `fg-2`, hover `surface-3`. Dividers: manga the 1px dashed `ink-3`, nahui 1px `border-subtle`.
- **Clicks.** A chip focuses its client (a minimized one comes back); the focus tab ignores a click. Long press or middle-click opens the client actions (#323, #575). `×` closes; `–` minimizes, and the client stays as a dimmed chip.
- **Floating and dialog clients** keep their titlebar (their drag handle); their tab follows the same rules.
- **Other screens.** Each bar's focus tab is its screen's last-focused client, in chip colours and without controls; the focused screen's edge (Bar, #519) is unchanged.
- **Zen.** The bar hides, so tiled clients get the zen strip back; a hover on the edge or a mode reveals the tabs.
- **Old look.** `titlebars_on_tiled = true` restores the titlebars, today's Tasklist and the `ctls` cell.
- **Not taken** (ADR 0030): equal-width tabs, and per-client title strips by layout.
