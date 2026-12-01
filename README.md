# vimado — an AwesomeWM rice

vimado (vi + 窓, *mado*, a window) is one window manager with two skins: **manga** (ink on newsprint,
halftone, hard shadows) and **nahui** (dense, calm, amber on near-black). Both share one shell
model and one keymap. The design system is the
[vimado artifact](docs/vimado-design).

Today the **manga** skin ships, for [AwesomeWM](https://awesomewm.org) v4.3: numbered taglist,
glyph layout indicator, dynamic lines with a minimap, ANSI inks, a Cairo-drawn SFX wallpaper,
a rofi launcher, manga-styled notifications and print-page decorations. **nahui** is in progress: its colours,
bar, titlebars and wallpaper are in.

vimado takes in an earlier project: **fllowm** (the AI layer).

![Line 1 in the master layout: top wibar, the aux side bar as the document's minimap, sys widgets and now-playing](docs/screenshot.png)
<sub>Line 1 · kitty, master layout. Top wibar, aux side bar as the minimap (a cell per client), sys widgets and the rotated now-playing strip.</sub>

## Features

- **Dynamic lines** — the desktop is a vim document: a screen starts with one line (tag) and
  grows; a line goes when it empties and is labelled by its master client (ADR 0015).
- **ANSI inks** — one of 8 manga-tuned ANSI inks reskins the desktop accent.
- **Cairo wallpaper** — paper noise + halftone + big rotated SFX word. No PNG needed.
  Or put an image in a **koma** (コマ, a manga panel) on the desk, or **full bleed**, inked to match.
- **Top wibar** — accent launcher, aux-bar toggle, taglist (viewed lines, or all of them with
  occupancy when the aux bar is hidden), glyph layoutbox, tasklist of viewed tags, systray,
  accent clock.
- **Aux side bar** (`mod+b`) — paper column, the document's minimap (a row per line, a cell per
  client; it widens by cells only), cpu/mem/gpu/net/vol, rotated
  mpd/playerctl now-playing with play/pause and progress. Compacts on short screens; becomes a
  bottom row on portrait screens.
- **Rofi launcher** with a native `awful.menu` fallback when rofi is absent.
- **Command palette** (`mod+p`): one centred search over the apps, the desk menu's commands,
  every keybinding, open windows and tags, plus `kill <name>` and `rename <name>`.
- **Themed apps**: kitty, GTK 3/4 and (opt-in) Qt 6 apps are generated from the same tokens and
  follow the tag ink live. See [docs/CUSTOMIZING.md](docs/CUSTOMIZING.md#kitty).
- **Desk menu** on right-click of the desktop: launcher, palette, layout cycle, restart, workspaces,
  and a **power · session** dialog (lock / suspend / logout / reboot / shutdown).
- **Manga notifications** (the design's dunst toast: ink header, accent `✦`, hard shadow),
  and ASCII `– □ ×` titlebars on every window (the tiled master wears an `M`) over a foot
  with `● master · <layout>` and the window title.
- **Modal layer** (`mod+;`, on by default): the desktop as a vim document. Tags are lines, clients
  are words: motions, counts, marks, operators and registers, plus visual, client, media and
  pointer modes. See [docs/KEYBINDINGS.md](docs/KEYBINDINGS.md#modal-layer).
- **One keybinding source**: every key is a mode action, and the `mod+` keys are the subset bound
  globally. They keep working inside a mode, `keys` rebinds them, and `modal = false` keeps only
  them ([docs/KEYBINDINGS.md](docs/KEYBINDINGS.md#one-source)).
- **MCP** (opt-in): an agent such as Claude Code inspects and drives the session over a local
  socket, in permission tiers, with no eval. See [docs/mcp.md](docs/mcp.md).
- **vimado AI** (`mod+g`, opt-in): ask in plain English ("move firefox to tag 3"); a local
  Ollama model answers, and every change asks for confirmation. See [docs/ai.md](docs/ai.md).
- Bundled **Inter Tight** + **Inter** + **JetBrains Mono** + **Iosevka Charon** (+ **Iosevka Charon Mono** for kitty) + **Darumadrop One** + **Yusei Magic** (JP kana) + **Permanent Marker** (SFX) + **Caveat Brush** (hand notes) fonts.

## Screenshots

| | |
|---|---|
| ![Command palette: apps, desk commands and keybindings in one search](docs/screens/palette.png) | ![Normal mode: the mode chip in the bar and the mode-coloured border](docs/screens/modal-manga-kami-normal.png) |
| **`mod+p`**: one search over apps, desk commands, keybindings, windows and tags. | **Normal mode**: the chip in the bar, the focused client in the mode colour. |
| ![Panel wallpaper: an inked image framed as a koma on the desk](docs/screens/wall-panel.png) | ![Notifications: a normal and a critical toast, top right](docs/screens/notify-manga-kami.png) |
| `wallpaper_mode = "panel"`: your image as one **koma** on the desk, inked. | **Notifications** in the tag's ink; critical ones turn red. |

| | | |
|---|---|---|
| ![manga-kami](docs/screens/theme-manga-kami.png) | ![manga-yoru](docs/screens/theme-manga-yoru.png) | ![nahui-midnight](docs/screens/theme-nahui-midnight.png) |
| `manga-kami` 紙 newsprint (default) | `manga-yoru` 夜 indigo night | `nahui-midnight` amber on near-black |

All ten themes, density, DPI, portrait screens and the rest of the tour: [docs/THEMES.md](docs/THEMES.md).

## Quick start

```bash
git clone <this-repo> vimado && cd vimado
./install.sh                          # rc.lua -> this checkout, config, fonts, session units
$EDITOR ~/.config/vimado/config.lua     # e.g. return { theme = "manga-yoru", keyhint = true }
```

Log out and choose "awesome", or `mod+shift+r` to reload. Flags, dependencies and the session
env: [INSTALL.md](INSTALL.md).

## Documentation

| doc | what |
|-----|------|
| [INSTALL.md](INSTALL.md) | install.sh, dependencies, autostart units, session env, DPI |
| [docs/CUSTOMIZING.md](docs/CUSTOMIZING.md) | every `config.lua` key, tags, wallpaper, themes, kitty/GTK/Qt, library use |
| [docs/KEYBINDINGS.md](docs/KEYBINDINGS.md) | global keys, mouse, popups, the modal layer (normal, visual, client, media, pointer) |
| [docs/THEMES.md](docs/THEMES.md) | the ten themes, density, DPI, portrait and short screens, screenshot tour |
| [docs/ai.md](docs/ai.md) | vimado AI: the Ollama chat, options, actions, security |
| [docs/mcp.md](docs/mcp.md) | MCP: setup, tool tiers, dev tier, threat model |
| [docs/ASSETS.md](docs/ASSETS.md) | fonts, programs per distro, session daemons |
| [CONTRIBUTING.md](CONTRIBUTING.md) | tools, make targets, the gate, nested sessions, captures |
| [CHANGELOG.md](CHANGELOG.md) | what changed |

vimado AI's `type=lua` replies run arbitrary Lua inside AwesomeWM, gated only by your confirmation:
treat the Ollama model as trusted ([docs/ai.md](docs/ai.md#security)).

## License

MIT (code). Bundled fonts under SIL OFL 1.1 — see [docs/CREDITS.md](docs/CREDITS.md).
Original design: "Awesome WM · Manga Theme" (Claude Design handoff bundle).
