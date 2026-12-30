# Contributing to vimado

Thank you for looking. This page starts with the shortest way to a first change; the rest is there to look things up.

## Your first change

Install what `make check` needs. On Arch (Ubuntu's names are under [Tools](#tools)):

```bash
sudo pacman -Syu --needed git make diffutils lua53 busted luacheck
sudo pacman -S --needed awesome xorg-server-xephyr xterm xorg-xprop
```

The second line is for looking at vimado in a window. Then fork vimado on GitHub and clone your fork:

```bash
git clone https://github.com/YOU/vimado.git
cd vimado
git switch -c fix/short-name
```

1. Make the change.
2. Run `make check`. It takes seconds and needs no X server.
3. Look at it: `bin/test-xephyr.sh` runs your checkout in a window. Your own desktop isn't touched.
4. Commit, push to your fork, and open a pull request against `main` on [GitHub](https://github.com/vimado/vimado).

You don't have to read [CLAUDE.md](CLAUDE.md): it holds notes for AI agents. It is useful to look things up:
what each module does (*Layout*), which modules must not load awesome (*Conventions*) and awesome 4.3's traps.

## What is welcome

- **Small fixes:** a bug, a typo, an unclear sentence. Open a pull request, no issue needed.
- **Larger ideas:** a new feature, knob, key or dependency. Open an [issue](https://github.com/vimado/vimado/issues)
  first, so that nobody writes something that doesn't fit.
- **Bugs and questions:** an issue too. Security problems: [SECURITY.md](SECURITY.md).
- **AI tools** are fine: much of vimado is made with AI agents. You must understand what you send and have tested it.
- Your contribution is under the project's [MIT licence](LICENSE).

## Commits and pull requests

- [Conventional Commits](https://www.conventionalcommits.org) (`feat:`, `fix:`, `docs:`, `chore:`...),
  atomic, imperative subject of 72 chars or less.
- A change a user notices gets a line in [CHANGELOG.md](CHANGELOG.md) under *Unreleased* (add the heading if it is
  missing) and its docs in the same pull request.
- In the pull request, say what changed and why, and which commands you ran.
- Non-trivial decisions are ADRs (`NNNN-title.md`, Nygard format) on the `docs/adr` branch.
- vimi, who signs some commits and comments, is the project's AI agent.
- `#N` in code and docs, and `old-N` in commit messages, are numbers from a private
  tracker from before the first public release. They are not GitHub issues.

On GitHub, `.github/workflows/check.yml` runs `make check` and `make test-setup` on every PR and every push to `main`,
in an Alpine image with busted on Lua 5.3 (`.ci/scripts/install-deps.sh` installs the tools). `packages.yml` runs
`make test-package` on PRs that touch what the [packages](docs/MAINTAINING.md#packages) hold, and `release.yml` on a tag.
The Xephyr and other xvfb targets aren't in CI: run those yourself when your change needs them.

## Tools

Each level needs the ones above it. The package names are Arch's.

| level | for | packages |
|---|---|---|
| 1 | `make check`: enough for most changes | `git make diffutils lua53 busted luacheck` |
| 2 | `bin/test-xephyr.sh`, `make xephyr`, `bin/vimado-tutor`: vimado in a window (inotify-tools: `-w`; figlet: big letters) | `awesome xorg-server-xephyr xterm xorg-xprop inotify-tools figlet` |
| 3 | `make test-integration*` | `xorg-server-xvfb which xdotool socat jq python imagemagick gtk3 xorg-xrandr xorg-xset xorg-xwininfo` |
| 4 | `make test-install` | `bubblewrap desktop-file-utils` |
| 5 | `make test-package` | `podman` |

Install a level with `sudo pacman -Syu --needed` and its packages.

Ubuntu names that differ, on 24.04 and 26.04. In containers of both, `make check` passes, the README's
[trial](README.md#try-it-first) was tried, and level 5 tests the `.deb`. The rest of levels 2 to 5 was not run on Ubuntu:

| Arch | Ubuntu |
|------|--------|
| `lua53`, `busted`, `luacheck` | `lua5.3`, `lua-busted`, `lua-check` |
| `xorg-server-xephyr`, `xorg-server-xvfb` | `xserver-xephyr`, `xvfb` |
| `which` | `debianutils` (always installed) |
| `python`, `gtk3` | `python3`, `gir1.2-gtk-3.0` |
| `imagemagick` (7) | `imagemagick` (24.04 has 6, without the `magick` command) |
| `xorg-xrandr` and `xorg-xset` | `x11-xserver-utils` |
| `xorg-xprop` and `xorg-xwininfo` | `x11-utils` |

Only for special jobs:

| tool | for |
|------|-----|
| luajit, busted for Lua 5.1 (Arch `lua51-busted`) | `make check-luajit` (`/usr/bin/busted` is bound to a newer Lua) |
| xdotool, ImageMagick 7 (`magick`), kitty, nvim, htop, hostname (Arch `inetutils`), thunar, tumbler (thunar's thumbnails) | `bin/capture-ui.sh` (thunar and tumbler: only the main picture), `bin/record-demo.sh` |
| chromium | `bin/record-demo.sh`: with thunar, the recording's two GUI apps, to show that the keys work on any window |
| more | [benchmarks](docs/BENCHMARKS.md#tools), [tests on somewm](docs/somewm-tests.md) |

## Verify

1. `make check` is the gate: syntax (Lua 5.3), lint, drift of the generated files, busted. No X server.
2. `bin/test-xephyr.sh` is the real functional test; `awesome -k` only parses.
3. After UI changes, retake the [captures](#captures).

Every target and variable: [docs/MAKE.md](docs/MAKE.md).

busted may run a newer Lua than awesome's 5.3, so a green spec doesn't prove 5.3 compatibility; `make syntax` does.

LuaJIT is the coming Lua floor (ADR 0024 on `docs/adr`, epic #449). `make check-luajit` is its gate, not part of
`make check` yet. `make test-luajit` groups failures by cause; for one entry per test:
`make test-luajit BUSTED_ARGS="-o plainTerminal spec/x_spec.lua"`.

`AWESOME=/path/to/awesome` picks the build for the `test-integration*` targets, `make xephyr` and `make bench`
(default: `awesome` on PATH), e.g. a 4.3 built on LuaJIT: `AWESOME=~/awesome-luajit/bin/awesome make test-integration-mcp`.
awesome's development branch, from an uninstalled package: [docs/awesome-git.md](docs/awesome-git.md).

The integration suites run in a throwaway home on a private D-Bus and fail if a file vimado writes in the
real one changed meanwhile, by them or by a vimado you use. A new script sources `spec/private_session.sh` first, like the others.

## Nested sessions

`bin/test-xephyr.sh [-d :N] [-r WxH] [-D DPI] [-m] [-s] [-w] [-c]` runs this checkout in a nested Xephyr. Press
`Ctrl+Shift` in its window first, so it gets every key; again releases them.

| flag | effect |
|------|--------|
| `-d :N` | nested display (default `:5`); must be free |
| `-r WxH` | screen size (default `1280x800`); resize at runtime with `xrandr -d :N -s WxH` |
| `-D DPI` | screen DPI (default 96; prefer multiples of 24) |
| `-m` | multi-head: two `-r` heads side by side (Xinerama, RandR off); no `xrandr -s` then |
| `-s` | start the session units, pointing the shared user manager at this display until awesome quits; keeps the host session bus (see below) |
| `-w` | restart the nested awesome 1s after the last change in `vimado/`, `rc.lua` or `theme.lua`; skipped while `make syntax` fails |
| `-c` | print a checklist for a manual test |

The nested awesome runs on a private session bus (re-exec under `dbus-run-session`, as the
`spec/mcp/integration/run_*.sh` do), so it can't take the host's `org.freedesktop.Notifications` and `awesome-client`
can't reach the real awesome. The script prints the address; target the nested awesome with
`DBUS_SESSION_BUS_ADDRESS=<printed> awesome-client '...'`. `-s` hands the bus address to the shared systemd user manager
(`bin/vimado-session.sh`), and a private bus would die with the script, so `-s` stays on the host bus (opt-in; the same
applies with `VIMADO_XEPHYR_BUS=host`). It only signals the awesome it started, never a real session. Xephyr's RandR
reports one output whatever its heads and awesome prefers RandR, so `-m` turns RandR off: awesome then sees each
Xinerama head as a screen, and the MCP dev tool `fake_screen` can add and remove screens
(`spec/mcp/integration/run_multihead.sh` tests the multi-head keys and screens coming and going). The MCP `dev` tier
([docs/mcp.md](docs/mcp.md#dev-tier-nested-sessions-only)) drives a nested session from an agent.

A nested run keeps its cache and vimado AI's history in a throwaway directory and leaves your kitty and GTK files alone.
Its power dialog only names the commands, and `kill` and freeze reach only programs started in that window.

## Captures

Retake `docs/screenshot.png` and `docs/screens/` after UI changes, and `docs/screens/dpi/` (`-p WxH@DPI`, repeatable)
after chrome size changes.

`bin/capture-ui.sh [-d :N] [-o outdir] [-m | -p WxH@DPI...]` runs a temp copy of the working tree in Xephyr at 96 dpi
with demo terminals, a fake `mpc` and a scratch config, and writes PNG8 images: `docs/screenshot.png` and
`docs/screens/*.png` (the images the docs embed), or with `-p` a legibility subset per profile into `docs/screens/dpi/`.
`-m` takes only `docs/screenshot.png`, the README's main picture. It asks the nested vimado before the launcher, power
and image wallpaper shots, and stops, naming the shot and writing nothing, when the launcher, the dialog or the image
isn't there.

`bin/record-demo.sh [-d :N] [-o outdir]` remakes `docs/demo.gif`, the README's recording, with the same setup and tools,
plus chromium on a scratch profile. It types its key table into the nested vimado and takes a frame per key once the
windows have settled and the GUI apps have painted; the time a frame is held and the caption strip are added when
encoding. It stops, writing nothing, when a command leaves other windows on the lines than the table says. Commit only a
final version: each one stays in the history.

## Generated files

Edit the source of a generated file, never the file. `make check` fails when they differ (for `vimado/tokens.lua`:
`make check-tokens`). The commands are in
[docs/MAKE.md](docs/MAKE.md).

The vimado design system is on the orphan branch
[`docs/vimado-design`](https://github.com/vimado/vimado/tree/docs/vimado-design) (`SOURCE.md` names the version).
`vimado/tokens.lua`, `kitty/*.conf`, `gtk/*.css` and `qt/*.conf` are generated from its `tokens.json` (`make
gen-tokens`, `gen-kitty`, `gen-gtk`, `gen-qt`, `gen-onboard`): never edit them.

The key tables in `docs/KEYBINDINGS.md` (between `<!-- gen:keys:<block>:start/end -->`) are generated from the keytables
(`make gen-keys`): a row's text is its entry's `doc`, else its label; entries sharing a `row` (the key cell) make one
row. Edit the keytable, never the table; the prose around it stays hand-written.

The signals table in `docs/API.md` (between `<!-- gen:api:signals:start/end -->`) is generated from the `when` /
`fields` data `vimado/api.lua` keeps next to each signal (`make gen-api`); `make check-api` also holds the `###`
sections to `vimado.api`'s entries and parses every Lua block. Edit `vimado/api.lua`, never the table; the entries'
prose stays hand-written.

The knob reference in `docs/CONFIG.md` (between `<!-- gen:config:<block>:start/end -->`) is generated from
`vimado/knobs.lua` (`make gen-config`): its defaults, value lists and key sets are read from the code the entries point
at, and `spec/knobs_spec.lua` tries every entry against the settings check. A new or changed knob needs its entry there;
the guides in `docs/CUSTOMIZING.md` stay hand-written and link to it instead of naming defaults.

## Tutor lessons

vimado tutor (`bin/vimado-tutor`, ADR 0018) runs a lesson from `vimado/tutor.lua` in a nested session. A lesson is data:
`setup` (lines of words, `[a-z]+`, unique), the `cursor` word, and `steps`; optionally `classes` (`{ word = "Class" }`,
for `f` and `*`) and `insert = true` (keys typed as globals, never `mod+;`). A step chains from the previous goal and
holds:

- `text`: the instructions; keys go in backticks (drawn in the accent);
- `goal`: `{ cursor = word }` and/or `{ lines = { { words } } }`, where `"*"` is any window that isn't a lesson word (an
  app the user opened). A goal without `lines` keeps the last `lines` named. `test = function(view)` adds a predicate
  over `tutor.view`: per-line `inks` and `folds`, and `props[word]` (`floating`, `maximized`, `fullscreen`, `ontop`,
  `mark`); `prop`, `inks` and `folded` in `vimado/tutor.lua` build the usual ones;
- `par` (keys), `hints` (shown from twice par on);
- `solution`: the keys, and `calls`: the actions they must reach (`{ "motion", "w" }`, `{ "operate", "cut" }`, `{
  "insert", "a" }`, `{ "undo" }`; other actions as `{ name, first string argument }`); in a lesson with `insert`, keys
  are globals as `vimado/bindings.lua` writes them (`mod+Shift+j`);
- `input`, set with `input(step, text)`: text typed into the palette or pick list after the keys, then Enter (par counts
  only the keys).

`spec/tutor_spec.lua` feeds every `solution` through the live keytables (normal, then visual or client mode once a key
enters them) and checks `calls`, so a rebinding fails `make check` until the lesson follows it; motion steps are also
replayed over `vimado/document.lua` to their goal. `make test-integration-tutor` replays every lesson in awesome under
xvfb (xdotool keys, the runner's own goal checks), and lesson 1 again without figlet (`VIMADO_TUTOR_FIGLET=0`) and on
two heads; run it after changing a lesson, the runner or a key a lesson uses.
