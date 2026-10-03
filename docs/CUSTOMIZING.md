# Customizing vimado

All knobs live in `vimado/config.lua`.

## Core
- `modkey` — default `"Mod4"` (Super). Use `"Mod1"` for Alt.
- `terminal`, `editor`, `launcher_cmd`.
- `power` — `lock`, `reboot`, `shutdown` shell commands run by the power dialog
  (desk menu, right-click the desktop) and the native launcher fallback.
  Logout always calls `awesome.quit()`.

## Tags
`config.tags` is a 9-element list of `{ name, layout, ink }`:
- `layout` — one of `master, bsp, dwindle, spiral, cols-2, mono`.
- `ink` — one of `red, green, yellow, blue, magenta, cyan, white, black`.

## Per-tag inks
- `tag_inks = true` — each tag uses its own `ink`. `false` — `global_ink` everywhere.

## Wallpaper SFX
- `wallpaper_sfx` — one of the keys in `wallpaper_sfx_jp` (`"ZAWA ZAWA"`, `"KATA KATA"`,
  `"KIRA KIRA"`, `"DOON"`, `"SHIIN"`). Add your own `word = "かな"` pairs.

## Flavor toggles
- `show_registration`, `show_margin_notes`, `show_toast`, `titlebars_on_tiled`.

## Real BSP
Built-in `fair.horizontal` stands in for `bsp` (`fair` is `cols-2`). For true binary space partitioning, install
[bling](https://github.com/blingcorp/bling) or [machi](https://github.com/xinhaoyuan/layout-machi)
and swap `layouts.by_name.bsp` in `vimado/layouts.lua`.

## Colors
Edit `vimado/palette.lua` — it's the single source for every color and font in the theme.

## Night theme
Set `local theme = "night"` at the top of `vimado/config.lua` and restart awesome
(mod+ctrl+r). It swaps paper/ink and the 8 ANSI inks for Solarized Dark
(`palette.themes.night`) and points `launcher_cmd` at `rofi/manga-night.rasi`.
Avoid `ink = "black"` on night: it equals `paper_2` and nearly disappears.
