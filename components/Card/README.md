# Card

A content unit inside a panel or client: a `wm-strip` head, `wm-card-body`, `wm-card-foot`; `wm-card-media` first for a media card.

**Provide** the parts as children; optionally `lift` (the skin's small shadow), `compact`, `action` (an emphasised call-to-action card), and for a stat card a body holding `.stat-label`, `.stat-value` and `.stat-delta`.

- Stat values are set in the display face: Inter Tight 700 28px in nahui, Darumadrop One 38px in manga.
- `action`: `accent-soft` with amber text in nahui; an inverted `ink` card with a handwritten line in manga.
- Media placeholders take screentone on `paper-2` in manga and a plain `surface-0` in nahui.
- Use numbers, dates and file names as content: "▲ 18 this week", not "growing".
