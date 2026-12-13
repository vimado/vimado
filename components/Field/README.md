# Field

A form field: label, control, and a hint or an error.

**Provide** a `wm-field` with a `wm-field-label`, the control (`wm-input`, `wm-select`, …) and either a `wm-field-hint` or a `wm-field-error` (`has-error` on the field paints the control). Put fields side by side in `wm-field-row`.

- Labels: nahui `ui` 12px sentence case; manga mono 11px uppercase — a printed form.
- Hints: `fg-3` 11px in nahui; handwritten 17px in manga, Caveat Brush 400 (manga (t)ui inherits 700, a faux bold; #367).
- Errors: `danger` text in nahui; mono `accent` with a `※` in manga. Short and concrete.
