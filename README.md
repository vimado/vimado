# vimado — an AwesomeWM rice

vimado (vi + 窓, *mado*, a window) is one window manager with two skins: **manga** (ink on newsprint,
halftone, hard shadows) and **nahui** (dense, calm, amber on near-black). Both share one shell
model and one keymap. The design system is the
[vimado artifact](docs/vimado-design).

Today the **manga** skin ships, for [AwesomeWM](https://awesomewm.org) v4.3: numbered taglist,
glyph layout indicator, per-tag ANSI inks, a Cairo-drawn SFX wallpaper, a rofi launcher,
manga-styled notifications, print-page decorations, and an optional **vimado AI** chat that
drives the WM through a local Ollama model. nahui follows.

vimado takes in an earlier project: **fllowm** (the AI layer).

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
  and a **power · session** dialog (lock / suspend / logout / reboot / shutdown).
- **Manga notifications** (the design's dunst toast: ink header, accent `✦`, hard shadow),
  and ASCII `– □ ×` titlebars on every window (the tiled master wears an `M`) over a foot
  with `● master · <layout>` and the window title.
- **vimado AI** (`mod+g`, opt-in): ask in plain English ("move firefox to tag 3"); a local
  Ollama model answers, and every change asks for confirmation. See [docs/ai.md](docs/ai.md).
- Bundled **Inter Tight** + **Inter** + **JetBrains Mono** + **Iosevka Charon** (+ **Iosevka Charon Mono** for kitty) + **Darumadrop One** + **Yusei Magic** (JP kana) + **Permanent Marker** (SFX) + **Caveat Brush** (hand notes) fonts.

## Screenshots

| | |
|---|---|
| ![Aux side bar hidden, all nine tags in the top bar](docs/screens/aux-hidden.png) | ![manga-yoru theme](docs/screens/theme-manga-yoru.png) |
| **`mod+b`** hides the aux bar; the top taglist then shows all 9 tags with occupancy dots. | **manga-yoru** (indigo night): `theme = "manga-yoru"` in your `config.lua`. All six themes are [below](#themes). |
| ![Rofi launcher](docs/screens/launcher.png) | ![Empty tag with the SHIIN bubble over the SFX wallpaper](docs/screens/empty-tag.png) |
| **`mod+r`** opens the rofi launcher (`rofi/vimado.rasi`, themed live). | An **empty tag** shows the SHIIN bubble over the Cairo SFX wallpaper, in that tag's ink. |
| ![Desk menu on right-click of the desktop](docs/screens/desk-menu.png) | ![Power · session confirm dialog](docs/screens/power.png) |
| **Right-click** the desktop for the desk menu: launcher, palette, layout, restart, workspaces. | **logout / shutdown** opens the power dialog; commands come from `config.power`. |
| ![Panel wallpaper: an inked image framed as a koma on the desk](docs/screens/wall-panel.png) | ![Full-bleed wallpaper: an inked city skyline under the bars](docs/screens/wall-full.png) |
| `wallpaper_mode = "panel"`: your image as one **koma** on the desk. | `wallpaper_mode = "full"`: the image **full bleed**; set either per tag. |
| ![Notifications: a normal and a critical toast, top right](docs/screens/notify-manga-kami.png) | ![Notifications in the manga-yoru theme](docs/screens/notify-manga-yoru.png) |
| **Notifications** in the tag's ink; critical ones turn red. `×` dismisses. | The same toasts in **manga-yoru**. |

![Command palette: apps, desk commands and keybindings in one search](docs/screens/palette.png)

### Themes

`theme = "<id>"` in your `config.lua` picks one of the six manga themes of the vimado design system. `nahui-midnight`, `nahui-paper`, `nahui-forest` and `nahui-forest-light` select the nahui skin, in progress (#32): its colours, top bar and titlebars so far (the wallpaper still follows).

| | | |
|---|---|---|
| ![manga-kami](docs/screens/theme-manga-kami.png) | ![manga-yoru](docs/screens/theme-manga-yoru.png) | ![manga-yami](docs/screens/theme-manga-yami.png) |
| `manga-kami` 紙 newsprint (default) | `manga-yoru` 夜 indigo night | `manga-yami` 闇 sumi night |
| ![manga-kuro](docs/screens/theme-manga-kuro.png) | ![manga-shiro](docs/screens/theme-manga-shiro.png) | ![manga-sakura](docs/screens/theme-manga-sakura.png) |
| `manga-kuro` 黒 true black (OLED) | `manga-shiro` 白 true white (print) | `manga-sakura` 桜 blossom pink |
| ![nahui-midnight](docs/screens/theme-nahui-midnight.png) | ![nahui-paper](docs/screens/theme-nahui-paper.png) | |
| `nahui-midnight` amber on near-black | `nahui-paper` amber on paper | |
| ![nahui-forest](docs/screens/theme-nahui-forest.png) | ![nahui-forest-light](docs/screens/theme-nahui-forest-light.png) | |
| `nahui-forest` Atelier Forest, blue accent | `nahui-forest-light` the same palette on light | |

**`mod+p`** opens the command palette: type to filter by name, category or keys (`ctl` finds
quit), `↑↓` to move, `enter` to run, `esc` to close. Rows like `mod+1..9` are reference only.

Three more sources answer to the query: **windows** and **tags** (a client ranks by class before
name; `enter` jumps), **`kill <name>`** (your own processes; `enter` asks, a second press of `enter` runs
`pkill -x`, `esc` backs out) and **`rename <name>`** (renames the focused tag for the session).
The palette never evaluates typed text.

![kill htop stops at its confirmation row](docs/screens/palette-kill.png)

<img src="docs/screens/portrait.png" alt="Portrait screen: the aux bar becomes a bottom row" width="300" align="right">

On a **portrait** screen the aux bar turns into a bottom row: tags, sys widgets and the
now-playing strip with a horizontal progress bar. It also compacts on short screens
(names hidden below 720px, sys widgets below 540px) and rebuilds live when you rotate or
change resolution. Tags without their own layout start in `tilebottom` there (chosen when
the tags are created, not on rotate).

<br clear="right">

Regenerate every capture with `bin/capture-ui.sh` (nested Xephyr at 96 dpi, demo terminals, PNG8
output); `-p WxH@DPI` takes the DPI profile set instead (see [DPI](#dpi)).

### Density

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

### DPI

The px above are at 96 dpi. vimado reads the session DPI at startup (`Xft.dpi`, else the X
server's) and scales every px metric by `dpi / 96`, the same factor Pango applies to the pt
fonts, so bars, titlebars, popups and pictograms grow with the type; the rofi launcher gets
`-dpi` (its theme sizes are mm). Prefer multiples of 24
(96/120/144/168/192). There is no vimado knob: set it for the whole session, before awesome
starts, so kitty, rofi and GTK follow too:

```bash
echo 'Xft.dpi: 144' >> ~/.Xresources   # merged by xinit/most display managers
# in ~/.xinitrc, before `exec awesome`:
xrdb -merge ~/.Xresources
xrandr --dpi 144
```

Restart awesome after a live change. Per-profile captures (13" 1920x1200 / 2880x1800,
15" 1920x1080, 27" 4K at 120–192 dpi) live in [`docs/screens/dpi/`](docs/screens/dpi/);
retake them with `bin/capture-ui.sh -p WxH@DPI` (repeatable), or try one with
`bin/test-xephyr.sh -r WxH -D DPI`.

Dev loop: `bin/test-xephyr.sh -w` (needs `inotify-tools`) restarts the nested awesome 1s after
the last change in `vimado/`, `rc.lua` or `theme.lua`; it skips a restart while `make syntax` fails.
It only signals the awesome it started, never a real session.

## Install

```bash
git clone <this-repo> vimado && cd vimado
./install.sh            # writes ~/.config/awesome/rc.lua pointing at this checkout,
                        # seeds ~/.config/vimado/config.lua, installs fonts
#   ./install.sh --replace-rc  back up an existing rc.lua and replace it
#   ./install.sh --no-fonts    skip font install
#   ./install.sh --no-units    skip the systemd user units (session daemons)
```
The checkout stays where you cloned it (move it => rerun). An existing `rc.lua` is kept unless
you pass `--replace-rc` (install.sh then exits 1): vimado sets up tags, bars, keys and rules, so it can't be mixed into
another config. Nothing else in `~/.config/awesome` is touched; older copy/symlink installs are
migrated.
Log out and choose "awesome", or `mod+shift+r` to reload.

**Coming from fllowm?** Set `ai = true`
([docs/ai.md](docs/ai.md)) and remove `require("fllowm")` from your rc.

## Dependencies

| tool | used for | required? |
|------|----------|-----------|
| awesome 4.3 | the WM | yes |
| Inter Tight, Inter, JetBrains Mono, Iosevka Charon, Iosevka Charon Mono, Darumadrop One, Yusei Magic, Permanent Marker, Caveat Brush | fonts | bundled ([docs/ASSETS.md](docs/ASSETS.md): licences, packages) |
| rofi | launcher | optional (native fallback) |
| kitty | terminal, themed from the tokens (`include vimado.conf`) | optional (configurable) |
| qt6ct | Qt 6 apps themed from the tokens and ink, opt-in: `qt = true` ([Qt](docs/CUSTOMIZING.md#qt)) | optional |
| xsettingsd | GTK 3 apps follow the tag ink live ([GTK](docs/CUSTOMIZING.md#gtk)) | optional (`vimado-xsettingsd.service`) |
| pamixer / amixer | volume widget and keys | optional |
| nvidia-smi | gpu widget | optional |
| mpc / playerctl | now-playing, media keys | optional |
| brightnessctl | brightness keys | optional |
| thunar | file manager (`file_manager`) | optional |
| maim + xclip | Print keys (screenshots) | optional |
| xss-lock + i3lock, polkit-gnome, udiskie | session daemons: lock button, polkit prompts, automount | optional ([autostart](docs/ASSETS.md#session-daemons)) |
| x11-ssh-askpass | ssh passphrase prompt without a tty ([session env](#session-env)) | optional |
| Ollama + curl | vimado AI | optional (`ai = true`) |
| socat | MCP bridge (`bin/vimado-mcp`) | optional (`mcp = true`) |
| gtk3 | MCP `screenshot` (Gdk 3) | optional (`screen` tier) |

### Autostart

Session daemons run as systemd user units, not from the WM: `install.sh` links
`systemd/user/vimado-*` into `~/.config/systemd/user` and enables the polkit agent, xss-lock
(the power menu's **lock** needs it), udiskie and xsettingsd; picom and nm-applet are opt-in. vimado starts
`vimado-session.target` (bound to `graphical-session.target`) at startup and stops it on quit.
A unit whose program is missing is skipped. Details: [docs/ASSETS.md](docs/ASSETS.md#session-daemons).

### Session env

Toolkit variables live in one file, `~/.config/environment.d/90-vimado.conf`, which `install.sh`
seeds once and never rewrites (it's yours after that): `SSH_ASKPASS` (x11-ssh-askpass, for ssh
prompts without a tty; commented out if the helper isn't installed) and, commented out,
`QT_QPA_PLATFORMTHEME=qt6ct` for Qt theming (opt-in: uncomment it, needs qt6ct). The systemd
user manager reads it at start; awesome doesn't under startx/xinit, so source it in
`~/.xinitrc` before `exec awesome` (`install.sh` prints the line until it's there):
```bash
set -a; . "${XDG_CONFIG_HOME:-$HOME/.config}/environment.d/90-vimado.conf"; set +a
```
vimado then imports `SSH_ASKPASS` and `QT_QPA_PLATFORMTHEME` into the manager at startup, so units
see what awesome sees even before the manager is reloaded. Log out and back in after editing it.

## Customize

Don't edit the checkout. Put overrides in `~/.config/vimado/config.lua` (or `$VIMADO_CONFIG`):
```lua
return { theme = "manga-yoru", terminal = "foot", app_tags = { gimp = 3 } }
```
Only the keys you set change; the rest come from `vimado/defaults.lua`. See [docs/CUSTOMIZING.md](docs/CUSTOMIZING.md).

`keyhint = true` shows a bottom-centre strip of five key hints (read from the keymap) while no client has focus. While a modal mode holds, it shows that mode's labelled keys (or the open sub-state's) instead, focus or not; keys that don't fit are dropped from the end. The command palette's `modes` section lists every mode's keys.

## vimado AI

Off by default. With [Ollama](https://ollama.ai) running locally and a model pulled
(`ollama pull qwen2.5:3b`), set `ai = true` in `~/.config/vimado/config.lua` and restart; `mod+g`
toggles the chat. Options and the full action list: [docs/ai.md](docs/ai.md).

`type=lua` responses execute arbitrary Lua inside AwesomeWM. User confirmation is the only safety gate — this is intentional for power users. Treat your Ollama model as trusted.

## MCP

Off by default. `mcp = true` lets an agent such as Claude Code inspect and drive the session
(windows, tags, layouts, vimado's chrome and live config) over a local socket: `claude mcp add vimado -- /path/to/vimado/bin/vimado-mcp`. What it may
do comes in tiers (`read`, `act`, `private`, `screen`, `danger`); no eval. Setup and threat model:
[docs/mcp.md](docs/mcp.md).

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
| `mod+space` / `mod+shift+space` | next / prev layout; a switcher popup stays up while `mod` is held (`esc` closes it) |
| `mod+1..9` | view tag |
| `mod+ctrl+1..9`, shift+click tag | view tag alongside |
| `mod+b` | toggle aux side bar |
| `mod+shift+1..9` | move client to tag |
| `mod+j/k` | focus next/prev |
| `mod+tab` | focus the previous client |
| `mod+left/right`, `mod+esc` | previous / next tag, last viewed tag |
| `mod+ctrl+j/k` | focus next/prev screen |
| `mod+o` | move client to the next screen |
| `mod+u` | jump to urgent client |
| `mod+h/l` | shrink/grow master |
| `mod+shift+c` | close client |
| `mod+m` | toggle mark |
| `mod+ctrl+m` | maximize |
| `mod+f` / `mod+n` / `mod+ctrl+n` | fullscreen / minimize / restore a minimized client |
| `mod+t` | keep the client on top |
| `mod+shift+z` | freeze / thaw the client's process (SIGSTOP/SIGCONT; every client of that pid together; dashed border + `frozen` in the titlebar; thawed when its last window goes and on awesome exit/restart) |
| `mod+shift+n` | dismiss all notifications |
| `mod+ctrl+space` | toggle floating |
| `mod+i` | next keyboard layout (with more than one loaded) |
| `mod+s` | keybinding help |
| `mod+shift+r` | restart awesome |
| `mod+ctrl+q` | quit awesome |
| `mod+g` | vimado AI chat (when `ai` is on) |
| `mod+;` | enter normal mode; `esc` leaves it (when `modal` is on) |
| `mod+shift+p` | enter pointer mode (when `modal` is on; `^W p` in normal mode): `u i o / j k l / m , .` pick a cell of a 3x3 grid and narrow into it, `space` / `enter` left-click, `r` right-click, `esc` puts the pointer back |
| `mod+shift+m` | enter media mode (when `modal` is on): `h`/`l` seek, `j`/`k` volume, `r`/`R` random/repeat, `space` play, `n`/`p` track, `/` search the library (mpd) |
| `mod+shift+m` | enter media mode (when `modal` is on): `h`/`l` seek, `j`/`k` volume, `r`/`R` random/repeat, `space` play, `n`/`p` track, `/` search the library (mpd); `esc` returns to normal mode |
| volume up / down / mute keys | volume ±5 % / mute (pamixer, amixer fallback); the vol cell and an OSD follow |
| play / next / prev keys | player (mpc, playerctl fallback) |
| brightness up / down keys | backlight ±5 % (brightnessctl), shown in an OSD |
| `print` | screenshot a region: PNG saved to `Screenshots/` in the pictures dir (`$XDG_PICTURES_DIR`, `user-dirs.dirs`, else `~/Pictures`), copied to the clipboard, path toasted (maim + xclip); `screenshot_cmd` replaces it |
| `shift+print` | screenshot the focused window, same save, copy and toast |
| `mod+print` | screenshot the whole screen, same save, copy and toast |
| right-click desktop | desk menu (Esc / left-click to close) |

### Normal mode

With `modal` on, `mod+;` enters normal mode (`vimado/modes/normal.lua`); `esc` clears pending keys,
then leaves. Normal mode reads the desktop as a vim document ([ADR 0012](https://github.com/vimado/vimado/blob/docs/adr/0012-the-desktop-as-a-vim-document.md)):
each tag is a line, the clients on it (in `mod+j` order) are its words, and each screen is a
document. A count (top-row digits; keypad digits aren't counts) goes before the key and repeats a
motion (`3j`, `2w`), picks a line (`5G`), a screen (`2gt`) or scales a step (`3^W>`).

| keys | action |
|------|--------|
| `j` / `k` | next / previous tag; focus returns to the tag's last client |
| `gg` / `G` / `{n}G` | first / last tag / tag n |
| `h` / `l`, `0` / `$` | previous / next client on the tag, first / last client |
| `w` / `b` / `e` | next / previous client, across tags; end of the tag, then the next tag's |
| `{` / `}` | previous / next empty tag |
| `f{c}` / `F{c}`, `;` / `,` | next / previous client on the tag whose class starts with `c`; repeat |
| `*` / `#` | next / previous client of the focused client's class, on any tag |
| `^O` / `^I`, `''` | back / forward through jumps (`G`, `gg`, `{`, `}`, `*`, `#`); back to the last one (two backticks too) |
| `m{a-z}`, `'{a-z}` / `` `{a-z} `` | mark the focused client / jump to it, across tags; the letters show as a bubble on its task and in the nahui titlebar; per session, dropped with the client |
| `/`, `n` / `N` | search clients: `/` opens the palette scoped to windows (class or name) and jumps to the pick, then returns to normal mode; `n` / `N` go to the next / previous match of the last query, wrapping across lines (a jump; `dn` works once operators land) |
| `gt` / `gT` / `{n}gt` | next / previous screen / screen n |
| `^W` `h` `j` `k` `l` | focus by direction (`j` / `k` step through clients in max) |
| `^W` `H` `J` `K` `L` | swap with the client in that direction |
| `^W` `w` / `q` `c` / `o` / `f` | next client (`{n}^W w`: client n) / close it / maximize / toggle floating |
| `^W` `>` `<` / `+` `-` / `]` `[` / `=` | master width (5 %, 5-95 %) / masters / columns / reset |
| `^W` `space` / `S-space` | next / previous layout |
| `^W` `T` / `p` | move the client to the next screen / pointer mode |
| `d{motion}` / `dd` / `x` | cut clients: they hide in a register, never closed (`3dw`, `dG`, `diw`, `dap`, `dic`) |
| `y{motion}` / `yy` | copy clients: a put adds the line (tag) to them, so they show on both |
| `c{motion}` / `cc` | change: cut, then launch an app into the gap (as `a`; leaves normal mode) |
| `p` / `P` | put after / before the focused client; a whole-line cut goes to the line's end / start; `xp` swaps two |
| `J` | join the next line's clients onto this one (`3J`: the next two) |
| `"{a-z}` | name the register for the next `d` `y` `c` `x` `p` `P`; `"{A-Z}` appends; `"1`..`"9` hold the last cuts, `"0` the last copy. A cut client no register holds any more shows again |
| `^W` `m` | client mode (`esc` returns to normal mode): `hjkl` move a floating client, `HJKL` resize it (H narrower, L wider, K shorter, J taller; a tiled client changes the master width with `H` / `L`, its share of the column with `K` / `J`), `f` float, `m` maximize, `o` raise; a count multiplies the 20 px step |
| `a` / `A` / `I` | launch an app, placed after the cursor / at the end of the tag / as master (leaves normal mode; the app rofi starts is placed on the cursor's tag if it maps within 5 s of rofi closing; after Escape nothing is) |
| `o` / `O` | launch an app onto the next / previous empty tag (nothing launches when there is none) |
| `i` | leave normal mode into the focused client |
| `.` | repeat the last change (`3.`: with count 3); a visual change repeats on as many clients / lines; a repeated `c` launches again |
| `v` / `V` | visual mode (`esc` returns): `v` selects clients from here, `V` whole lines, shown as `c.marked` (a `V` over several tags views them together); motions and text objects extend it, `space` toggles one client, `v` / `V` switch kind or leave; `d` `x` / `y` / `c` cut / copy / change the selection (`"{a-z0-9}` first names the register) and `u` undoes from normal |
| `u` | undo the last change |
| `:` | command palette (`esc` returns to normal mode; running a row leaves it) |
| `M` | media mode (also `mod+shift+m`; its `esc` returns to normal mode) |
| `ZZ` / `ZQ` | leave normal mode / session dialog (leaves normal mode) |

<!-- sync:commands:start -->
## Commands

| Command | Description |
|---------|-------------|
| `make check` | `syntax lint check-compiled check-kitty check-gtk check-qt test`: the gate, no X server |
| `make test` | `busted`: unit specs (shell + vimado AI) |
| `make syntax` | `luac5.3 -p` on every tracked Lua file (awesome's runtime) |
| `make lint` | `luacheck vimado rc.lua theme.lua`; warnings pass, errors fail |
| `make compile-fennel` | compile src/vimado/ai/*.fnl to vimado/ai/*.lua |
| `make check-compiled` | fail if vimado/ai/*.lua is stale against its .fnl |
| `make gen-spec` | regenerate vimado/ai/spec.lua from src/vimado/ai/awesome-api.md |
| `make gen-tokens` | regenerate vimado/tokens.lua from tokens.json (`TOKENS_REF`, default `origin/docs/vimado-design`) |
| `make check-tokens` | fail if vimado/tokens.lua is stale against tokens.json (not in `check`) |
| `make check-assets` | fail if a tokens.json font family has neither fonts/ + licence nor a docs/ASSETS.md entry (not in `check`) |
| `make check-design` | `check-manga-tokens` + `check-components`: vimado's design snapshot against manga (t)ui's (not in `check`; run after every re-snapshot) |
| `make check-manga-tokens` | fail if vimado's `manga-*` tokens drifted from manga (t)ui's tokens.json (runs the artifact's `tools/sync_manga.py`; needs python3) |
| `make check-components` | fail if `tools/manga-components.json` disagrees with either snapshot's cards or vimado's README `[m]` tags |
| `make gen-kitty` | regenerate kitty/vimado-<theme>.conf from vimado/tokens.lua |
| `make check-kitty` | fail if kitty/*.conf is stale against vimado/tokens.lua |
| `make gen-gtk` | regenerate gtk/vimado-<theme>.gtk{3,4}.css from vimado/tokens.lua |
| `make check-gtk` | fail if gtk/*.css is stale against vimado/tokens.lua |
| `make gen-qt` | regenerate qt/vimado-<theme>.conf (qt6ct colour schemes) from vimado/tokens.lua |
| `make check-qt` | fail if qt/*.conf is stale against vimado/tokens.lua |
| `make test-integration` | vimado AI in awesome under xvfb against a mock Ollama |
| `make test-integration-prompt` | as test-integration, with the simple prompt widget |
| `make test-integration-real` | vimado AI against a real Ollama on :11434 |
| `make test-integration-mcp` | vimado's MCP socket and tools in awesome under xvfb |
| `make xephyr` | run vimado in a nested Xephyr display (functional test) |
<!-- sync:commands:end -->

### Make variables

Defaults live in the Makefile. To override per machine, copy
[`.make.env.example`](.make.env.example) to `.make.env` (untracked, included by the Makefile);
`make VAR=value` and exported env vars win over it when the file uses `?=`.

| Variable | Default | Purpose |
|----------|---------|---------|
| `LUA` | `/usr/bin/lua5.3` | interpreter for `gen-*` and `check-assets` |
| `LUA_VERSION` | `5.3` | version in the fennel install hint |
| `FENNEL` | `fennel` | compiler for `compile-fennel`, `check-compiled` |
| `TOKENS_REF` | `origin/docs/vimado-design` | git ref holding tokens.json |
| `TOKENS_JSON` | empty | local tokens.json, read instead of `TOKENS_REF` |
| `MANGA_REF` | `origin/docs/manga-tui-design` | git ref holding the manga (t)ui snapshot (`check-design`) |

## License

MIT (code). Bundled fonts under SIL OFL 1.1 — see [docs/CREDITS.md](docs/CREDITS.md).
Original design: "Awesome WM · Manga Theme" (Claude Design handoff bundle).
