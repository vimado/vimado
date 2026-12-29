# Contributing to vimado

You don't have to read [CLAUDE.md](CLAUDE.md): it holds notes for AI agents. It is useful to look things up:
what each module does (*Layout*), which modules must not load awesome (*Conventions*) and awesome 4.3's traps.

Questions and bugs: open a [GitHub issue](https://github.com/vimado/vimado/issues). Security problems: [SECURITY.md](SECURITY.md).

## Tools

Each level needs the ones above it. The package names are Arch's.

Level 1, `make check`: enough for most changes.

```bash
sudo pacman -S --needed git make diffutils lua53 busted luacheck
```

Level 2, `bin/test-xephyr.sh`, `make xephyr`, `bin/vimado-tutor`: vimado in a window (inotify-tools: `-w`; figlet: big
letters).

```bash
sudo pacman -S --needed awesome xorg-server-xephyr xterm xorg-xprop inotify-tools figlet
```

Level 3, `make test-integration*`:

```bash
sudo pacman -S --needed xorg-server-xvfb which xdotool socat jq python imagemagick gtk3 xorg-xrandr xorg-xset xorg-xwininfo
```

Level 4, `make test-install`:

```bash
sudo pacman -S --needed bubblewrap desktop-file-utils
```

Level 5, `make test-package`:

```bash
sudo pacman -S --needed podman
```

Ubuntu names that differ (24.04 and 26.04; `make check` passes on both. Of levels 2 to 5, only the README's
[trial](README.md#try-it-first) was run on an Ubuntu host, on 24.04; level 5 tests the `.deb` in containers of both):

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
| xdotool, ImageMagick 7 (`magick`), kitty, nvim, htop, hostname (Arch `inetutils`) | `bin/capture-ui.sh`, `bin/record-demo.sh` |
| chromium, thunar, tumbler (thunar's thumbnails) | `bin/record-demo.sh`: the recording's two GUI apps, to show that the keys work on any window |
| xterm, a C compiler with libX11 + libXtst headers | `make bench` (`bin/bench-wm-ops.sh`) |
| somewm, Xwayland, wlr-randr, wayland-protocols, libwayland-client + libxkbcommon headers | `make bench BENCH_ARGS='-b somewm …'` |

## Verify

1. `make check` — the gate: syntax (Lua 5.3), lint, drift of the generated files, busted. No X server.
2. `bin/test-xephyr.sh` — the real functional test; `awesome -k` only parses.
3. After UI changes, `bin/capture-ui.sh` retakes `docs/screenshot.png` and `docs/screens/`; after
   chrome size changes, `bin/capture-ui.sh -p WxH@DPI` (repeatable) retakes `docs/screens/dpi/`.

busted may run a newer Lua than awesome's 5.3, so a green spec doesn't prove 5.3 compatibility;
`make syntax` does.

LuaJIT is the coming Lua floor (ADR 0024 on `docs/adr`, epic #449). `make check-luajit` is its gate, not part of
`make check` yet. `make test-luajit` groups failures by cause; for one entry per test:
`make test-luajit BUSTED_ARGS="-o plainTerminal spec/x_spec.lua"`.

`AWESOME=/path/to/awesome` picks the build for the `test-integration*` targets, `make xephyr` and `make bench`
(default: `awesome` on PATH), e.g. a 4.3 built on LuaJIT: `AWESOME=~/awesome-luajit/bin/awesome make test-integration-mcp`.
awesome's development branch, from an uninstalled package: [docs/awesome-git.md](docs/awesome-git.md).

The integration suites run in a throwaway home on a private D-Bus and fail if a file vimado writes in the
real one changed meanwhile, by them or by a vimado you use. A new script sources `spec/private_session.sh` first, like the others.

### CI

On GitHub, `.github/workflows/check.yml` runs `make check` on every PR, in an Alpine image with busted on Lua 5.3
(`.ci/scripts/install-deps.sh` installs the tools). `packages.yml` runs `make test-package` on PRs that touch what the
[packages](#packages) hold, and `release.yml` on a tag. The Xephyr and other xvfb targets aren't in CI.

### Nested sessions

`bin/test-xephyr.sh [-d :N] [-r WxH] [-D DPI] [-m] [-s] [-w] [-c]` runs this checkout in a nested Xephyr.
Press `Ctrl+Shift` in its window first, so it gets every key; again releases them.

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
`spec/mcp/integration/run_*.sh` do), so it can't take the host's `org.freedesktop.Notifications`
and `awesome-client` can't reach the real awesome. The script prints the address; target the
nested awesome with `DBUS_SESSION_BUS_ADDRESS=<printed> awesome-client '...'`. `-s` hands the bus
address to the shared systemd user manager (`bin/vimado-session.sh`), and a private bus would die
with the script, so `-s` stays on the host bus (opt-in; the same applies with `VIMADO_XEPHYR_BUS=host`).
It only signals the awesome it started, never a real session. Xephyr's RandR reports one output
whatever its heads and awesome prefers RandR, so `-m` turns RandR off: awesome then sees each
Xinerama head as a screen, and the MCP dev tool `fake_screen` can add and remove screens
(`spec/mcp/integration/run_multihead.sh` tests the multi-head keys and screens coming and going). The MCP `dev` tier ([docs/mcp.md](docs/mcp.md#dev-tier-nested-sessions-only))
drives a nested session from an agent.

A nested run keeps its cache and vimado AI's history in a throwaway directory and leaves your kitty and GTK files alone.
Its power dialog only names the commands, and `kill` and freeze reach only programs started in that window.

### Tutor lessons

vimado tutor (`bin/vimado-tutor`, ADR 0018) runs a lesson from `vimado/tutor.lua` in a nested session.
A lesson is data: `setup` (lines of words, `[a-z]+`, unique), the `cursor` word, and `steps`;
optionally `classes` (`{ word = "Class" }`, for `f` and `*`) and `insert = true` (keys typed as
globals, never `mod+;`). A step chains from the previous goal and holds:

- `text`: the instructions; keys go in backticks (drawn in the accent);
- `goal`: `{ cursor = word }` and/or `{ lines = { { words } } }`, where `"*"` is any window that
  isn't a lesson word (an app the user opened). A goal without `lines` keeps the last `lines` named.
  `test = function(view)` adds a predicate over `tutor.view`: per-line `inks` and `folds`, and
  `props[word]` (`floating`, `maximized`, `fullscreen`, `ontop`, `mark`); `prop`, `inks` and
  `folded` in `vimado/tutor.lua` build the usual ones;
- `par` (keys), `hints` (shown from twice par on);
- `solution`: the keys, and `calls`: the actions they must reach (`{ "motion", "w" }`,
  `{ "operate", "cut" }`, `{ "insert", "a" }`, `{ "undo" }`; other actions as `{ name, first string
  argument }`); in a lesson with `insert`, keys are globals as `vimado/bindings.lua` writes them (`mod+Shift+j`);
- `input`, set with `input(step, text)`: text typed into the palette or pick list after the keys, then
  Enter (par counts only the keys).

`spec/tutor_spec.lua` feeds every `solution` through the live keytables (normal, then visual or
client mode once a key enters them) and checks `calls`, so a rebinding fails `make check` until the
lesson follows it; motion steps are also replayed over `vimado/document.lua` to their goal.
`make test-integration-tutor` replays every lesson in awesome under xvfb (xdotool keys, the runner's
own goal checks), and lesson 1 again without figlet (`VIMADO_TUTOR_FIGLET=0`) and on two heads; run
it after changing a lesson, the runner or a key a lesson uses.

### Captures

`bin/capture-ui.sh [-d :N] [-o outdir] [-m | -p WxH@DPI...]` runs a temp copy of the working tree in
Xephyr at 96 dpi with demo terminals, a fake `mpc` and a scratch config, and writes PNG8 images:
`docs/screenshot.png` and `docs/screens/*.png` (the images the docs embed), or with `-p`
a legibility subset per profile into `docs/screens/dpi/`. `-m` takes only `docs/screenshot.png`, the README's main
picture. It asks the nested vimado before the launcher, power and
image wallpaper shots, and stops, naming the shot and writing nothing, when the launcher, the dialog or the image
isn't there.

`bin/record-demo.sh [-d :N] [-o outdir]` remakes `docs/demo.gif`, the README's recording, with the same setup
and tools, plus chromium on a scratch profile. It types its key table into the nested vimado and takes
a frame per key once the windows have settled and the GUI apps have painted; the time a frame is held and the
caption strip are added when encoding. It stops, writing nothing, when a command leaves other windows on the
lines than the table says. Commit only a final version: each one stays in the history.

### Benchmarks

`bin/bench-wm-ops.sh` (`make bench`) times window management in vimado and in the stock
`/etc/xdg/awesome/rc.lua`, each in its own Xephyr with a private D-Bus and scratch XDG dirs, on the
same desktop (`-l` lines of `-c` xterms). Two layers: `api` runs the same awful calls in both WMs
and times them in-process up to the end of the Lua refresh pass (`bin/bench-wm-ops.lua`); `key`
injects each WM's own binding with XTEST and waits for the X event that pass ends with
(`bin/bench-xprobe.c`). Phases (`-p`): `cold` (first run in a fresh WM, `-R` starts), `warm`,
`keys`, `tail` (CPU in the 350 ms after an op), `profile` (a `debug.sethook` sampler per op) and,
opt-in, `idle` (`-i` s of idle CPU after a 60 s settle, then `-i` s of the sampler: the polling cells).
`felt` (vimado only, #505) times what a person waits for, from the key to the *last* repaint it set off
(`bench-xprobe -S`: markers until 150 ms pass without one; the first repaint is kept too): launcher
open, a typed key and backspace over `-a` fake apps, close; `launcher-type` / `palette-type` type `b r o w` (the ranking of a growing query, #580); palette open / close; client mode enter /
exit with the keyhint; `mod+j` / `mod+k` onto a closed fold; line switches (#749) `line` (`mod+3` /
`mod+1`) and `line-next` (`mod+j` / `mod+k`) with the folds open; and `-T` `awesome.restart()`s to the
new start's last repaint. `-s desk` adds felt `focus` (`super+Tab`, to the last tiled client and back
so both ends of a focus change touch the mat) and `resize`
(`alt+l` / `alt+h`, the floating mat's width), so the inset mat's repaint shows too (#796,
`BENCH_INSETS=0` turns vimado's `insets` knob off in the desk config and the same scene runs matless).
Each `-R` start is a fresh vimado (keyhint on, own app dir), so its first
press is the cold one; with `profile` the sampler runs per scenario (`vimado-prof-felt_*.txt`).
`-F line,fold` runs only those felt scenarios. `-s desk` swaps the plain xterms for a desk-like scene
(#749, defaults `-l 6 -c 7 -r 1920x1200`; `-D` for DPI): per line, kittys (the `terminal`, when kitty is
installed; `BENCH_KITTY=0` uses xterms, a loaded host can drop a kitty before it maps) whose shells set long program titles once they run, one xterm and two `BenchGui` clients (no
terminal: the inset mat), the last floating and each line's last focus (a line switch lands on it);
`minimap.cols = 4` and labels where the checkout has them.
Ink switches (#787): `-I` gives each line its own ink, so every line switch changes it. `-X` (desk) runs
what follows the ink for real: kitty includes `vimado.conf` and vimado's `SIGUSR1` reaches this bench's
kittys only (told by `BENCH_DIR` in their environment), each line's tiled `BenchGui` client is a GTK3
window (`bin/bench-gtk.py`, python-gobject) and a nested xsettingsd is HUPed when vimado flips the GTK
slot (needs kitty, xsettingsd, inotifywait); `summary.md` adds the CPU per press of awesome and of the
clients (kitty, GTK, xsettingsd) per felt scenario. `-P` times an ink change's parts in-process
(`os.clock`: every `ink.subscribe` callback, `ink.set`, `wallpaper.set` and its render, stamp and root
set) into `inkprobe.tsv`; the GC steps that land in a part count to it, so time a suspect alone too.
`VIMADO_SRC=<checkout>` benches another vimado (a worktree of an older commit) with this checkout's bench.
It writes `*.tsv`, `*-prof-*.txt` and `summary.md` (median / p95, vimado / vanilla ratio, the scene and
the load average at start and end) to `-o`.
`AWESOME=/path/to/awesome` (and `VANILLA_RC=` for that build's stock rc) compares other builds.
`-b somewm` (#772) runs the same phases under a headless somewm (`somewm-client test start`, as
`make test-somewm`; `SOMEWM_PREFIX` as there), the output resized to `-r` at 60 Hz with `wlr-randr`, the
xterms on Xwayland, a Wayland kitty, Lua by `somewm-client test eval`, `vanilla` somewm's stock rc.
`bin/bench-wlprobe.c` types the keys with a virtual keyboard (`zwp_virtual_keyboard_v1`, its XML vendored in
`bin/protocol/`) and times two ends: `pass`, the end of the last Lua pass (the markers are monotonic
times `bench-wm-ops.lua` appends to `marks`: what the X columns measure; somewm repaints a drawable at the
frame's `clay::declare`, not through `delayed_call`, so a repaint marks there), and the frame somewm presented
next, from `ext-image-copy-capture-v1` (a capture completes on the next damaged frame; its
`presentation_time` is the output's present). somewm has no Lua frame signal, and `wp_presentation` only
reports frames carrying a client's own surface, never the bars vimado draws. A pass that presented nothing new
within 500 ms counts as a miss with its pass kept. The capture copies every damaged frame (software GLES on the
headless host), so the frame column includes that copy.
RSS guard: a watcher polls the nested awesome's resident memory every 0.5 s and, past `-M` MiB
(default 1024), SIGKILLs it and fails the run with the reason, before the host's OOM killer picks a
victim (agent VMs share their RAM). `summary.md` ends with each WM's peak RSS; a full run stays
under 200 MiB, so a peak far above that is a leak worth chasing (#305 was a signal handler per
layout switcher press, which the keys and profile phases repeat hundreds of times).
Don't edit `bin/` while it runs: bash reads the script as it goes.

## somewm

vimado is an AwesomeWM 4.3 config; [somewm](https://somewm.org) (Wayland, awesome's Lua API) is its
second, best-effort backend (#216; installing and starting it: [INSTALL.md](INSTALL.md#somewm)). `vimado/compat.lua` is the seam: on awesome each call is the
4.3 one. `make test-somewm` boots vimado on somewm's headless test host (private bus, no host
display), maps and closes a GTK3 client (python-gobject) to check vimado's manage / unmanage
handlers, freezes and thaws it, switches to a de then an fr layout and checks the digit-row fold and
`modal.key`'s level follow (somewm has no keymap API: vimado compiles its RMLVO with `xkbcli`, from
libxkbcommon; `libxkbcommon-tools` on Ubuntu; without it a `us` fold only) (somewm draws no dashed frozen border: clients stay rectangular,
so only the frozen border colour and titlebar word show), checks that Clay draws both skins' top bars and a real client's titlebars whole (a second
boot under nahui-vivid), the power dialog's screentone, the nahui titlebar foot's glyphs, the sysmon cells, the sidebar's minimap cells (a press on one reaches its client) and player, the palette with its pick list (in both skins), the desk menu, the mark bubble and the keyhint panel, and, with vimado AI on
the integration tests' mock Ollama, its chat and bar pill; two clients' distinct ids (`compat.client_id`: somewm's `c.id`, kept by its in-place reload) and their lines across `awesome.restart()`; vimado's toasts and a D-Bus one, in the MCP notification log; the MCP tools ported to somewm's APIs (docs/mcp.md); screens through its outputs and `wlr-randr` (`spec/somewm/screens.sh`); the autostart apps, once and not again on a reload (`spec/somewm/autostart.sh`); opens the on-demand chrome and lists the widgets Clay refuses. Then `spec/somewm/clients.sh` maps Wayland clients (kitty,
`gtk3-demo` on `GDK_BACKEND=wayland`), runs MCP's read and act tools against them and types modal keys
with `wtype`: normal mode, passthrough of a
global to the grabber, nothing leaking to the client; vimado's on-screen keyboard typing into a client and into the grabber (#467); it needs `kitty`, `gtk3-demo` (gtk3-demos),
`wtype`, `socat`, `jq`. None of it is part of
`make check`. Build somewm v2.1.0 into a throwaway prefix (wlroots comes as a bundled meson wrap):

```sh
git clone --depth 1 -b v2.1.0 https://github.com/trip-zip/somewm ~/.cache/somewm-src
cd ~/.cache/somewm-src
meson setup build --prefix ~/.cache/somewm -Dlua_pkg=lua5.3 -Dpam=disabled -Dsystemd=disabled --buildtype=release
ninja -C build install && rm -rf build
```

then `make test-somewm SOMEWM_PREFIX=~/.cache/somewm` in the checkout. An installed somewm works too, LuaJIT
builds included: `SOMEWM_PREFIX=/usr` for the AUR `somewm-git`.

somewm after v2.1.0 (seen on 2.1.2.r69) requires GLES2, also on the headless host: v2.1.0's fallback to pixman
is gone. Without a GPU it renders with llvmpipe and needs read-write access to `/dev/udmabuf` (group `kvm` on Arch);
without it `test start` fails with `couldn't create allocator`.

<!-- sync:commands:start -->
## Make targets

| Command | Description |
|---------|-------------|
| `make check` | `syntax lint check-examples check-kitty check-gtk check-qt check-onboard check-keys check-api check-mcp check-themes check-config test`: the gate, no X server |
| `make test` | `busted`: unit specs (shell + vimado AI) |
| `make syntax` | `luac5.3 -p` on every tracked Lua file (awesome's runtime) |
| `make lint` | `luacheck vimado rc.lua theme.lua`; warnings pass, errors fail |
| `make check-luajit` | `syntax-luajit lint-luajit test-luajit`, all run: the LuaJIT gate (not in `check`) |
| `make syntax-luajit` | parse every tracked Lua file with LuaJIT, listing each line it refuses |
| `make lint-luajit` | luacheck for globals and fields LuaJIT lacks (`table.unpack`, `utf8`, `math.type`...); warnings fail |
| `make test-luajit` | busted under LuaJIT, failures grouped by cause (`BUSTED_ARGS`) |
| `make gen-tokens` | regenerate vimado/tokens.lua from tokens.json (`TOKENS_REF`, default `origin/docs/vimado-design`) |
| `make check-tokens` | fail if vimado/tokens.lua is stale against tokens.json (not in `check`) |
| `make check-assets` | fail if a tokens.json font family has neither fonts/ + licence nor a docs/ASSETS.md entry (not in `check`) |
| `make check-design` | `check-manga-tokens` + `check-components` + `check-canon`: vimado's design snapshot against manga (t)ui's (not in `check`; run after every re-snapshot; skipped without `MANGA_REF`, a private branch) |
| `make check-manga-tokens` | fail if vimado's `manga-*` tokens drifted from manga (t)ui's tokens.json (runs the artifact's `tools/sync_manga.py`; needs python3) |
| `make check-components` | fail if `tools/manga-components.json` disagrees with either snapshot's cards or the `[m]` tags in the vimado-design snapshot's README components table |
| `make check-canon` | fail if the vimado-design snapshot's `assets/Canon/{sfx,kaomoji,ascii-art}.md` differ from manga (t)ui's `assets/` (they are copied unchanged) |
| `make gen-kitty` | regenerate kitty/vimado-<theme>.conf from vimado/tokens.lua |
| `make check-kitty` | fail if kitty/*.conf is stale against vimado/tokens.lua |
| `make gen-gtk` | regenerate gtk/vimado-<theme>.{gtk3,gtk4-theme,gtk4}.css from vimado/tokens.lua |
| `make check-gtk` | fail if gtk/*.css is stale against vimado/tokens.lua |
| `make gen-qt` | regenerate qt/vimado-<theme>.conf (qt6ct colour schemes) from vimado/tokens.lua |
| `make check-qt` | fail if qt/*.conf is stale against vimado/tokens.lua |
| `make gen-onboard` | regenerate onboard/vimado-<theme>.{theme,colors} (Onboard) from vimado/tokens.lua |
| `make check-onboard` | fail if onboard/* is stale against vimado/tokens.lua |
| `make gen-keys` | regenerate docs/KEYBINDINGS.md's key tables (between `gen:keys` markers) from the keytables |
| `make check-examples` | load and validate every examples/*/config.lua as vimado does (no X server) |
| `make check-keys` | fail if docs/KEYBINDINGS.md's key tables are stale against the keytables |
| `make gen-api` | regenerate docs/API.md's signals table (between `gen:api` markers) from vimado.api |
| `make check-api` | fail if docs/API.md is stale against vimado.api, or a Lua block doesn't parse under Lua 5.3 |
| `make gen-mcp` | regenerate docs/mcp.md's tier table and tool list (between `gen:mcp` markers) from vimado/mcp |
| `make check-mcp` | fail if docs/mcp.md's tier table or tool list is stale against vimado/mcp |
| `make gen-themes` | regenerate docs/THEMES.md's theme tables (between `gen:themes` markers) from the palette |
| `make check-themes` | fail if docs/THEMES.md's theme tables are stale against the palette |
| `make gen-config` | regenerate docs/CONFIG.md's knob reference (between `gen:config` markers) from vimado/knobs.lua and vimado/defaults.lua |
| `make check-config` | fail if docs/CONFIG.md is stale against the knobs, the defaults or the guides' anchors, or docs/CUSTOMIZING.md states a default |
| `make test-integration` | vimado AI in awesome under xvfb against a mock Ollama |
| `make test-integration-prompt` | as test-integration, with the simple prompt widget |
| `make test-integration-real` | vimado AI against a real Ollama on :11434 |
| `make test-integration-mcp` | vimado's MCP socket and tools in awesome under xvfb |
| `make test-integration-tutor` | replay every vimado tutor lesson's solution in awesome under xvfb |
| `make test-setup` | bin/vimado-setup, install.sh and their --undo in throwaway homes (no X server) |
| `make install` / `make uninstall` | install vimado system-wide or remove it (`PREFIX`, `DESTDIR`, `WITHOUT_FONTS`): [INSTALL.md](INSTALL.md#system-wide) |
| `make test-install` | make install into a throwaway `DESTDIR`, then vimado from it read-only at `/usr` with no checkout in sight (bwrap, Xvfb, Xephyr) |
| `make test-package` | build the Arch package and the `.deb` and test each in a clean container (`DISTRO`, `ENGINE`, `OUT`): [Packages](#packages) |
| `make test-somewm` | boot vimado headless under somewm, list the widgets Clay refuses, MCP + modal keys with Wayland clients (SOMEWM_PREFIX) |
| `make xephyr` | run vimado in a nested Xephyr display (functional test) |
| `make bench` | window-management latency, vimado vs the stock rc.lua, and vimado's felt scenarios (palette, launcher, modes, folds, restart), in nested Xephyr (BENCH_ARGS, AWESOME) |
<!-- sync:commands:end -->

## Make variables

Defaults live in the Makefile. To override per machine, copy
[`.make.env.example`](.make.env.example) to `.make.env` (untracked, included by the Makefile);
`make VAR=value` and exported env vars win over it when the file uses `?=`.

| Variable | Default | Purpose |
|----------|---------|---------|
| `LUA` | `/usr/bin/lua5.3` | interpreter for `gen-*`, `check-assets` and `check-components` |
| `LUAJIT` | `luajit` | interpreter for `syntax-luajit` and `test-luajit` |
| `BUSTED_ARGS` | empty | busted arguments for `make test-luajit` |
| `TOKENS_REF` | `origin/docs/vimado-design` | git ref holding tokens.json |
| `TOKENS_JSON` | empty | local tokens.json, read instead of `TOKENS_REF` |
| `MANGA_REF` | `origin/docs/manga-tui-design` | git ref holding the manga (t)ui snapshot (`check-design`) |
| `BENCH_ARGS` | empty | flags for `bin/bench-wm-ops.sh` (`make bench`), e.g. `-w vimado -p warm,keys` |
| `DISTRO` | empty (all) | which of `arch ubuntu:24.04 ubuntu:26.04` `make test-package` runs |
| `SOMEWM_PREFIX` | empty | somewm install prefix for `make test-somewm`; empty uses `PATH` |

## Design sources

The vimado design system is on the orphan branch
[`docs/vimado-design`](https://github.com/vimado/vimado/tree/docs/vimado-design) (`SOURCE.md` names the version). `vimado/tokens.lua`,
`kitty/*.conf`, `gtk/*.css` and `qt/*.conf` are generated from its `tokens.json` (`make gen-tokens`, `gen-kitty`, `gen-gtk`, `gen-qt`, `gen-onboard`): never edit them.
The key tables in `docs/KEYBINDINGS.md` (between `<!-- gen:keys:<block>:start/end -->`) are
generated from the keytables (`make gen-keys`): a row's text is its entry's `doc`, else its label;
entries sharing a `row` (the key cell) make one row. Edit the keytable, never the table; the prose
around it stays hand-written.
The signals table in `docs/API.md` (between `<!-- gen:api:signals:start/end -->`) is generated from
the `when` / `fields` data `vimado/api.lua` keeps next to each signal (`make gen-api`); `make
check-api` also holds the `###` sections to `vimado.api`'s entries and parses every Lua block. Edit
`vimado/api.lua`, never the table; the entries' prose stays hand-written.
The knob reference in `docs/CONFIG.md` (between `<!-- gen:config:<block>:start/end -->`) is generated from
`vimado/knobs.lua` (`make gen-config`): its defaults, value lists and key sets are read from the code the entries
point at, and `spec/knobs_spec.lua` tries every entry against the settings check. A new or changed knob needs
its entry there; the guides in `docs/CUSTOMIZING.md` stay hand-written and link to it instead of naming defaults.

## Packages

`packaging/arch/PKGBUILD` and `packaging/debian/build.sh` (plain `dpkg-deb`) wrap `make install`: a new file goes in
the Makefile, never there. The `.deb`'s version comes from `vimado/version.lua` (`0.1.0-dev` becomes `0.1.0~dev`); the
PKGBUILD's `pkgver` is a copy that `spec/version_spec.lua` checks. A program added to
[docs/ASSETS.md](docs/ASSETS.md#programs) also goes in the PKGBUILD's `optdepends`, `packaging/debian/control` and
`README.Debian`; `spec/packaging_spec.lua` checks that.

`make test-package` builds each package and tests it in clean Arch, Ubuntu 24.04 and 26.04 containers: namcap or
lintian, the install, a session started from the login entry's `Exec` as a fresh user, `vimado setup` and its undo,
the removal. It needs podman (`ENGINE=docker` for docker). The packages and a screenshot per distro land in `dist/`.
One distro: `make test-package DISTRO=arch`. A container has no display manager, no systemd user session and no logind:
the login screen, the session daemons, suspend and lock need a real machine.

## Releases

vimado has one version, in `vimado/version.lua`; MCP reports it (`vimado_state.version`, `serverInfo`). It is
[SemVer](https://semver.org): while it is 0.x, a minor release may break knobs, keys or paths (each listed
under *Breaking*) and a patch only fixes. Between releases `main` carries the next version with `-dev`.

`vimado.api` has its own version ([docs/API.md](docs/API.md#versioning)), because modules depend on the API,
not on vimado's looks. A major bump of the API needs at least a minor of vimado (from 1.0 on, a major), and each
release's `### API` part names the API version it ships.

A release needs, in order:

1. `make check`, the integration suites (`make test-integration-mcp`, `make test-integration-tutor`),
   `make test-install`, `make test-setup` and `make test-package` pass.
2. Fresh captures (`bin/capture-ui.sh`).
3. `vimado/version.lua` without `-dev`, and `## Unreleased` in CHANGELOG.md renamed to `## X.Y.Z (YYYY-MM-DD)`;
   `spec/version_spec.lua` fails without that section.
   `pkgver` in `packaging/arch/PKGBUILD` is that version too (the spec checks it), with `pkgrel=1`.
4. The tag `vX.Y.Z` on that commit, pushed to GitHub.
5. `.github/workflows/release.yml` succeeds: it builds and tests the packages, then makes the GitHub release with the
   `.deb`. It refuses a tag that isn't `vimado/version.lua`'s version.
6. The AUR. The checksum is of the tarball GitHub makes for the tag, so the PKGBUILD in that tarball can't have it: it
   has zeros, and `makepkg` refuses them. Fill it in in a clone of the AUR repository, never here. `updpkgsums` is in
   `pacman-contrib`; run this in the vimado checkout, on the tag:

   ```bash
   git clone ssh://aur@aur.archlinux.org/vimado.git ../vimado-aur
   cp packaging/arch/PKGBUILD packaging/arch/vimado.install ../vimado-aur/
   cd ../vimado-aur
   updpkgsums
   makepkg -f
   makepkg --printsrcinfo > .SRCINFO
   ```

   Look at `git diff`, install the package once (`sudo pacman -U`), then push:

   ```bash
   git add PKGBUILD vimado.install .SRCINFO
   git commit -m "vimado X.Y.Z"
   git push origin HEAD:master
   ```
7. The next version with `-dev`, and a new `## Unreleased`; `pkgver` becomes that version, without `-dev`.

Only a packaging mistake to fix on the AUR: raise `pkgrel` there and here.

## Commits and decisions

- [Conventional Commits](https://www.conventionalcommits.org) (`feat:`, `fix:`, `docs:`, `chore:`...),
  atomic, imperative subject of 72 chars or less. User-facing changes get a line in
  [CHANGELOG.md](CHANGELOG.md) under *Unreleased*.
- Branch off `main`, open a PR on [GitHub](https://github.com/vimado/vimado).
- vimi, who signs some commits and comments, is the project's AI agent.
- `#N` in code and docs, and `old-N` in commit messages, are numbers from a private
  tracker from before the first public release. They are not GitHub issues.
- Non-trivial decisions are ADRs (`NNNN-title.md`, Nygard format) on the `docs/adr` branch.

## Maintainers only

These parts need a private forge or a private branch. A contributor can skip them.

The manga skin's design comes from manga (t)ui, on the private branch `docs/manga-tui-design`. After re-snapshotting
that branch or `docs/vimado-design`, run `make check-design`; without the private branch it skips.

Woodpecker runs the pipelines in `.ci/pipelines/` (Alpine image, busted on Lua 5.3;
the image tag pins the toolchain, installed by `.ci/scripts/install-deps.sh`):

| Pipeline | Runs | When |
|---|---|---|
| `check.yml` | `make check` | every PR (drafts included), manual |
| `design.yml` | `make check-design` | daily `design-drift` cron, PRs touching `Makefile`, `bin/check-components.lua` or the pipeline, manual |

The design snapshots are orphan branches without `.ci/`, and Woodpecker reads the pipeline from the
commit it builds, so pushing a re-snapshot triggers nothing: run `make check-design` by hand,
or start `design.yml` manually on main.
Locally: `woodpecker lint .ci/pipelines`; `woodpecker exec --local` needs a plain clone (not a
worktree) and skips the clone steps, so seed `.ci-refs/` yourself for `design.yml`.
