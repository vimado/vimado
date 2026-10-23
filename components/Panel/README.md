# Panel

A framed content region. In manga it is a koma (3.5px `ink` border on `paper-2`); in nahui a card-like section (`surface-1`, hairline, `r-2`).

**Provide** content in `wm-panel-body` (so it sits above screentone and speed lines), and optionally a `wm-panel-label` ribbon (frame number + title), `fit` / `tall` / `flat`, and `splash` (manga's 5px border; one per page).

- Panels are chrome; components are content. Lay panels out with `Koma`.
- Decorations (`wm-ht`, `wm-speed`, `wm-sfx`, `wm-caption`) go inside a panel; nahui draws none of them except the caption.
