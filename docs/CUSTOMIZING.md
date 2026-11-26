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
- `file_manager` — default `"thunar"`; the "Files" entry in the desk menu, the palette and the
  launcher fallback. Any command works. Never run `pcmanfm-qt --desktop` alongside vimado: it paints
  over `vimado/wallpaper.lua` and `vimado/deskmenu.lua`.
- `screenshot_cmd` — shell command that replaces Print's action (pipes allowed); unset by default.
  Without it Print screenshots a region, `shift+Print` the focused window and `mod+Print` the screen
  (maim + xclip): a PNG goes to `Screenshots/` in the pictures dir (`$XDG_PICTURES_DIR`, else `~/.config/user-dirs.dirs`, else `~/Pictures`), to the
  clipboard, and a toast shows its path. The two other keys always use the built-in.
- `power` — `lock`, `suspend`, `reboot`, `shutdown` shell commands run by the power dialog
  (desk menu, right-click the desktop) and the native launcher fallback. A map,
  so override just one: `power = { lock = "slock" }`. Logout always calls `awesome.quit()`.
  The default lock, `loginctl lock-session`, runs i3lock directly when awesome has no logind
  session ([session daemons](ASSETS.md#session-daemons)).
  `power.idle` (default `600`) is the seconds of inactivity before the X screensaver fires,
  which `vimado-xss-lock.service` locks on; `0` = never. vimado sets it with `xset s` at every
  start, so it overrides an `xset s` in `~/.xprofile`.
  `power.blank` (default `900`) is the seconds of inactivity before DPMS turns the screen off
  (`xset +dpms dpms`, one timeout for standby, suspend and off); `0` = DPMS off. Like `idle`, it
  is set at every start, so it overrides an `xset dpms` in `~/.xprofile`. Skipped, with a
  warning in awesome's log, on a server without DPMS (Xephyr, Xvfb, xpra).
  `power.suspend_after` (default `0` = never) is the seconds after the idle lock before
  `power.suspend` runs, once per idle period. vimado reads awesome's own logind session
  (`IdleHint`, `LockedHint`, `IdleSinceHint`), which an X session only gets while
  `vimado-xss-lock.service` runs: without xss-lock or a logind session (lingering xpra) it never
  fires (a warning in awesome's log says so), and it needs `power.idle` > 0 (validation rejects
  it otherwise). The system-wide alternative is a root `logind.conf.d` drop-in with `IdleAction=suspend`.
  `power.critical_action` (default `"suspend"`; `"hibernate"`, `"poweroff"` or `false`) runs one
  poll (60 s) after the battery crosses `battery.critical`, unless it is plugged in by then;
  once per crossing, also across a `mod+ctrl+r` (a marker in `$XDG_RUNTIME_DIR/vimado/`).
  `suspend` and `poweroff` run `power.suspend` / `power.shutdown`. A nested or capture vimado
  (`VIMADO_SESSION=0` or `VIMADO_NESTED=1`, so also `bin/test-xephyr.sh -s`) never runs it nor
  `suspend_after`.
  Idle doesn't yet know about a playing video: nothing owns `org.freedesktop.ScreenSaver` (#146).
- `battery` — `{ low = 15, critical = 5 }`: percent left, while discharging, at which the `bat`
  cell (side bar in manga, the bar in nahui) turns to the alert colour and a toast shows, once
  per crossing; critical stays up until dismissed. Read from `/sys/class/power_supply` every
  60 s; a machine without a battery gets no cell. The action at critical is
  `power.critical_action`.
- Lid, power and sleep keys stay with logind (`HandleLidSwitch`, `HandlePowerKey`,
  `HandleSuspendKey` in `logind.conf`); vimado binds none of them. If you add a power daemon
  (xfce4-power-manager), leave its lid handling off or tell logind to ignore the lid, or both act.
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
