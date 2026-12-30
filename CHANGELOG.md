# Changelog

vimado and `vimado.api` have separate versions: the headings here are vimado's, each *API* part names `vimado.api`'s.

## Unreleased

### Breaking

- `client_rules` refuses `honor_size_hints`, `master` and `slave`: awesome did nothing with them, so a rule that set
  them did nothing either. A config that uses one now starts on the defaults with a toast. Write `size_hints_honor`
  for `honor_size_hints`. Drop `master` and `slave`, or call `awful.client.setmaster(c)` from a
  [`rules`](docs/CONFIG.md#rules) callback.

### Fixed

- The key hint strip (`keyhint = true`) shows its whole text at every DPI. Where its 14 px margins rounded up, as at
  100 dpi, it was 1 px too narrow and cut the text short.
- `install.sh` run from another checkout now moves the link of an optional service you enabled (picom, nm-applet)
  there too. It stayed on the old checkout.

## 0.1.1 (2026-12-29)

### Added

- An Arch package on the release page, beside the `.deb`: download it and install it with `sudo pacman -U`
  ([INSTALL.md](INSTALL.md#arch)). The AUR, which 0.1.0 names, takes no new accounts for now; a package there comes later.

### Fixed

- The command palette and the launcher stay inside the screen when their list grows after they opened, as it does when the
  installed apps are found. In nahui at 1280x800 the footer and the last rows were below the edge.
- vimado tutor's panel starts with the key that comes first, `mod+;`, whenever a step's keys would go to the window
  instead. It was the dim last line.
- The README's trial line for Arch installs `less`, which opens the docs (`mod+shift+z h`).
- The hints for a missing `socat` or `inotify-tools` name `pacman -Syu`: Arch doesn't support partial upgrades.

## 0.1.0 (2026-12-29)

The first public release. vimado turns [AwesomeWM](https://awesomewm.org) 4.3 into a window manager that edits like vim
and looks like manga:

- The desktop is a vim document. Tags are lines, windows are words, and motions, counts, operators, registers, marks,
  macros and undo work on them.
- It is a whole shell, not a theme: bars, launcher, command palette, notifications, volume and brightness display,
  power dialog, lock and idle handling, on-screen keyboard, and matching kitty, GTK and Qt colours.
- Two skins share one keymap: **manga** (ink on newsprint, the default) and **nahui** (dense and calm), six themes each.
- One Lua table, `~/.config/vimado/config.lua`, holds your settings; an API and hooks take your own code.

**It needs** AwesomeWM 4.3 on X11, and nothing else to start. The programs its default keys use are listed in
[INSTALL.md](INSTALL.md#dependencies). Install it from the AUR, as a `.deb` on Ubuntu 24.04 and 26.04, with
`make install`, or from a checkout with `install.sh` ([INSTALL.md](INSTALL.md)).

**Known limits**

- Arch is where it is used daily. On Ubuntu the package is tested in containers only: login from a display manager,
  the session daemons, suspend and the lock were not tried.
- Wayland, through [somewm](https://somewm.org) 2.1, awesome's development branch and awesome on LuaJIT are best effort
  ([which builds work](INSTALL.md#other-awesome-builds)).
- No tablet mode: a touch screen works, but nothing rotates by itself ([Tablets](INSTALL.md#tablets)).
- A change to `config.lua` needs a restart of awesome (`ZR`); windows and lines stay. libadwaita apps take new colours
  only when they start.
- While vimado is 0.x, a minor release may change settings, keys or paths. Each such change is listed here under
  *Breaking*.

### API

- `vimado.api` 1.0.0, the one module promised to user code. Entries: `version`, `on`, `ink.current`, `ink.subscribe`,
  `client.focused`, `client.move`, `line.active`, `line.new`, `toast`, `pick`, `spawn`, `draw.canvas`, `draw.row`,
  `draw.spark`, `draw.label`.
- Signals through `api.on`: `vimado::modal`, `vimado::lines`, `vimado::line_moved`, `vimado::zen`, `vimado::battery`,
  `vimado::registers`.
- Every function of yours that vimado calls gets one table, `ctx`, and runs guarded: an error is logged and toasted, and
  vimado carries on. The fields per place are part of 1.0.0:
  - bar builders (`wibar.left` / `center` / `right`): `screen`, `skin`, `side`, `size`;
  - gutter builders (`gutter_sections`): `screen`, `orient`, `skin`, `size`;
  - `minimap.labels` functions: `client`; `minimap.marks` functions: `client`, `mark`;
  - `cells`: `fn` gets `name`, `report`; `parse` gets `name`, `output` and returns text or `{ text, alert, level }`;
  - `notifications.template`: `look` (`skin`, `accent`, `bg`, `fg`, `edge`, `critical`, `width`) and `notification`
    (`app`, `title`, `message`, `icon`, `urgency`, `actions`).

  [docs/API.md](docs/API.md) describes them all.

### Added

**Keys** ([docs/KEYBINDINGS.md](docs/KEYBINDINGS.md))

- Modes: insert, normal, visual, client (one window), media (the player) and pointer (click through a 3x3 grid), plus
  modes of your own.
- One action, one key: a global is `mod` + its normal-mode key. `keys = require("vimado.keys.vanilla")` brings back
  awesome's stock window and layout keys, `modal = false` turns the modes off.
- Operators over windows and lines: cut, yank, put, close, pin and fold, with text objects, `.`, undo, registers, letter
  marks, a jumplist and macros.
- Lines come and go as you use them. They can be named, reordered, folded, grouped into paragraphs with their own ink,
  and filled by rules. Lines, marks and layouts survive a restart of awesome.
- Scratchpads, windows docked to a screen edge, keys for floating windows, a zen mode, and freezing a window's process.
- Learning it: `bin/vimado-tutor` teaches by doing in a nested window, `?` lists a mode's keys, and `Zh` opens the docs.

**Look** ([docs/THEMES.md](docs/THEMES.md))

- Twelve themes, day / night pairs that switch at set times, three densities (`normal`, `touch`, `tv`), and sizes that
  follow the display's DPI.
- A top bar whose middle is a row of tabs, one per window, the focused one holding the title and `– □ ×`.
- A gutter with a minimap of every line, system cells and now-playing. It shows once a second line holds windows; until
  then the bar has a small minimap of its own.
- Terminals are named by the program they run. Other windows get a tone mat, floating ones a lift, sticky ones a folded
  corner and a row of their own in the minimap.
- Wallpapers drawn by vimado, or your images: framed, full bleed, or rotating from a folder.

**Desktop** ([docs/CUSTOMIZING.md](docs/CUSTOMIZING.md))

- One palette for apps, commands, keys, windows and lines; it also runs shell commands (`!cmd`, `term cmd`) and stands
  in for dmenu (`vimado-dmenu`).
- Layouts beyond awesome's own: `bsp` and `scroll`.
- Screenshots, screen lock, blanking and suspend when idle, battery warnings, a keyboard layout switch, and an on-screen
  keyboard. At a critical battery vimado suspends the machine after 60 s;
  [`power.critical_action`](docs/CONFIG.md#power)` = false` only warns.
- Session daemons as systemd user units, and your XDG autostart entries
  ([INSTALL.md](INSTALL.md#autostart)).
- kitty, GTK 3 and GTK 4 apps follow the theme and the line's ink; Qt 6 does with `qt = true`.

**Your own code and agents**

- Every setting is checked when it loads and described in [docs/CONFIG.md](docs/CONFIG.md). A mistake is named in a
  toast, and vimado starts on its defaults.
- `config.lua` can load modules of its own. They can add cells, bar and gutter parts, toast templates, modes, rules and
  startup code.
- MCP, off by default: an agent can inspect and drive the session, in permission tiers ([docs/mcp.md](docs/mcp.md)).
- vimado AI, off by default: ask a local Ollama model to arrange windows; each action waits for your confirmation
  ([docs/ai.md](docs/ai.md)).

### Breaking

Only for someone who ran vimado from a checkout before this release:

- Most global keys changed: [old and new](docs/KEYBINDINGS.md#global-keys), and
  [how to keep an old one](docs/CUSTOMIZING.md#migrating-adr-0016).
- Settings and theme ids that were [renamed or retired](docs/CONFIG.md#retired-and-renamed) still load, with a toast. The
  themes `paper` and `night` don't: they are `manga-kami` and `manga-yoru`.
- Tiled windows have no titlebar of their own; `titlebars_on_tiled = true` brings it back. The gutter hides while one
  line holds windows; `gutter = true` keeps it.
- rofi is not used any more; `launcher_cmd = "rofi -show drun"` keeps it.
- Run `install.sh` again: it links the renamed kitty themes and the new session units.
