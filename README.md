# vimado — an AwesomeWM rice

An ink-on-paper, halftone-and-speed-lines **manga** theme for [AwesomeWM](https://awesomewm.org)
v4.3. Numbered taglist, glyph layout indicator, per-tag ANSI inks, a Cairo-drawn SFX wallpaper,
a rofi launcher, manga-styled notifications, and print-page decorations.

![Tag 2 "ml" in the master layout: top wibar, aux side bar with sys widgets and now-playing](docs/screenshot.png)
<sub>Tag 2 · ml, master layout. Top wibar, aux side bar with sys widgets and the rotated now-playing strip.</sub>

## Features

- **Per-tag ANSI inks** — switching tags reskins the desktop accent (8 manga-tuned ANSI inks).
- **Cairo wallpaper** — paper noise + halftone + big rotated SFX word per tag. No PNG needed.
  Or put an image in a **koma** (コマ, a manga panel) on the desk, or **full bleed**, inked to match; per tag.
- **Top wibar** — accent launcher, aux-bar toggle, taglist (viewed tags, or all 9 with
  occupancy when the aux bar is hidden), glyph layoutbox, tasklist of viewed tags, systray,
  accent clock.
- **Aux side bar** (`mod+b`) — 32px paper column: tag indexes, cpu/mem/gpu/net/vol, rotated
  mpd/playerctl now-playing with play/pause and progress. Compacts on short screens; becomes a
  bottom row on portrait screens.
- **Rofi launcher** with a native `awful.menu` fallback when rofi is absent.
- **Command palette** (`mod+p`): one centred search over the apps, the desk menu's commands
  and every keybinding.
- **Desk menu** on right-click of the desktop: launcher, palette, layout cycle, restart, workspaces,
  and a **power · session** dialog (lock / logout / reboot / shutdown).
- **Manga notifications** (the design's dunst toast: ink header, accent `✦`, hard shadow),
  and ASCII `– □ ×` titlebars on every window (the tiled master wears an `M`) over a foot
  with `● master · <layout>` and the window title.
- Bundled **Iosevka Charon** + **Darumadrop One** + **Yusei Magic** (JP kana) + **Permanent Marker** (SFX) + **Caveat Brush** (hand notes) fonts.

## Screenshots

| | |
|---|---|
| ![Aux side bar hidden, all nine tags in the top bar](docs/screens/aux-hidden.png) | ![Night theme](docs/screens/night.png) |
| **`mod+b`** hides the aux bar; the top taglist then shows all 9 tags with occupancy dots. | **Night** theme (Solarized Dark): `theme = "night"` in your `config.lua`. |
| ![Rofi launcher](docs/screens/launcher.png) | ![Empty tag with the SHIIN bubble over the SFX wallpaper](docs/screens/empty-tag.png) |
| **`mod+r`** opens the rofi launcher (`rofi/manga.rasi`). | An **empty tag** shows the SHIIN bubble over the Cairo SFX wallpaper, in that tag's ink. |
| ![Desk menu on right-click of the desktop](docs/screens/desk-menu.png) | ![Power · session confirm dialog](docs/screens/power.png) |
| **Right-click** the desktop for the desk menu: launcher, palette, layout, restart, workspaces. | **logout / shutdown** opens the power dialog; commands come from `config.power`. |
| ![Panel wallpaper: an inked image framed as a koma on the desk](docs/screens/wall-panel.png) | ![Full-bleed wallpaper: an inked city skyline under the bars](docs/screens/wall-full.png) |
| `wallpaper_mode = "panel"`: your image as one **koma** on the desk. | `wallpaper_mode = "full"`: the image **full bleed**; set either per tag. |
| ![Notifications: a normal and a critical toast, top right](docs/screens/notify-paper.png) | ![Notifications in the night theme](docs/screens/notify-night.png) |
| **Notifications** in the tag's ink; critical ones turn red. `×` dismisses. | The same toasts in the **night** theme. |

![Command palette: apps, desk commands and keybindings in one search](docs/screens/palette.png)

**`mod+p`** opens the command palette: type to filter by name, category or keys (`ctl` finds
restart), `↑↓` to move, `enter` to run, `esc` to close. Rows like `mod+1..9` are reference only.

<img src="docs/screens/portrait.png" alt="Portrait screen: the aux bar becomes a bottom row" width="300" align="right">

On a **portrait** screen the aux bar turns into a bottom row: tags, sys widgets and the
now-playing strip with a horizontal progress bar. It also compacts on short screens
(names hidden below 720px, sys widgets below 540px) and rebuilds live when you rotate or
change resolution.

<br clear="right">

Regenerate every capture with `bin/capture-ui.sh` (nested Xephyr, demo terminals, PNG8 output).

## Install

```bash
git clone <this-repo> vimado && cd vimado
./install.sh            # writes ~/.config/awesome/rc.lua pointing at this checkout,
                        # seeds ~/.config/vimado/config.lua, installs fonts
#   ./install.sh --replace-rc  back up an existing rc.lua and replace it
#   ./install.sh --no-fonts    skip font install
```
The checkout stays where you cloned it (move it => rerun). An existing `rc.lua` is kept unless
you pass `--replace-rc` (install.sh then exits 1): vimado sets up tags, bars, keys and rules, so it can't be mixed into
another config. Nothing else in `~/.config/awesome` is touched; older copy/symlink installs are
migrated.
Log out and choose "awesome", or `mod+ctrl+r` to reload.

## Dependencies

| tool | used for | required? |
|------|----------|-----------|
| awesome 4.3 | the WM | yes |
| Iosevka Charon, Darumadrop One, Yusei Magic, Permanent Marker, Caveat Brush | fonts | bundled |
| rofi | launcher | optional (native fallback) |
| kitty | terminal | optional (configurable) |
| pamixer / amixer | volume | optional |
| nvidia-smi | gpu widget | optional |
| mpc / playerctl | now-playing | optional |

## Customize

Don't edit the checkout. Put overrides in `~/.config/vimado/config.lua` (or `$VIMADO_CONFIG`):
```lua
return { theme = "night", terminal = "foot", app_tags = { gimp = 3 } }
```
Only the keys you set change; the rest come from `vimado/defaults.lua`. See [docs/CUSTOMIZING.md](docs/CUSTOMIZING.md).

## Use as a library

The whole rice from your own `rc.lua`, with the checkout anywhere:
```lua
package.path = "/path/to/vimado/?.lua;/path/to/vimado/?/init.lua;" .. package.path
require("vimado").setup{ terminal = "foot", modkey = "Mod1" }   -- overrides config.lua
```
Or just pieces (these read the defaults, not your `config.lua`):
```lua
beautiful.init("/path/to/vimado/theme.lua")
local wibar = require("vimado.wibar")      -- ensure the repo is on package.path
awful.screen.connect_for_each_screen(function(s) wibar.setup(s) end)
```

## Keybindings (defaults)

| keys | action |
|------|--------|
| `mod+r` | launcher |
| `mod+p` | command palette |
| `mod+enter` | terminal |
| `mod+space` / `mod+shift+space` | next / prev layout |
| `mod+1..9` | view tag |
| `mod+ctrl+1..9`, shift+click tag | view tag alongside |
| `mod+b` | toggle aux side bar |
| `mod+shift+1..9` | move client to tag |
| `mod+j/k` | focus next/prev |
| `mod+h/l` | shrink/grow master |
| `mod+shift+c` | close client |
| `mod+s` | keybinding help |
| `mod+ctrl+r` | restart awesome |
| right-click desktop | desk menu (Esc / left-click to close) |

## License

MIT (code). Bundled fonts under SIL OFL 1.1 — see [docs/CREDITS.md](docs/CREDITS.md).
Original design: "Awesome WM · Manga Theme" (Claude Design handoff bundle).
