# Kitty

The terminal theme: kitty's 16 colours, cursor, selection, borders and tab bar, taken from the tokens in every theme, so a terminal client looks like the `tui` client body it sits in. The preview shows the selected theme; switch themes to review the others.

**Split ownership.** The 16 colours, selection and `url_color` follow manga (t)ui `Kitty` (its `tools/kitty_theme.py`, not part of this system) in the manga themes; vimado owns the WM half: cursor per tag ink, borders, tab bar, font and the live `vimado.conf`.

**Provide** nothing: a generator writes one `vimado-<theme>.conf` per theme from `tokens.json`, and the WM writes `~/.config/kitty/vimado.conf` for the active theme and tag ink. Never copy hex values into a kitty config by hand.

This is chrome, like the Launcher's palette: vimado colours the terminal and draws nothing inside it.

| kitty key | token | note |
|---|---|---|
| `background` / `foreground` | `surface-0` / `fg-1` | the same ground as `.wm-client-body.tui` |
| `color0` | `term-black` | `ansi-black` is `ink`, which is cream on dark themes; colour 0 stays the dark end |
| `color1`–`color7` | `ansi-red` … `ansi-white` | |
| `color8`–`color15` | `ansi-bright-black` … `ansi-bright-white` | bright = more contrast: deeper ink on light grounds, lighter on dark ones |
| `cursor` / `cursor_text_color` | `accent` / `accent-fg` | follows the tag's `data-ink` |
| `selection_background` / `selection_foreground` | `row-active-bg` / `row-active-fg` | the Launcher's active row: an `ink` inversion in manga, amber in nahui |
| `active_border_color` / `inactive_border_color` / `bell_border_color` | `client-border-focus` / `-normal` / `-urgent` | kitty's own splits |
| `active_tab_*` / `inactive_tab_*`, `tab_bar_background` | `tag-bg-focus`, `tag-fg-focus` / `wibar-bg`, `wibar-fg` | the tab bar reads as a small Bar |
| `url_color` | `ansi-blue` | |

- **Cursor.** `cursor_shape beam`, thick, blinking at `wm-cursor`'s 1s step (`cursor_blink_interval 0.5`); `0` when motion is reduced. The only thing that follows the per-tag ink: the 16 colours stay fixed, so program output doesn't change colour when you switch tags.
- **Font.** `--wm-font-mono`: Iosevka Charon in manga, JetBrains Mono in nahui. The font goes only in `vimado.conf`; the per-theme files hold colours only, so `kitten themes` can use them.
- **rgba tokens** (nahui `client-border-normal`) are blended over `surface-0` first: kitty takes `#rrggbb` only.
