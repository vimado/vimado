# Accordion

Sections that open and close.

**Provide** `wm-accordion-item`s (`is-open`) each holding a `wm-accordion-head` button (with an empty `wm-accordion-mark`) and a `wm-accordion-body`; `data-multiple` on the container lets several stay open.

- Marker from the skin: `▸` / `▾` in nahui, `[+]` / `[−]` in manga.
- Open head: plain `fg-1` in nahui, an `ink` inversion in manga.
- `Vimado.mount()` toggles; without it the markup is static.
