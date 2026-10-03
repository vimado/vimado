# Customizing vimado

Defaults live in `vimado/defaults.lua`; don't edit the checkout. Override them in layers,
later wins:

1. `vimado/defaults.lua` — built-in.
2. User file — `$VIMADO_CONFIG`, else `${XDG_CONFIG_HOME:-~/.config}/vimado/config.lua`.
   Returns a table of just the keys you change (start from `config.example.lua`).
3. `require("vimado").setup{ ... }` in `rc.lua`.

Merging: maps merge (`app_tags`, `wallpaper_sfx_jp`; set a key to `false` to drop it),
lists replace (`tags`). Routes in `app_tags` that point past a shorter `tags` list are dropped.

Validation: an unknown key, wrong type, unknown theme/ink or bad tag skips the *whole user
file* with a critical notification (the rice still starts on defaults + `setup` opts).
The same mistake in `setup{}` opts raises: awesome falls back to its default config.

Restart awesome (mod+ctrl+r) after changes.

## Core
- `modkey` — default `"Mod4"` (Super). Use `"Mod1"` for Alt.
- `terminal`, `editor`, `launcher_cmd` (unset: rofi with this checkout's `rofi/*.rasi` for the theme).
- `power` — `lock`, `reboot`, `shutdown` shell commands run by the power dialog
  (desk menu, right-click the desktop) and the native launcher fallback. A map,
  so override just one: `power = { lock = "slock" }`. Logout always calls `awesome.quit()`.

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
Set `theme = "night"` in your config and restart awesome (mod+ctrl+r). It swaps paper/ink and the 8 ANSI inks for Solarized Dark
(`palette.themes.night`) and points `launcher_cmd` at `rofi/manga-night.rasi`.
Avoid `ink = "black"` on night: it equals `paper_2` and nearly disappears.
