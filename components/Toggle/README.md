# Toggle

On/off switches and checkboxes. The markup is identical; the skin draws the marker.

**Provide** a real `<input type="checkbox">` followed by `wm-toggle-switch` inside a `<label class="wm-toggle">`; for a checkbox, a `wm-check` (`is-on`) with a `wm-check-box`.

- nahui: a 30×18 pill with a knob, and a 16px filled checkbox. manga: ASCII markers — `[ ON  ]` / `[ OFF ]` and `[x]` / `[ ]` — in `mono`.
- On state is `accent` / `accent-fg` in both skins.
- Keyboard focus lands on the hidden input and is drawn on the switch.

**Radio** (`wm-radio`, `is-on`): a 16px circle with an amber dot in nahui; `( )` / `(●)` in manga. Group in a `role="radiogroup"`.
