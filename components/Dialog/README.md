# Dialog

A modal shown over a scrim, with variants that set its tone.

**Provide** a `wm-dialog` (`alert`, `confirm`, `success`; manga-only `spike`) with a `wm-dialog-head`, a `wm-dialog-body` holding a `wm-dialog-title`, and a `wm-dialog-foot` of buttons. Show one over content with `wm-dialog-stage`.

- Put the destructive action last as `danger`; the safe one stays plain.
- nahui: `surface-4`, hairline, soft large shadow; alert titles in `danger`. Scrim is a 45% dark wash.
- manga: 3.5px `ink` border, 6px hard shadow, tilted −1°, the variant's kaomoji stamped above the body (`(╯°□°)╯`, `(￣ヘ￣)`, `(˶ᵔ ᵕ ᵔ˶)`); alert heads in the accent. The scrim is 50% screentone.
- Width: 440px in nahui; 460px in manga, manga (t)ui's `max-width` (`--wm-dialog-w`). Both shrink to fit a narrower stage (#367).
