# OSD

The on-screen level shown after a volume or brightness key: a `Progress` inside the `Notification` frame, at the bottom centre of the focused screen.

**Provide** a `wm-osd` (add `is-muted` when muted) holding one `wm-progress` with `.name`, `.value` and `.track` > `.fill` (its width = the level). To place it on a `wm-desktop`, wrap it in `wm-osd-slot`.

- **Shown by** the volume up / down / mute keys and the brightness up / down keys. Nothing else opens it. It closes 1.5s after the last press, with no animation and no close button, and it never takes focus or input.
- **One box.** A key press while it's shown updates it and restarts the 1.5s timer. It never stacks. It shows on the focused screen.
- **Placement:** horizontally centred, 96px above the bottom of the work area, so it covers neither the empty-tag SHIIN bubble nor the middle of a window.
- **Frame:** 260px wide, 12px padding, `surface-4` on a `border-strong` border (1px nahui, 2px manga) with the skin's float shadow. manga gets the 4px hard `ink` offset. nahui's shadow is soft: awesome draws it only with a compositor, so vimado leaves it out.
- **Track:** the skin's Progress. manga: the name above, a 14px paper track with a 1.5px `ink` border, `ink` fill, the readout to its right. nahui: the name and readout on one row above a 6px `surface-0` pill, `accent` fill.
- **Text:** mono 11px. The name in `fg-1`, the readout in `fg-2`. Progress's own `fg-3` readout is 2.5:1 on nahui-midnight `surface-4`, so the OSD doesn't use it.
- **Muted:** the readout is the word and the fill turns `fg-3` (3:1 or better on the track in every theme). The level stays, so the bar shows what unmuting brings back.
- **Missing hardware:** without a mixer or a backlight device nothing shows. No error card.

| | nahui | manga |
|---|---|---|
| Names | `Volume`, `Brightness` | `vol`, `bri` |
| Readout | `45%`, `Muted` | `45%`, `mute` |

Sizes are 96 dpi at normal density. vimado scales them with `palette.px`. In awesome it is `vimado/osd.lua`; `vimado/gauge.lua` holds the per-skin values.

**Tokens:** `surface-4`, `border-strong`, `fg-1`, `fg-2`, `fg-3`, `accent` and `surface-0`, `border-subtle` (nahui), `bg` (manga paper), `shadow-md` (manga).
