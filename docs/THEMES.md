# Themes, density and screens

How vimado looks, and how it adapts to the screen. The knobs are in
[CUSTOMIZING.md](CUSTOMIZING.md); every image here comes from `bin/capture-ui.sh`
([CONTRIBUTING.md](../CONTRIBUTING.md#captures)).

## Themes

`theme = "<id>"` in your `config.lua` (restart to apply) picks one of the vimado design system's
themes. The id prefix picks the skin: **manga** (ink on newsprint, loud) or **nahui** (dense, calm).
Both have the same features and keys; only the drawing and the wording differ
([CUSTOMIZING.md](CUSTOMIZING.md#themes)).

### manga

<!-- gen:themes:manga:start -->
| theme | screenshot | accent | bg | fg |
|-------|------------|--------|----|----|
| `manga-kami` 紙 newsprint (default) | ![manga-kami](screens/theme-manga-kami.png) | `#c43d2e` | `#efe7d2` | `#14110b` |
| `manga-yoru` 夜 indigo night | ![manga-yoru](screens/theme-manga-yoru.png) | `#f27863` | `#161e33` | `#ece4d0` |
| `manga-yami` 闇 sumi night | ![manga-yami](screens/theme-manga-yami.png) | `#ef6a55` | `#16151b` | `#e8e0cc` |
| `manga-kuro` 黒 true black (OLED) | ![manga-kuro](screens/theme-manga-kuro.png) | `#ff5c50` | `#000000` | `#ececec` |
| `manga-shiro` 白 true white (print) | ![manga-shiro](screens/theme-manga-shiro.png) | `#b0241b` | `#ffffff` | `#000000` |
| `manga-sakura` 桜 blossom pink | ![manga-sakura](screens/theme-manga-sakura.png) | `#ad2c45` | `#f8e7ea` | `#2b1519` |
<!-- gen:themes:manga:end -->

Toasts have an ink header, an accent `✦` before the title and a hard shadow. `★` marks the tiled master.

### nahui

<!-- gen:themes:nahui:start -->
| theme | screenshot | accent | bg | fg |
|-------|------------|--------|----|----|
| `nahui-midnight` amber on near-black | ![nahui-midnight](screens/theme-nahui-midnight.png) | `#f5a524` | `#0e1012` | `#f2eee6` |
| `nahui-paper` amber on paper | ![nahui-paper](screens/theme-nahui-paper.png) | `#b87516` | `#faf8f5` | `#1a1815` |
| `nahui-vivid` Atelier Forest, blue accent | ![nahui-vivid](screens/theme-nahui-vivid.png) | `#4b85e7` | `#1b1918` | `#f1efee` |
| `nahui-vivid-light` the same palette on light | ![nahui-vivid-light](screens/theme-nahui-vivid-light.png) | `#3664b1` | `#f1efee` | `#1b1918` |
| `nahui-aero` Frutiger Aero glass, meadow wallpaper | ![nahui-aero](screens/theme-nahui-aero.png) | `#1769aa` | `#eaf8ff` | `#0d3b66` |
| `nahui-vaporwave` sunset pink and cyan, grid wallpaper | ![nahui-vaporwave](screens/theme-nahui-vaporwave.png) | `#ff71ce` | `#12051f` | `#fff3ff` |
<!-- gen:themes:nahui:end -->

One accent serves every line. Toasts are raised cards with an icon tile.

`nahui-vivid` and `nahui-vivid-light` were `nahui-forest` and `nahui-forest-light` before #520. The old ids
still load, with a startup toast naming the new one; they will be dropped in a later release.

`nahui-aero` and `nahui-vaporwave` (#512) are the two skins of the Cool Chess design system on nahui's
chrome and faces; each brings its own wallpaper (`wallpapers/nahui-aero.svg`, the meadow, and
`wallpapers/nahui-vaporwave.svg`, the sunset), shown unless you set your own image.

### The top bar per skin

Both skins read one set of bar lists, `wibar.left` / `center` / `right` (#650,
[CUSTOMIZING.md](CUSTOMIZING.md#wibar-slots)); each id draws in the skin's own look, and an id a skin has no
cell for draws nothing there, so one config works across a day / night pair of different skins.

| id | manga | nahui |
|---|---|---|
| `launcher` | the ビ mark in the line's ink block | the ビ mark on the launch ground |
| `aux` | the gutter toggle (▮ / ▯) | —, by design: nothing marks a hidden gutter (see below) |
| `taglist` | tag numerals, ruled | tags with the focus bracket and occupied dot |
| `layout` | the layout cell (fixed width, centred) | the layout pictogram |
| `mode`, `reg` | the mode chip, the register chip | the same, in nahui's look |
| `hint` | — | `Mod+r launcher`, `Mod+r` or nothing, as the bar tabs leave room (#707); nothing while the gutter shows, whose corner holds the launcher |
| `tasks` | bar tabs (#701): the focus tab on `task-bg-focus` with the 2px `task-rule-focus` underline, the app upper-case, mono `– □ ×`; dashed `ink-3` dividers. Old look (`titlebars_on_tiled = true`): the tasklist | bar tabs: the focus tab on `task-bg-focus` with a 2px `accent` top bracket, the 5px focus dot, sentence case, line-pictogram `– □ ×`; `border-subtle` dividers. Old look: the focused client's `app · title` |
| `ctls` | the old look's □ × (empty with bar tabs) | the same |
| `sys` | — (the gutter holds them) | the cpu / mem / net / vol / battery cells, while the gutter hides |
| `tray`, `palette`, `osk`, `kbd`, `agent`, `ai`, `clock` | the tray, the touch buttons, the keyboard chip, the agent cell, the AI pill, the clock | the same, in nahui's look |

Without a keyboard, nahui's gutter shows and hides from the desk menu: right-click the desktop (at `touch` and
`tv` density, hold a finger on it) and pick "Toggle gutter". The palette has the same row. `gutter = "auto"` shows the
gutter by itself once two lines hold windows.

### Insets

TUI first (ADR 0031): terminals are the page, GUI clients insets pasted on it (#712, `insets` in
[CUSTOMIZING.md](CUSTOMIZING.md#flavor-toggles)). Design: the vimado design system's Insets card.

| part | manga | nahui |
|---|---|---|
| mat (5px round the client) | screentone dots in `halftone-ink` on `bg`, pitch 4; focused pitch 3, larger dots | a 135° hatch in `fg-4` on `surface-1`, pitch 4; the line's accent on focus |
| keyline (the app's edge) | 1px `fg-1` | 1px `border-default` |
| border | a hairline unfocused, the client's own width on focus | the same |
| bar chip / tab | the tone behind it, the label on a plate of the chip's ground | a 3px hatched underline in `fg-3` |
| minimap cell | the piece's body toned in its ink | the same, hatched |

Fullscreen and maximized clients drop the mat (and get their border back); so does a client whose
class is a terminal again. The tone scales with DPI, not density. The frame keeps its size on focus:
the wider focused border grows inward and the content shifts 1px, as a client's own border does.

### Layers

Floating clients are lifted off the page, sticky ones pinned to it (#733, `layers` in
[CUSTOMIZING.md](CUSTOMIZING.md#flavor-toggles)). Design: the vimado design system's Layers card. From the
outside in: lift, border, titlebar, mat (an inset's), keyline, app.

| part | manga | nahui |
|---|---|---|
| lift (floating) | a solid `fg-1` offset, 4px right and down (`shadow-md`); 6px ontop (`shadow-lg`) | a 1px `border-strong` echo of the frame 3px behind; ontop a second at 6px |
| title rule (floating) | 2px `fg-1` under a 1px `bg` line; 3px ontop | 1px `border-strong`; 2px ontop |
| pin (sticky) | a 9px dog-ear at the top-right, folded in `fg-1` | the same in the line's accent |
| bar chip | the sticky glyph after the floating one | the same |
| pin board (gutter, #734) | a row above line 1: a dog-ear where a line's number sits, each cell a 5px dog-ear in its top-right corner, in `fg-1`, a solid rule under it | the same in the line's accent, a blank-line band under it |

The lift and the fold cut the frame's corners with the client's shape, so the page shows through;
somewm 2.1 ignores client shapes, so there the lift is a notchless block (the corners filled in the
lift's ink) and the fold's cut half is painted `bg`. Fullscreen and maximized clients drop lift and
pin; docked clients and scratchpads are never lifted. Sizes scale with density and DPI.

## Day and night

A light and a dark theme can share the day (#286), the way KDE switches by time of day:

```lua
theme = { day = "manga-kami", night = "manga-yoru", at = { day = "07:00", night = "19:30" } },
```

Pairs that fit: `manga-kami` with `manga-yoru` / `manga-yami` / `manga-kuro`, `nahui-paper` with
`nahui-midnight`, `nahui-vivid-light` with `nahui-vivid`, `nahui-aero` with `nahui-vaporwave`:

```lua
theme = { day = "nahui-aero", night = "nahui-vaporwave", at = { day = "07:00", night = "19:30" } },
```

A switch restarts awesome (the document
survives it, #225) and everything follows:

| what | how |
|---|---|
| vimado's chrome | re-read on the restart |
| GTK 3, plain GTK 4 | `settings.ini` and the xsettingsd slot (somewm: `gsettings`), rewritten at start (`gtk`) |
| GTK 4 / libadwaita, Firefox, Chromium | `gsettings set org.gnome.desktop.interface color-scheme prefer-dark\|prefer-light`, served by `xdg-desktop-portal-gtk` as the portal's `org.freedesktop.appearance color-scheme` |
| kitty | `vimado.conf` rewritten and reloaded (`kitty`); kitty's own auto themes aren't used, they would fight the include |
| Qt | qt6ct's scheme rewritten (`qt`, opt-in) |
| the lock screen | i3lock's colour (somewm: swaylock's options) |

Switching by hand: **`Zt`** (`mod+shift+z t`), the **day/night theme** row in the desk menu and the
palette, or `bin/vimado-theme day|night|light|dark|toggle` from a shell (`-d :N` for another display).
A manual switch holds until the next scheduled one. It is kept per display in
`$XDG_RUNTIME_DIR/vimado/daynight-<display>`, so it survives restarts but not a logout.

Without `at` nothing switches on its own: the pair starts in `day` and follows `Zt` and
`bin/vimado-theme`. With `defer = "idle"` a scheduled switch waits until the session is idle: the
moment logind's idle hint goes up, which happens when the idle lock engages (`power.idle`, through
`vimado-xss-lock.service`; on somewm, swayidle's `idlehint`). The restart then happens behind the lock. Without a logind session or
`loginctl`, it switches on time. Manual switches never wait.

With `defer = { idle = 5 }` (whole seconds, 1..3600) the scheduled switch waits until there has been no key or
pointer input for that long, read from the X screensaver extension with `xprintidle` (optional;
[INSTALL.md](../INSTALL.md)). vimado runs it only while a switch is pending, and sleeps until the wait could be
over, so a busy session costs one check per wait. Without `xprintidle`, or if it fails, the wait falls
back to `"idle"` (the lock above) with one warning in awesome's log. A video player that inhibits the
screensaver does not hold it: this is input idle, not the logind hint.

### Sunrise and sunset

vimado keeps fixed times. For the sun, leave `at` out and let a tool call `bin/vimado-theme`:

- **darkman** (extra; geoclue or a fixed location): executable scripts in
  `~/.local/share/dark-mode.d/` and `~/.local/share/light-mode.d/`, e.g.
  `exec /path/to/vimado/bin/vimado-theme dark`. darkman also ships its own portal `Settings` backend,
  which would report darkman's mode beside `xdg-desktop-portal-gtk`'s. Keep the gtk one, so the
  gsettings vimado writes is what apps see: in `~/.config/xdg-desktop-portal/portals.conf`

  ```ini
  [preferred]
  default=gtk
  org.freedesktop.impl.portal.Settings=gtk
  ```

  then `systemctl --user restart xdg-desktop-portal` (Arch wiki: XDG Desktop Portal).
- **Blueblack** (AUR; no geoclue, you give the location, sun times come from a web API): runs the
  scripts in its config directory at sunrise and sunset; give it the same two one-liners.

## somewm (Wayland)

somewm is its own compositor and has no XSETTINGS, so vimado needs neither xsettingsd nor picom there
(both units are X only: `ConditionEnvironment=!WAYLAND_DISPLAY`).

**GTK** (`gtk = true`): the CSS slots and `settings.ini` are written as on X, and the live settings
go through `gsettings set org.gnome.desktop.interface`:

| key | value |
|---|---|
| `gtk-theme` | `vimado-a` / `vimado-b`, flipped on every ink change |
| `color-scheme` | `prefer-dark` / `prefer-light`, from the theme |
| `font-name` | `Inter 10` |
| `cursor-theme` | `$XCURSOR_THEME`, when set |
| `icon-theme` | left to the system |

With your own `gtk-3.0/settings.ini` (no vimado marker line), its `gtk-theme-name`, `gtk-font-name`,
`gtk-icon-theme-name` and `gtk-cursor-theme-name` go to `gsettings` instead; a theme or font vimado
had set and your file leaves out is reset to the schema's default.

**Lock screen**: swaylock instead of `vimado-xss-lock.service` (X only). The power menu's lock runs it
directly while `power.lock` is the default, with or without a logind session. Its colours come from
the theme (`vimado/lock.lua`); they override `~/.config/swaylock/config`, which still applies for the
rest (an `image`, a font).

| swaylock | token |
|---|---|
| background, lines, separators | `surface_0` |
| indicator inside / ring / text | `surface_1` / `border_strong` / `fg_1` |
| key press / backspace highlight | `accent` / `danger` |
| verifying | `info` |
| wrong password | `danger` |
| cleared, caps lock | `warn` |

**Screenshots**: the Print keys use somewm's `awful.screenshot` and `wl-copy` (wl-clipboard). The
region picker covers the screen under the pointer: drag to select, `Escape` or right-click cancels (a
click without a drag takes nothing, where maim takes the window under it).

**Screens**: somewm owns the outputs, so there is no `xrandr` (or arandr) there. Arrange them with
any wlr-output-management client (`wlr-randr`, kanshi, wdisplays) or somewm's `output` objects;
vimado follows an output turned on, off or resized as on X (its bars and gutter per screen).
In a test session, `wlr-randr --output HEADLESS-1 --custom-mode WxH` resizes the headless screen
(the MCP dev tools `set_screen_size` and `fake_screen` do it for an agent, [mcp.md](mcp.md)).

**Struts** (#729, #742): somewm's frame solves the workarea from bars and layer surfaces' exclusive
zones and never reads `struts` (stored, unread: somewm-git 37b71cc, `declare.c` `bar_flows` / `edge_items`).
vimado's on-screen keyboard is a reserving bottom bar there (not ontop, so a floating or fullscreen client can
cover it), and a dock holds its strip with an invisible reserving bar under it. Bars of one edge stack in the
order they became visible, the top and bottom ones across the whole screen: a top or bottom dock leaves the
strip below or above the gutter empty, where on X the gutter runs past it. The gutter, fixed-height since
#435, leaves the bottom's reserves free (vimado's keyboard, a bottom dock, an external keyboard's zone such as
wvkbd's), or it would push them off the screen. A layer-shell client sets its own zone; vimado only makes room.

**Text** (somewm draws it, not vimado): a title too long for its titlebar is cut at a word, without an ellipsis, and
letter spacing is not drawn.

**Compositor effects**: what vimado used of picom, and where it comes from on somewm.

| effect | vimado on X | on somewm |
|---|---|---|
| window opacity (client mode `-` / `=`, a scratchpad's `opacity`) | needs picom | somewm applies `c.opacity` itself |
| hard shadows (toasts, OSD, palette, layout switcher) | drawn by vimado | drawn by vimado; somewm's own `shadow_*` stays unused |
| their see-through shadow corners | pseudo-transparency, real with picom | real alpha |
| rounded corners, blur | not used | not used |

## Tour

| | |
|---|---|
| ![Gutter hidden, every line in the top bar](screens/aux-hidden.png) | ![The launcher](screens/launcher.png) |
| **`mod+shift+z b`** (`Zb`) hides the gutter; the top taglist then shows every line with occupancy dots. | **`mod+r`** opens the launcher: the installed apps in the palette, themed live. |
| ![Empty tag with the SHIIN bubble over the SFX wallpaper](screens/empty-tag.png) | ![Desk menu on right-click of the desktop](screens/desk-menu.png) |
| An **empty tag** shows the SHIIN bubble over the Cairo SFX wallpaper, in that tag's ink. | **Right-click** the desktop for the desk menu: launcher, palette, layout, restart, workspaces. |
| ![Power · session confirm dialog](screens/power.png) | ![Key hint strip while no client has focus](screens/keyhint.png) |
| **logout / shutdown** opens the power dialog; commands come from `config.power`. | `keyhint = true`: five key hints while no client has focus. |
| ![Panel wallpaper: an inked image framed as a koma on the desk](screens/wall-panel.png) | ![Full-bleed wallpaper: an inked city skyline under the bars](screens/wall-full.png) |
| `wallpaper_mode = "panel"`: your image as one **koma** on the desk. | `wallpaper_mode = "full"`: the image **full bleed**. |
| ![Notifications: a normal and a critical toast, top right](screens/notify-manga-kami.png) | ![Notifications in the manga-yoru theme](screens/notify-manga-yoru.png) |
| **Notifications** in the tag's ink; critical ones turn red. `×` dismisses. | The same toasts in **manga-yoru**. |

The same surfaces in nahui (`nahui-midnight`):

| | |
|---|---|
| ![An empty line in nahui: a small card over the gradient](screens/empty-tag-nahui-midnight.png) | ![The desk menu in nahui, with line pictograms](screens/desk-menu-nahui-midnight.png) |
| An **empty line** says "Nothing here yet." and names the launcher's key. | The **desk menu**, on the raised surface. |
| ![The power dialog in nahui](screens/power-nahui-midnight.png) | ![Toasts in nahui: normal, critical, low and vimado AI](screens/notify-nahui-midnight.png) |
| The **power dialog** says how many windows would close. | **Notifications**: a critical one has the accent all round, vimado AI's is violet. |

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
| hit target min | 22 | 44 | 56 |
| task max | 200 | 280 | 360 |
| chrome font | 11px | 14px | 18px |
| gap / edge | 8 / 10 | 12 / 12 | 20 / 24 |
| client border | 2 | 3 | 4 |

The gutter (side width / bottom height) is 32 / 28, 44 / 40 and 64 / 64. Only the chrome
fonts scale (`mono*`); the wordmark and wallpaper type do not.

`touch` is the density for a tablet or touch screen: 44 px hit targets, and it turns on `long_press` (a held
button 1 acts as a right click) and shows the bar's keyboard button for vimado's on-screen keyboard
([CUSTOMIZING.md](CUSTOMIZING.md#on-screen-keyboard)). At `touch` and `tv` the bar also adds a palette button
before the keyboard button (`cmd` in manga, the palette pictogram in nahui), and the mode chip plus the
keyhint strip and panel are tap targets, so a keyboard-less session can enter normal mode, run mode keys
and open the palette.
vimado does not switch density by itself (no tablet mode yet): set it in `config.lua`. Setup for a tablet:
[INSTALL.md](../INSTALL.md#tablets).

![The tv density: a 64 px bar and larger chrome type](screens/density-tv.png)

## DPI

The px above are at 96 dpi. vimado reads the session DPI at startup (`Xft.dpi`, else the X
server's) and scales every px metric by `dpi / 96`, the same factor Pango applies to the pt
fonts, so bars, titlebars, popups, pictograms and the launcher grow with the type. There is no vimado knob: set it for the whole session
([INSTALL.md](../INSTALL.md#dpi)).

Per-profile captures (13" 1920x1200 / 2880x1800, 15" 1920x1080, 27" 4K at 120–192 dpi) live in
[`screens/dpi/`](screens/dpi/); try one with `bin/test-xephyr.sh -r WxH -D DPI`.

## Portrait and short screens

<img src="screens/portrait.png" alt="Portrait screen: the gutter becomes a bottom row" width="300" align="right">

On a **portrait** screen the gutter turns into a bottom row: the minimap's lines, sys widgets and the
now-playing strip with a horizontal progress bar. It also compacts on short screens
(sys widgets hidden below 540px) and rebuilds live when you rotate or
change resolution. New lines start in `tilebottom` there (chosen when the line is made, not
on rotate).

<br clear="right">
