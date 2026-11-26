# Customizing vimado

Defaults live in `vimado/defaults.lua`; don't edit the checkout. Override them in layers,
later wins:

1. `vimado/defaults.lua` — built-in.
2. User file — `$VIMADO_CONFIG`, else `${XDG_CONFIG_HOME:-~/.config}/vimado/config.lua`.
   Returns a table of just the keys you change (start from `config.example.lua`).
3. `require("vimado").setup{ ... }` in `rc.lua`.

Merging: maps merge (`app_tags`, `wallpaper_sfx_jp`, `wallpaper_images`; set a key to `false` to drop it),
lists replace (`tags`). Routes in `app_tags` that point past a shorter `tags` list are dropped.

Validation: an unknown key, wrong type, unknown theme/ink or bad tag skips the *whole user
file* with a critical notification (the rice still starts on defaults + `setup` opts).
The same mistake in `setup{}` opts raises: awesome falls back to its default config.

Restart awesome (mod+ctrl+r) after changes.

## Core
- `modkey` — default `"Mod4"` (Super). Use `"Mod1"` for Alt.
- `terminal`, `editor`, `launcher_cmd` (unset: rofi with `rofi/vimado.rasi`, coloured per open from the theme and the active tag's ink).
- `screenshot_cmd` — shell command for the Print key (pipes allowed); default
  `maim -s | xclip -selection clipboard -t image/png` (select a region, PNG to the clipboard).
- `power` — `lock`, `suspend`, `reboot`, `shutdown` shell commands run by the power dialog
  (desk menu, right-click the desktop) and the native launcher fallback. A map,
  so override just one: `power = { lock = "slock" }`. Logout always calls `awesome.quit()`.
  The default lock, `loginctl lock-session`, runs i3lock directly when awesome has no logind
  session ([session daemons](ASSETS.md#session-daemons)).
  `power.idle` (default `600`) is the seconds of inactivity before the X screensaver fires,
  which `vimado-xss-lock.service` locks on; `0` = never. vimado sets it with `xset s` at every
  start, so it overrides an `xset s` in `~/.xprofile`; DPMS is left alone.
- `battery` — `{ low = 15, critical = 5 }`: percent left, while discharging, at which the `bat`
  cell (side bar in manga, the bar in nahui) turns to the alert colour and a toast shows, once
  per crossing; critical stays up until dismissed. Read from `/sys/class/power_supply` every
  60 s; a machine without a battery gets no cell. Lid and suspend stay with logind.
- Keyboard layouts are X's, not vimado's: load them with `setxkbmap -layout us,es` (in
  `~/.xprofile`) or the X config. With more than one loaded the bar shows the active one before
  the clock; click it or press `mod+i` for the next.

## Tags
`config.tags` is a 9-element list of `{ name, layout?, ink, wallpaper? }`:
- `layout` — an awesomewm name: `tile, tileleft, tilebottom, fair, fairh, spiral, dwindle, max`
  (`fair` is side-by-side columns, `fairh` is `fair.horizontal` rows, `dwindle` is `spiral.dwindle`).
  Unset: `tile`, or `tilebottom` on a portrait screen (read when the tags are created).
  `mod+space` cycles them in that order (plus `fullscreen` and `floating`, which tags can't start on)
  and shows a switcher popup while `mod` is held. The bar's layout cell shows manga's labels:
  `tile` reads `MASTER`, `max` reads `MONO`, `fairh` reads `BSP`.
- The old mockup names are rejected with the new one: `master` → `tile`, `bsp` → `fairh`,
  `cols-2` → `fair`, `mono` → `max`.
- `ink` — one of `red, green, yellow, blue, magenta, cyan, white, black`.
- `wallpaper` — optional per-tag override, `{ mode = "panel", image = "~/art.png" }`
  (`image` optional: the mode's `wallpaper_images` entry). See *Wallpaper modes*.

## Per-tag inks
- `tag_inks = true` — each tag uses its own `ink`. `false` — `global_ink` everywhere.

## Wallpaper modes
- `wallpaper_mode` — the screen default:
  - `"pattern"` (default) — Cairo paper noise + halftone, no image.
  - `"panel"` — the image framed as one manga koma on the desk, captioned `fig. NN · desk`
    (`· tag` when the tag overrides it).
  - `"full"` — the image full bleed under the bars; the SFX word turns paper-on-ink.
- `wallpaper_images` — image per mode: `{ panel = ..., full = ... }`. Defaults are the bundled
  `wallpapers/cat-warrior.svg` and `wallpapers/city.svg`. Relative paths resolve against this
  checkout, `~/` against `$HOME`; any format gdk-pixbuf reads (PNG, JPEG, SVG, WebP...).
  An image that doesn't load falls back to `pattern` with a warning in awesome's log.
- `wallpaper_ink_print` — `true` (default) prints the image in ink: grayscale + contrast.
- **nahui** themes draw none of the manga desk: `pattern` shows the theme's own gradient
  (`wallpapers/nahui-midnight.svg`, `nahui-paper.svg`), `panel` and `full` both show the image
  full bleed in its own colours. A 4% grain goes on top; there is no SFX, screentone, frame,
  registration mark or margin note, and an empty tag reads "Nothing here yet."

## Wallpaper SFX
- `wallpaper_sfx` — one of the keys in `wallpaper_sfx_jp` (`"ZAWA ZAWA"`, `"KATA KATA"`,
  `"KIRA KIRA"`, `"DOON"`, `"SHIIN"`). Add your own `word = "かな"` pairs.

## Flavor toggles
- `show_registration`, `show_margin_notes`, `show_toast`, `titlebars_on_tiled` (default `true`;
  `false` keeps titlebar + foot on floating clients only). Clients that request no titlebar
  (Motif hints, e.g. frameless Electron apps) never get titlebar or foot.
- `warn_notify_owner` (default `true`) — at startup vimado checks who owns the notification D-Bus
  name and, if it isn't vimado, logs a warning and shows a toast naming the daemon (docs/ASSETS.md
  "Notifications"). `false` keeps a deliberate dunst/mako setup quiet; the check still runs.

## vimado AI
- `ai` — `false` (default), `true`, or vimado AI's options table (`{ ollama = { model = "…" } }`).
  Needs a local Ollama; `mod+g` toggles the chat. All options: [ai.md](ai.md).

## MCP
- `mcp` — `false` (default), `true` (tiers `read` + `act`) or `{ allow = { ... } }` listing tiers
  (`read`, `act`, `private`, `screen`, `danger`) and/or tool names. Lets an agent drive the session over
  `bin/vimado-mcp`: [mcp.md](mcp.md).

## Real BSP
Built-in `fairh` (`fair.horizontal`) stands in for manga's `bsp`. For true binary space partitioning, install
[bling](https://github.com/blingcorp/bling) or [machi](https://github.com/xinhaoyuan/layout-machi)
and swap `layouts.by_name.fairh` in `vimado/layouts.lua`.

## Colors
Colors come from the vimado design system's `tokens.json` (orphan branch `docs/vimado-design`), generated into
`vimado/tokens.lua` by `make gen-tokens` (`TOKENS_JSON=path` reads a local file instead; `make check-tokens`
reports drift). Don't edit `vimado/tokens.lua`; fonts and metrics live in `vimado/palette.lua`.

## Themes
Set `theme` in your config and restart awesome (mod+ctrl+r): `manga-kami` (default), `manga-yoru`,
`manga-yami`, `manga-kuro`, `manga-shiro` or `manga-sakura`. The id prefix picks the skin: `nahui-midnight`
and `nahui-paper` select the nahui skin, which so far changes the colours, the launcher accent, the
8px screen edge, the top bar, the titlebars and the wallpaper (see *Wallpaper modes*). The old ids `paper` and `night` were renamed to `manga-kami` and
`manga-yoru`; using them skips your config with a notification naming the new id.

## Kitty
With `terminal = "kitty"` and `kitty = true` (default), vimado writes `~/.config/kitty/vimado.conf` (the theme's
colours, the tag ink on the cursor) at startup and on every ink change, then sends `SIGUSR1`
to your kitty processes so they reload. Add `include vimado.conf` to your `kitty.conf` (install.sh prints it;
it never edits kitty.conf). Each reload also resets a font size changed with ctrl+shift+=. In manga
themes it also sets the font to the bundled Iosevka Charon Mono (kitty takes monospace faces only, so not
the chrome's Iosevka Charon). To keep another, put your own `font_family`, `bold_font`, `italic_font` and
`bold_italic_font` after the include: vimado.conf sets all four. It needs the font installed (install.sh does). `kitty = false`
turns it off. `kitty/vimado-<theme>.conf` (linked into `~/.config/kitty/themes/`) are the colour-only themes
for `kitten themes`, generated by `make gen-kitty`; no remote control (`allow_remote_control`) is needed.

## GTK
With `gtk = true` (default), vimado themes GTK 3 and libadwaita apps from the theme and the tag ink
(`vimado/gtk.lua`), at startup and once the ink settles after a change (150 ms, so a quick run of
tag switches flips once):

- **GTK 3**: two theme dirs, `$XDG_DATA_HOME/themes/vimado-a` and `vimado-b` (Adwaita plus a colour
  layer of selector rules). GTK 3 never re-reads a stylesheet it loaded, so vimado writes the new CSS
  and flips `Net/ThemeName` between the two in `$XDG_RUNTIME_DIR/vimado/xsettingsd.conf`, then reloads
  `vimado-xsettingsd.service` (enabled by install.sh): open windows repaint in under a second. Rows
  of a tree view keep the old ink until they are redrawn (hover, scroll).
- **libadwaita** (GTK 4): `~/.config/gtk-4.0/gtk.css`, as libadwaita's named colours. libadwaita
  reads it at start only: a running app keeps its ink, a newly started one gets the current one.
  Plain GTK 4 apps without libadwaita keep GTK's default theme.
- `~/.config/gtk-3.0/settings.ini`: `gtk-theme-name=vimado-a` (the fallback without xsettingsd),
  the font (Inter 10) and `gtk-application-prefer-dark-theme` for dark themes.
  `~/.config/gtk-4.0/settings.ini`: the font only.

vimado rewrites only files that start with its marker line, checked before every write; a
`settings.ini` or `gtk-4.0/gtk.css` you wrote yourself is kept, with one warning. Your own
`gtk-3.0/settings.ini` also turns the GTK 3 part off: vimado writes an empty xsettingsd config, so
your theme and font win. A nested vimado (Xephyr: `VIMADO_SESSION=0` or `VIMADO_NESTED=1`) writes no
GTK files unless `XDG_CONFIG_HOME`, `XDG_DATA_HOME` and `XDG_RUNTIME_DIR` all point away from
yours, and never reloads the session's xsettingsd. To stop: `gtk = false`, then delete the
marked files and `systemctl --user disable --now vimado-xsettingsd.service`. Without xsettingsd, GTK 3
apps take the ink of the moment they start. `gtk/vimado-<theme>.gtk{3,4}.css` are the committed
renders (theme accent), generated by `make gen-gtk`. Icon and cursor themes are left to the system.
