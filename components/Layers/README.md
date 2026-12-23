# Layers

Client layers on screen (#733, epic #731): where a client lives gets its own channel, beside the #712 Insets mat (what it is). Tiled clients are the page and get neither look. `layers = false` turns it off.

**Picked: offset lift, dog-ear pin.**

- **Lift** (floating, not maximized, fullscreen, docked or a scratchpad). manga: a solid `fg-1` offset, `shadow-md`'s 4px; `ontop` deepens it to `shadow-lg`'s 6px. nahui: no soft shadow without a compositor, so a hairline echo, a 1px `border-strong` outline on `bg` 3px behind; `ontop` adds a second at 6px. Drawn in the client's own frame (right and bottom strips, beside the mat strips); the corner notches are cut by the client's shape, so the page shows through. A backend without client shapes (somewm) draws the strips without notches.
- **Pin** (sticky): the top-right corner folded, a 9px triangle, manga `fg-1`, nahui `accent`, the cut half the page's `bg`. In the floating titlebar's corner; a tiled sticky client's border corner.
- **With the mat** on a floating GUI, outside in: lift, border, titlebar, mat, keyline, app; the pin on the titlebar's corner.
- **Floating titlebar** (the drag handle, ADR 0030): a rule under the title in the lift's ink. manga 2px `fg-1` under a 1px `bg` line (3px ontop); nahui 1px `border-strong` (2px ontop).
- **Bar chips**: the sticky glyph after the floating one (`clientprops`), on chips and tabs.
- **Maximized and fullscreen** drop lift, pin and mat.
- No new tokens.
- **Not taken:** tone and block lifts, pushpin and tape pins, the lift replacing the mat, the titlebar inside the mat, a toned titlebar, chip dog-ears.
