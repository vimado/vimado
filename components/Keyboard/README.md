# Keyboard

vimado's on-screen keyboard: a strip docked at the bottom of one screen, with a strut, that types into the focused client and reaches the modal layer by touch (decided on #462, ADR 0026; code #463-#465).

**Provide** a `wm-osk` holding a `wm-osk-vimado` row and one `wm-osk-row` per character row, each of `wm-osk-key` cells. A key's label is its text; a wide key sets `--u` (its width in key units; 1 by default). Add `data-key="mod|esc|normal|palette|launch|group|hide"` on the vimado row's keys, `data-mode="normal"` on the normal-mode key, and `wm-osk-group` on the keyboard-layout cell. To place it on a `wm-desktop`, wrap it in `wm-osk-slot`.

- **Shown by** the normal-mode key `Zk` (`mod+shift+z k`), the bar's keyboard button and the palette command `osk`; hidden by the same three, the vimado row's hide key, and any hardware key press. Never by a text field taking focus: X11 has no text-input protocol. Tablet mode (#470 / #472) shows it on fold and hides it on unfold.
- **One keyboard,** on the screen that was focused when it was shown. It stays there until hidden. It reserves its height as a strut, so tiled clients shrink above it and nothing is covered. It never takes focus.
- **The vimado row** (top) is vimado's, not a key row: flat cells in the mono face, no caps, on the strip's own background with a rule below. Left to right: `mod` (sticky), `esc`, normal mode (the `mode-normal` ink as a 2px underline, the Modal card's mark), the palette, the launcher; at the right end the keyboard layout (the xkb group's name, like the bar's layout cell; tap = next group) and the hide key. Labels: nahui `Mod`, `Esc`, `Normal`, `Palette`, `Apps`, `▾`; manga `mod`, `esc`, `normal`, `palette`, `apps`, `▾`.
- **Character rows** (terminal layout): digits and backspace; tab and qwerty; the home row and enter; shift and the bottom letters; the symbol layer key (`?123`, `abc` in it), `ctrl`, `alt`, space, the arrows. Caps show the active group's keysyms: with `es` the home row gains `ñ`. The symbol layer swaps the four upper rows; shift shows capitals.
- **Caps** are the Kbd card's, larger: nahui `surface-2`, a 1px `border-default` border with a 2px bottom, `inner-lift`; manga `paper` (`bg`), the skin's thin panel border in `fg-1` with a 2px bottom, the hard `shadow-press`. Labels in the mono face: characters in `fg-1`, the modifiers and named keys in `fg-2`, smaller (the table), in both skins (`fg-3` is 3.4:1 on nahui-midnight's `surface-2`, under the 4.5:1 floor).
- **States** (one at a time per key):
  - *pressed*, while the finger is down and while it repeats: nahui `accent-soft` cap with `fg-1` text; manga inverts (`fg-1` cap, `bg` text) and drops the shadow.
  - *latched*, a sticky modifier tapped once (it applies to the next key): the cap's 2px bottom edge turns `accent`.
  - *locked*, tapped twice: an `accent` cap with `accent-fg` text, until tapped again. `accent-fg` on `accent` is 3.8:1 in nahui-paper: the label is the cue's second channel, the fill the first.
- **Accent budget:** the keyboard is outside the bar's. Only modifier states and the pressed cap (nahui) use it.
- **Strip:** `surface-1`, with a 1px `border-default` top edge in nahui and a 2px `fg-1` rule in manga.

**Density.** A key's side is the density's `hit_min`, so every key meets the touch floor. The `normal` size exists (it works with a mouse), but the keyboard is meant for `touch` and `tv`.

| density | key | gap | padding | label | named key, vimado row | strip height (6 rows) |
|---|---|---|---|---|---|---|
| normal | 22px | 3px | 4px | 11px | 9px | 155px |
| touch | 44px | 4px | 8px | 15px | 12px | 300px |
| tv | 56px | 6px | 10px | 20px | 15px | 386px |

Keys stretch to fill the screen's width; the sizes above are their minimum and their height. Sizes are 96 dpi; vimado scales them with `palette.px`. In awesome: `vimado/osk.lua` (the model, the geometry, the hit test) and `vimado/oskbar.lua` (the wibox, drawn with vimado/draw).

**Bar button.** On the bar at `touch` and `tv` density, before the keyboard-layout cell: nahui a 24-grid keyboard pictogram in `fg-2`, manga the word `kbd` in mono in `task-fg-normal`, the tray's ink (`fg-2` is ink on the ink bar, 1.26 to 1.42:1; `skin.traits.bar_button_ink`, #634). It is a `wm-widget`-sized hit (`--wm-task-ctl-hit` wide). With the keyboard shown the glyph turns `fg-1` (manga `wibar-fg`).

**External keyboard.** With `osk = { cmd = ... }` (Onboard on X11, wvkbd on somewm) vimado draws none of this: the toggle shows and hides that program, themed from the same tokens, and there is no vimado row.

**Tokens:** `surface-1`, `surface-2`, `border-default`, `fg-1`, `fg-2`, `accent`, `accent-soft`, `accent-fg`, `bg` (manga paper), `inner-lift` (nahui), `shadow-press` (manga), the `mode-normal` ink.
