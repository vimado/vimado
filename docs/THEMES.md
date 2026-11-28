# Themes, density and screens

How vimado looks, and how it adapts to the screen. The knobs are in
[CUSTOMIZING.md](CUSTOMIZING.md); every image here comes from `bin/capture-ui.sh`
([CONTRIBUTING.md](../CONTRIBUTING.md#captures)).

## Themes

`theme = "<id>"` in your `config.lua` (restart to apply) picks one of the ten themes of the vimado
design system. The id prefix picks the skin: six **manga** themes, and four **nahui** ones, in
progress (#32): its colours, launcher accent, top bar, titlebars and wallpaper so far
([CUSTOMIZING.md](CUSTOMIZING.md#themes)).

| | | |
|---|---|---|
| ![manga-kami](screens/theme-manga-kami.png) | ![manga-yoru](screens/theme-manga-yoru.png) | ![manga-yami](screens/theme-manga-yami.png) |
| `manga-kami` 紙 newsprint (default) | `manga-yoru` 夜 indigo night | `manga-yami` 闇 sumi night |
| ![manga-kuro](screens/theme-manga-kuro.png) | ![manga-shiro](screens/theme-manga-shiro.png) | ![manga-sakura](screens/theme-manga-sakura.png) |
| `manga-kuro` 黒 true black (OLED) | `manga-shiro` 白 true white (print) | `manga-sakura` 桜 blossom pink |
| ![nahui-midnight](screens/theme-nahui-midnight.png) | ![nahui-paper](screens/theme-nahui-paper.png) | |
| `nahui-midnight` amber on near-black | `nahui-paper` amber on paper | |
| ![nahui-forest](screens/theme-nahui-forest.png) | ![nahui-forest-light](screens/theme-nahui-forest-light.png) | |
| `nahui-forest` Atelier Forest, blue accent | `nahui-forest-light` the same palette on light | |

## Tour

| | |
|---|---|
| ![Aux side bar hidden, all nine tags in the top bar](screens/aux-hidden.png) | ![Rofi launcher](screens/launcher.png) |
| **`mod+b`** hides the aux bar; the top taglist then shows all 9 tags with occupancy dots. | **`mod+r`** opens the rofi launcher (`rofi/vimado.rasi`, themed live). |
| ![Empty tag with the SHIIN bubble over the SFX wallpaper](screens/empty-tag.png) | ![Desk menu on right-click of the desktop](screens/desk-menu.png) |
| An **empty tag** shows the SHIIN bubble over the Cairo SFX wallpaper, in that tag's ink. | **Right-click** the desktop for the desk menu: launcher, palette, layout, restart, workspaces. |
| ![Power · session confirm dialog](screens/power.png) | ![Key hint strip while no client has focus](screens/keyhint.png) |
| **logout / shutdown** opens the power dialog; commands come from `config.power`. | `keyhint = true`: five key hints while no client has focus. |
| ![Panel wallpaper: an inked image framed as a koma on the desk](screens/wall-panel.png) | ![Full-bleed wallpaper: an inked city skyline under the bars](screens/wall-full.png) |
| `wallpaper_mode = "panel"`: your image as one **koma** on the desk. | `wallpaper_mode = "full"`: the image **full bleed**; set either per tag. |
| ![Notifications: a normal and a critical toast, top right](screens/notify-manga-kami.png) | ![Notifications in the manga-yoru theme](screens/notify-manga-yoru.png) |
| **Notifications** in the tag's ink; critical ones turn red. `×` dismisses. | The same toasts in **manga-yoru**. |

The command palette, the layout switcher and every modal mode are shown in
[KEYBINDINGS.md](KEYBINDINGS.md).

## Density

`density = "normal" | "touch" | "tv"` in your `config.lua` (restart awesome to apply, like `theme`)
resizes the chrome: `vimado/density.lua` merges one table over `palette.metrics` at setup, so the
bars, titlebars, gaps, wallpaper and borders all follow.

| | normal | touch | tv |
|---|---|---|---|
| bar height | 28 | 40 | 64 |
| bar pad | 14 | 14 | 22 |
| tag hit min | 22 | 44 | 56 |
| task max | 200 | 280 | 360 |
| chrome font | 11px | 14px | 18px |
| gap / edge | 8 / 10 | 12 / 12 | 20 / 24 |
| client border | 2 | 3 | 4 |

The aux bar (side width / bottom height) is 32 / 28, 44 / 40 and 64 / 64. Only the chrome
fonts scale (`mono*`); the wordmark and wallpaper type do not.

![The tv density: a 64 px bar and larger chrome type](screens/density-tv.png)

## DPI

The px above are at 96 dpi. vimado reads the session DPI at startup (`Xft.dpi`, else the X
server's) and scales every px metric by `dpi / 96`, the same factor Pango applies to the pt
fonts, so bars, titlebars, popups and pictograms grow with the type; the rofi launcher gets
`-dpi` (its theme sizes are mm). There is no vimado knob: set it for the whole session
([INSTALL.md](../INSTALL.md#dpi)).

Per-profile captures (13" 1920x1200 / 2880x1800, 15" 1920x1080, 27" 4K at 120–192 dpi) live in
[`screens/dpi/`](screens/dpi/); try one with `bin/test-xephyr.sh -r WxH -D DPI`.

## Portrait and short screens

<img src="screens/portrait.png" alt="Portrait screen: the aux bar becomes a bottom row" width="300" align="right">

On a **portrait** screen the aux bar turns into a bottom row: tags, sys widgets and the
now-playing strip with a horizontal progress bar. It also compacts on short screens
(names hidden below 720px, sys widgets below 540px) and rebuilds live when you rotate or
change resolution. Tags without their own layout start in `tilebottom` there (chosen when
the tags are created, not on rotate).

<br clear="right">
