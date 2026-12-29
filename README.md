# 窓 vimado — a vim-like AwesomeWM manga shell

**vimado** (*vee-MAH-doh*, ビマド): vi + 窓 *mado*, "window".
A window manager that works like vim and looks like manga, on
[AwesomeWM](https://awesomewm.org) v4.3.

![vimado in normal mode, keys captioned: dip cuts a paragraph of three lines, six windows; p puts them back below the next line; 2u undoes both; 2x cuts two windows of six and . cuts two more; 2u brings them back](docs/demo.gif)

`dip` cuts a paragraph (here three tags, six windows), `p` puts it back somewhere else and `u` undoes. `2x` cuts
two windows and `.` repeats it.

![Line 1 in the master layout: top wibar, the gutter as the document's minimap, sys widgets and now-playing](docs/screenshot.png)
<sub>Line 1 · kitty, master layout. Top wibar, gutter as the minimap (a cell per client), sys widgets and the rotated now-playing strip.</sub>

Your desktop is a document: each tag is a line, and the windows on it are its words.
You start in `insert` mode, where keys go to your apps. `mod+;` switches to `normal` mode, where
single keys, motions, counts, marks and operators move between windows and rearrange them, and
`visual` mode selects several windows at once. `client` mode moves and resizes a window, `media`
mode drives the player, and `pointer` mode clicks through a 3x3 grid. Every key is in
[docs/KEYBINDINGS.md](docs/KEYBINDINGS.md).

If the manga look is too much, set `theme = "nahui-midnight"`: the same desktop and keys in a calm, dense dark skin.

![The nahui skin: the same desktop in amber on near-black](docs/screens/theme-nahui-midnight.png)

To try it in a window, without installing it, see [Try it first](#try-it-first).

## Features

- **Modal layer** (`mod+;`, on by default): the desktop as a vim document. Tags are lines, clients
  are words: motions, counts, marks, operators and registers, plus visual, client, media and
  pointer modes. See [docs/KEYBINDINGS.md](docs/KEYBINDINGS.md#modal-layer) and
  [ADR 0012](https://github.com/vimado/vimado/blob/docs/adr/0012-the-desktop-as-a-vim-document.md).
- **One keymap**: every action has one key, and a global is `mod` + its normal-mode key (`mod+j` is
  `j`, `mod+w h` is `^W h`), run once and back to insert. The key hints show a mode's keys after a
  pause, and `?` searches them ([docs/KEYBINDINGS.md](docs/KEYBINDINGS.md#one-source)).
- **TUI first**: the terminal is vimado's normal window, and a session of only kittys is the wanted case.
  `mod+:` runs `!cmd` or opens `term cmd` in a new terminal, which starts in the focused one's directory and
  is named by its program, not `kitty` (so is an unnamed line: `1 nvim`); GUI clients are drawn as insets in a tone mat, like a photo in a
  manga page ([ADR 0031](https://github.com/vimado/vimado/blob/docs/adr/0031-tui-first.md),
  [docs/CUSTOMIZING.md](docs/CUSTOMIZING.md#tui-first)).
- **Dynamic lines** — a screen starts with one line (tag) and grows; a line goes when it empties
  and is labelled by its master client ([ADR 0015](https://github.com/vimado/vimado/blob/docs/adr/0015-dynamic-unnamed-lines.md)).
- **ANSI inks** — one of 8 manga-tuned ANSI inks reskins the desktop accent.
- **Cairo wallpaper** — paper noise + halftone + big rotated SFX word. No PNG needed.
  Or put an image in a **koma** (コマ, a manga panel) on the desk, or **full bleed**, inked to match.
- **Top wibar** — accent launcher, gutter toggle, taglist (viewed lines, or all of them with
  occupancy when the gutter is hidden), glyph layoutbox, tasklist of viewed tags, the focused
  window's maximize / close, systray, accent clock.
- **Gutter** (`Zb`) — paper column, the document's minimap (a row per line, a cell per
  client; it widens by cells only), cpu/mem/gpu/net/vol, rotated
  mpd/playerctl now-playing with play/pause and progress. Compacts on short screens; becomes a
  bottom row on portrait screens.
- **Native launcher** (`mod+r`): the installed apps in the palette's search box, ranked fuzzily and by
  launches, drawn by vimado in both skins; `launcher_cmd` swaps in rofi or anything else.
  `bin/vimado-dmenu` puts the same palette behind dmenu scripts (passmenu, clipmenu).
- **Command palette** (`mod+:`, `?` in a mode for its keys): one centred search over the apps, the desk menu's commands,
  every keybinding, open windows and lines, plus `kill <name>` and `rename <name>`, and `ask <question>`
  for vimado AI.
- **Themed apps**: kitty, GTK 3/4 and (opt-in) Qt 6 apps are generated from the same tokens and
  follow the ink live. See [docs/CUSTOMIZING.md](docs/CUSTOMIZING.md#kitty).
- **Desk menu** on right-click of the desktop: launcher, palette, layout cycle, gutter toggle, restart, workspaces,
  and a **power · session** dialog (lock / suspend / logout / reboot / shutdown).
- **MCP** (opt-in): an agent such as Claude Code inspects and drives the session over a local
  socket, in permission tiers, with no eval. See [docs/mcp.md](docs/mcp.md).
- **Wayland** (best effort): the same config runs on [somewm](https://somewm.org) v2.1.0+, awesome's
  Lua API as a Wayland compositor, from a "vimado (somewm)" session entry. See
  [INSTALL.md](INSTALL.md#somewm) and [docs/THEMES.md](docs/THEMES.md#somewm-wayland).
- **vimado AI** (`mod+g`, opt-in): ask in plain English ("move firefox to tag 3"); a local
  Ollama model answers, and every change asks for confirmation. See [docs/ai.md](docs/ai.md).
- Bundled **Inter Tight** + **Inter** + **JetBrains Mono** + **Iosevka Charon** (+ **Iosevka Charon Mono** for kitty) + **Darumadrop One** + **Yusei Magic** (JP kana) + **Permanent Marker** (SFX) + **Caveat Brush** (hand notes) fonts.

## Skins

Both skins share one shell, one keymap and every feature; the prefix of the theme id picks the skin
([docs/THEMES.md](docs/THEMES.md#themes)).

- **manga** (default, six themes): ink on newsprint, halftone, hard shadows. Numbered taglist,
  glyph layout indicator, a Cairo-drawn SFX wallpaper, an ink launcher and print-page
  decorations. Its notifications are the design's dunst toast (ink header, accent `✦`, hard
  shadow), and every window wears an ASCII `– □ ×` titlebar with its title centred and the
  window's property glyphs on the left (`★` on the tiled master).
- **nahui** (six themes): dense and calm, amber on near-black or on paper, with two blue, one glass and one
  neon palette beside them. One accent for every line, 1px borders, line pictograms instead of
  glyphs, sentence case, no sound effects. The focused window's tab wears an accent bracket, GUI
  clients a hatched mat, and a floating window a thin echo of its frame. Its toasts are raised cards
  with an icon tile, its wallpaper is a quiet gradient or picture, and the launcher, palette, menus,
  power dialog, on-screen keyboard and vimado AI are all drawn in the same look.

## Screenshots

| | |
|---|---|
| ![Command palette: apps, desk commands and keybindings in one search](docs/screens/palette.png) | ![Normal mode: the mode chip in the bar and the mode-coloured border](docs/screens/modal-manga-kami-normal.png) |
| **`mod+:`**: one search over apps, desk commands, keybindings, windows and tags. | **Normal mode**: the chip in the bar, the focused client in the mode colour. |
| ![Panel wallpaper: an inked image framed as a koma on the desk](docs/screens/wall-panel.png) | ![Notifications: a normal and a critical toast, top right](docs/screens/notify-manga-kami.png) |
| `wallpaper_mode = "panel"`: your image as one **koma** on the desk, inked. | **Notifications** in the accent ink; critical ones turn red. |

| | | |
|---|---|---|
| ![manga-kami](docs/screens/theme-manga-kami.png) | ![manga-yoru](docs/screens/theme-manga-yoru.png) | ![nahui-midnight](docs/screens/theme-nahui-midnight.png) |
| `manga-kami` 紙 newsprint (default) | `manga-yoru` 夜 indigo night | `nahui-midnight` amber on near-black |

All twelve themes, density, DPI, portrait screens and the rest of the tour: [docs/THEMES.md](docs/THEMES.md).

## Try it first

vimado runs in a window on your current X desktop, before you install anything.

Install what it needs. On Arch:

```bash
sudo pacman -S --needed awesome git xorg-server-xephyr xterm xorg-xprop
```

On Ubuntu 24.04:

```bash
sudo apt install awesome git xserver-xephyr xterm x11-utils
```

Then clone it and start the hands-on lessons:

```bash
git clone https://github.com/vimado/vimado.git && cd vimado
bin/vimado-tutor
```

Or start an empty desktop:

```bash
bin/test-xephyr.sh
```

- **Press `Ctrl+Shift` in that window first.** It then gets every key and keeps the mouse inside; press
  `Ctrl+Shift` again to release both. Until then your own window manager takes the keys it uses, and what you type next
  can reach your real windows.
- Shutdown, reboot, suspend and lock only name their command there. Volume, brightness, media keys and the programs you
  start are real.
- To stop, close the window or press `Ctrl-C` in the terminal.

## Quick start

Cloned it above already? Skip the first line.

```bash
git clone https://github.com/vimado/vimado.git && cd vimado
./install.sh
$EDITOR ~/.config/vimado/config.lua
```

`install.sh` sets up an `rc.lua` that points to this checkout, your config, the fonts and the session units. In
`config.lua` write e.g. `return { theme = "manga-yoru", keyhint = true }`.

- **You already have an `rc.lua`?** `install.sh` keeps it, and vimado stays off. Run `./install.sh --replace-rc`: it
  backs yours up, then switches to vimado.
- **Start it:** log out and choose "awesome". Or reload: `mod+ctrl+r` in stock awesome; later, inside vimado,
  `mod+shift+z R`.
- **Go back:** `./install.sh --undo` removes what it installed and names the backup of your `rc.lua`
  ([Undo](INSTALL.md#undo)).

Or install a package, for every user of the machine, with its own login entry beside awesome's: `vimado` from the AUR
([Arch](INSTALL.md#arch-aur)) or the `.deb` of the latest release ([Ubuntu](INSTALL.md#ubuntu-deb) 24.04 and 26.04). On
other distros, `sudo make install`.

The programs vimado's keys use, in one `pacman` line: [INSTALL.md](INSTALL.md#dependencies). Flags, dependencies and the
session env: [INSTALL.md](INSTALL.md).

## First steps

`mod` is your `modkey` (Super by default). vimado starts in `insert` mode, where keys go to your apps.

1. `mod+;` enters **normal** mode, where single keys move and arrange windows. `i` goes back to insert.
2. In normal mode (and every mode but insert), `?` opens the palette on that mode's keys, so you can look one up.
3. `mod+:` opens the command palette: apps, desk commands, keybindings, open windows and lines.
4. `:tutor` in the palette (or `bin/vimado-tutor`) teaches normal mode by doing, in hands-on lessons
   ([Try it first](#try-it-first)).
5. `Zh` in normal mode (`mod+shift+z h` from anywhere) opens vimado's docs; the palette's `help [doc [section]]` picks one.

Every key is in [docs/KEYBINDINGS.md](docs/KEYBINDINGS.md).

## Documentation

| doc | what |
|-----|------|
| [INSTALL.md](INSTALL.md) | packages, install.sh, make install, dependencies, autostart units, session env, DPI |
| [docs/CONFIG.md](docs/CONFIG.md) | every `config.lua` key: type, values, default |
| [docs/CUSTOMIZING.md](docs/CUSTOMIZING.md) | the guides to those keys, lines, wallpaper, themes, kitty/GTK/Qt, library use |
| [docs/API.md](docs/API.md) | `vimado.api`, the stable API for your own Lua modules: entries, signals, versioning |
| [docs/MIGRATING.md](docs/MIGRATING.md) | moving an existing awesome `rc.lua` to vimado: keys, rules, lines, what vimado replaces, a worked vivid example |
| [docs/KEYBINDINGS.md](docs/KEYBINDINGS.md) | global keys, mouse, popups, the modal layer (normal, visual, client, media, pointer) |
| [docs/THEMES.md](docs/THEMES.md) | the twelve themes, density, DPI, portrait and short screens, screenshot tour |
| [docs/ai.md](docs/ai.md) | vimado AI: the Ollama chat, options, actions, security |
| [docs/mcp.md](docs/mcp.md) | MCP: setup, tool tiers, dev tier, threat model |
| [docs/ASSETS.md](docs/ASSETS.md) | fonts, programs per distro, session daemons |
| [CONTRIBUTING.md](CONTRIBUTING.md) | tools, make targets, the gate, nested sessions, captures |
| [SECURITY.md](SECURITY.md) | reporting a vulnerability |
| [CHANGELOG.md](CHANGELOG.md) | what changed |

vimado AI's `type=lua` replies run arbitrary Lua inside AwesomeWM, gated only by your confirmation:
treat the Ollama model as trusted ([docs/ai.md](docs/ai.md#security)).

## Questions and bugs

Open a [GitHub issue](https://github.com/vimado/vimado/issues), for questions too.

## License

MIT (code). Bundled fonts under SIL OFL 1.1, but Permanent Marker under Apache 2.0: see [docs/CREDITS.md](docs/CREDITS.md).

vimado takes in two earlier projects: **fllowm** (the AI layer) and **vivid** (the modal layer).
Its design system is on the branch [`docs/vimado-design`](https://github.com/vimado/vimado/tree/docs/vimado-design).
Original design: "Awesome WM · Manga Theme" (Claude Design handoff bundle).
