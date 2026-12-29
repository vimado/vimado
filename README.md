# ビ vimado: a window manager that edits like vim and looks like manga

Tags are lines, windows are words: `dip` cuts a paragraph of them, `p` puts it back, `u` undoes.

![vimado in normal mode, keys captioned: dip cuts a paragraph of three lines, six windows; p puts them back below the next line; 2u undoes both; 2x cuts two windows of six and . cuts two more; 2u brings them back](docs/demo.gif)

vimado (*vee-MAH-doh*, ビマド) is vi + 窓 *mado*, "window". It runs on [AwesomeWM](https://awesomewm.org) 4.3 and
replaces its default setup: bar, launcher, notifications, keys and colours.

## How it works

Your desktop is a document, and vim's grammar works on it. You type a verb and what it acts on: `dd` cuts a line,
`3dw` three windows, `dip` a paragraph. What you cut is hidden, not closed, until you put it back.

| in vim | in vimado |
|--------|-----------|
| line | a tag (a workspace). A screen starts with one; more come as you need them, and an empty one goes |
| word | a window |
| paragraph | a run of lines in one ink (accent colour). All lines start in one; `tp` starts a new one |
| register, mark, macro | cut windows, a window to jump back to, recorded keys |

Modes decide where your keys go. In **insert** mode, where you start, they go to your apps. `mod+;` enters **normal**
mode to move between windows and rearrange them (`mod` is Super by default). From there, **visual** selects several windows,
**client** moves and resizes one, **media** drives the music player, and **pointer** clicks without a mouse.

![A desktop in the manga-kami theme: an editor, a file manager in its patterned mat and a prompt over a wallpaper of a cat in a cape; a tab per window in the bar, three lines in the gutter on the left](docs/screenshot.png)
<sub>Line 1 of three: an editor in its column, a file manager and a prompt floating. The left side column shows a piece per window.</sub>

## Try it first

vimado runs in a window on your current X desktop, before you install it. Get what it needs. On Arch (this also
upgrades your system, since Arch doesn't support partial upgrades):

```bash
sudo pacman -Syu --needed awesome git xorg-server-xephyr xterm xorg-xprop less
```

On Ubuntu 24.04 or 26.04 (tried in containers of both):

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

## Install

**A package** serves every user of the machine and adds a "vimado" login entry beside awesome's. Your awesome config is
left alone.

- **Arch:** the `.pkg.tar.zst` of the [latest release](https://github.com/vimado/vimado/releases/latest)
  ([how](INSTALL.md#arch)).
- **Ubuntu 24.04 and 26.04:** the `.deb` of the [latest release](https://github.com/vimado/vimado/releases/latest)
  ([how](INSTALL.md#ubuntu-deb)).
- **Other distros:** `sudo make install` from a checkout ([how](INSTALL.md#system-wide)).

Then log out and choose "vimado". `vimado setup`, once per user, adds a `~/.config/vimado/config.lua` for your settings.

**A checkout** is for one user, or for changing vimado itself. Skip the first line if you have cloned it already:

```bash
git clone https://github.com/vimado/vimado.git && cd vimado
./install.sh
```

Then log out and choose "awesome".

- `install.sh` keeps an `rc.lua` you already have, and vimado stays off. `./install.sh --replace-rc` backs yours up and
  switches to vimado.
- `./install.sh --undo` removes what it installed and names the backup ([Undo](INSTALL.md#undo)).

Settings are one Lua table in `config.lua`, for example `return { theme = "manga-yoru", keyhint = true }`. A change
takes effect when awesome restarts: `mod+shift+z R`. Your windows and lines stay. The programs the default keys use, such
as kitty, are listed in [INSTALL.md](INSTALL.md#dependencies).

**Known limits:**

- X11 is the main target: used daily on Arch, tested on Ubuntu in containers only.
- Wayland, through [somewm](https://somewm.org), is best effort ([INSTALL.md](INSTALL.md#somewm)).

## Features

**Keys**

- **Vim's grammar:** motions, counts, operators, text objects, registers, marks, macros, `.` and undo, on windows and
  lines ([all keys](docs/KEYBINDINGS.md#normal-mode)).
- **One keymap:** `mod` plus a normal-mode key runs it from any app: `mod+j` is `j`, `mod+w` then `h` is `^W h`.
  The few exceptions are [listed](docs/KEYBINDINGS.md#one-source).
- **One palette** (`mod+:`): search apps, commands, keys, windows and lines, or run `!uptime` or `term htop`.
  `mod+r` lists the apps alone.

**Look**

- **Bar and gutter:** the bar has a tab per window; the focused one holds the title and `– □ ×`. Once two lines hold
  windows, a side column, the gutter, maps them: a row per line, a piece per window. Until then the bar has a small map.
- **Matching apps:** kitty and GTK apps take the theme's colours, Qt 6 apps if you opt in
  ([how](docs/CUSTOMIZING.md#kitty)). The wallpaper is drawn by vimado, or your own image.

**Desktop**

- **A whole shell:** notifications, volume and brightness display, screen lock and blanking when idle, a power
  dialog, an on-screen keyboard, scratchpads, and two layouts of its own, `bsp` and `scroll`
  ([docs/CUSTOMIZING.md](docs/CUSTOMIZING.md)).
- **Terminals first:** a terminal is named by the program in it and opens in the focused one's directory. Other apps get
  a patterned mat, like a photo pasted on the page ([more](docs/CUSTOMIZING.md#tui-first)).

**Agents and AI**, both off by default

- **MCP:** an agent such as Claude Code can inspect and drive the session over a local socket, in permission tiers
  ([docs/mcp.md](docs/mcp.md)).
- **vimado AI** (`mod+g`): ask a local Ollama model to "move firefox to tag 3"; every change asks you first. Its
  `type=lua` replies run arbitrary Lua inside AwesomeWM, gated only by your confirmation: treat the model as trusted
  ([security](docs/ai.md#security)).

## Skins

Two skins share every key and feature, with six themes each ([docs/THEMES.md](docs/THEMES.md#themes)):

- **manga** (default): ink on newsprint, screentone, hard shadows, and a big sound-effect word on the wallpaper.
- **nahui**: calm and dense, amber on near-black or on paper, with thin borders and line icons. Set
  `theme = "nahui-midnight"`.

![The nahui-midnight theme: amber accents on near-black, htop and nvim floating over a terminal](docs/screens/theme-nahui-midnight.png)

## Screenshots

| | |
|---|---|
| ![Command palette: apps, desk commands and keybindings in one search](docs/screens/palette.png) | ![Normal mode: the mode chip in the bar and the mode-coloured border](docs/screens/modal-manga-kami-normal.png) |
| **`mod+:`**: one search over apps, desk commands, keybindings, windows and lines. | **Normal mode**: the chip in the bar, the focused window in the mode's colour. |
| ![Panel wallpaper: an inked image framed as a koma on the desk](docs/screens/wall-panel.png) | ![Four notifications, top right: a finished job, a red one for a low battery, the playing track, and vimado AI](docs/screens/notify-manga-kami.png) |
| `wallpaper_mode = "panel"`: your image as one **koma** (コマ, a manga panel) on the desk. | **Notifications** in the accent ink; critical ones turn red. |

| | | |
|---|---|---|
| ![manga-kami: black ink on cream paper, a red accent](docs/screens/theme-manga-kami.png) | ![manga-yoru: cream on dark blue, a coral accent](docs/screens/theme-manga-yoru.png) | ![nahui-vaporwave: pink and cyan on dark purple, a sunset over a grid](docs/screens/theme-nahui-vaporwave.png) |
| `manga-kami` 紙 newsprint (default) | `manga-yoru` 夜 indigo night | `nahui-vaporwave` pink and cyan at sunset |

All twelve themes, density, DPI, portrait screens and the rest of the tour: [docs/THEMES.md](docs/THEMES.md).

## First steps

1. `mod+;` enters **normal** mode. `h` `j` `k` `l` move between windows and lines; `i` goes back to insert.
2. `mod+enter` opens a terminal, `mod+r` the launcher. In normal mode, `o` opens an app on a new line.
3. `?` in normal mode searches that mode's keys, and `mod+:` searches everything.
4. `:tutor` (or `bin/vimado-tutor`) teaches normal mode by doing.
5. `mod+shift+z h` (`Zh` in normal mode) opens this README, and `help` in the palette lists the other docs.

## Documentation

| doc | what |
|-----|------|
| [INSTALL.md](INSTALL.md) | packages, install.sh, make install, dependencies, autostart, session env |
| [docs/KEYBINDINGS.md](docs/KEYBINDINGS.md) | every key and mode, the mouse, the palette, coming from stock awesome |
| [docs/CONFIG.md](docs/CONFIG.md) | every `config.lua` key: type, values, default |
| [docs/CUSTOMIZING.md](docs/CUSTOMIZING.md) | guides to those keys: lines, rules, wallpaper, kitty/GTK/Qt |
| [docs/THEMES.md](docs/THEMES.md) | the themes, density, DPI, portrait and short screens, screenshot tour |
| [docs/MIGRATING.md](docs/MIGRATING.md) | moving an existing awesome `rc.lua` to vimado |
| [docs/API.md](docs/API.md) | `vimado.api`, the stable API for your own Lua modules |
| [docs/mcp.md](docs/mcp.md), [docs/ai.md](docs/ai.md) | agents over MCP; the Ollama chat |
| [docs/ASSETS.md](docs/ASSETS.md) | fonts, programs per distro, session daemons |
| [CONTRIBUTING.md](CONTRIBUTING.md), [SECURITY.md](SECURITY.md) | sending a change; reporting a vulnerability |
| [docs/MAKE.md](docs/MAKE.md), [docs/BENCHMARKS.md](docs/BENCHMARKS.md), [docs/somewm-tests.md](docs/somewm-tests.md) | make targets, benchmarks, testing on somewm |
| [docs/MAINTAINING.md](docs/MAINTAINING.md) | packages, releases |
| [CHANGELOG.md](CHANGELOG.md) | what changed |

## Questions and bugs

Open a [GitHub issue](https://github.com/vimado/vimado/issues), for questions too.

## License

vimado's code is [MIT](LICENSE). Bundled third-party work keeps its own licence: the fonts SIL OFL 1.1 (Permanent Marker:
Apache 2.0), some icon shapes, colours and files ISC or MIT. [docs/CREDITS.md](docs/CREDITS.md) lists them all.

vimado takes in two earlier projects: **fllowm** (the AI layer) and **vivid** (the modal layer).
Its design system is on the branch [`docs/vimado-design`](https://github.com/vimado/vimado/tree/docs/vimado-design).
Original design: "Awesome WM · Manga Theme" (Claude Design handoff bundle).
