# Installing vimado

vimado runs on [AwesomeWM](https://awesomewm.org) **4.3**. Arch is the checked target: vimado is used
and tested there. On Ubuntu 24.04 and 26.04 the [`.deb`](#ubuntu-deb) is tested in containers: its install and removal,
`vimado setup`, and a session on a virtual screen. A login from a display manager, the session daemons, suspend and the
lock were not tried on Ubuntu.

### Other awesome builds

| Build | Status | Notes |
|---|---|---|
| `awesome` 4.3 (Arch extra, Lua 5.3) | supported | the build `make check` and the integration tests run on by default |
| `awesome-git` (AUR, Lua 5.5) | best effort | starts and renders; known gaps in [docs/awesome-git.md](docs/awesome-git.md); fixes welcome, nothing tests it |
| `awesome` 4.3 on LuaJIT 2.1 (own build) | best effort | `make check-luajit` and every integration suite pass (`AWESOME=`, [CONTRIBUTING.md](CONTRIBUTING.md#verify)); needs lgi for Lua 5.1 (Arch `lua51-lgi`). Unpatched 4.3 breaks `awful.spawn` on GLib without `Gio.UnixInputStream` (seen on 2.90); vimado aliases it at setup |
| `awesome-luajit` (AUR, 4.3-3) | unsupported | orphaned; its PKGBUILD no longer configures: CMake 4 needs `-DCMAKE_POLICY_VERSION_MINIMUM=3.5`, and `LUA_INCLUDE_DIR` must be `/usr/include/luajit-2.1` |
| `awesome-luajit-git` (AUR) | best effort | awesome master on LuaJIT; every integration suite passes (`AWESOME=`, [docs/awesome-git.md](docs/awesome-git.md)), D-Bus toasts styled and logged (#587); the notification owner check still stays `unknown` |
| [somewm](#somewm) v2.1.0+ (Wayland, LuaJIT or Lua 5.3) | best effort | AUR `somewm-git` (LuaJIT) or built from source; `make test-somewm` covers it, not `make check` |

**Which to run.** For speed, awesome 4.3 on LuaJIT: in `make bench` (#505,
three interleaved rounds) vimado on it takes 0.81x stock 4.3's time from a key to the last repaint
(palette, launcher, modes, folds, restart), 0.91x on the window-management keys. `awesome-luajit-git`
is as fast (0.80x, 0.92x). Stock 4.3 stays the tested default; the
difference is a few ms a key, so it matters most on slow machines.

## Ways to install

| | a package: [Arch](#arch), [Ubuntu](#ubuntu-deb) | [`make install`](#system-wide) | [`install.sh`](#installsh) |
|---|---|---|---|
| for | every user of the machine | the same, on other distros | hacking on vimado, or one user |
| files | a read-only copy in `/usr` | a read-only copy under `PREFIX` | stay in the checkout; links from your home |
| root | yes | yes, unless you stage it with `DESTDIR` | no |
| login entry | "vimado", beside "awesome" | "vimado", beside "awesome" | "awesome" |
| `~/.config/awesome` | not read, not touched | not read, not touched | its `rc.lua` loads vimado |

Pick one: with `install.sh` beside another, your links in `~/.config/systemd/user` and `~/.config/awesome` stay on
the checkout.

## Arch

Download `vimado-<version>-1-any.pkg.tar.zst` from the
[latest release](https://github.com/vimado/vimado/releases/latest). Upgrade the system first, since the package brings
in awesome and Arch doesn't support partial upgrades:

```bash
sudo pacman -Syu
```

Then, in the directory the download is in:

```bash
sudo pacman -U ./vimado-*-any.pkg.tar.zst
```

Give pacman the file, not its address: for a package from the web it wants a signature, and this one has none.

It depends on awesome only. The programs the default keys use are optional dependencies; the line under
[Dependencies](#dependencies) installs them.

Then log out and choose "vimado". What the package puts where, the session daemons and the login entries are
[those of `make install`](#system-wide) with `PREFIX=/usr`. `vimado setup`, once per user, adds your own `config.lua`,
kitty's themes and the session env ([per-user files](#per-user-files)).

It doesn't update by itself: `pacman -Syu` leaves it as it is. To upgrade, install the next release's package the same
way. An AUR package comes later. To remove it, each user who ran `vimado setup` first runs:

```bash
vimado setup --undo
```

Then:

```bash
sudo pacman -R vimado
```

## Ubuntu (.deb)

For Ubuntu 24.04 and 26.04. Download `vimado_<version>_all.deb` from the
[latest release](https://github.com/vimado/vimado/releases/latest), and in the directory it is in:

```bash
sudo apt install ./vimado_*_all.deb
```

apt also installs awesome and, as recommended packages, the programs the default keys use. For vimado and awesome
alone, add `--no-install-recommends`. The other programs vimado can use are suggested packages;
`/usr/share/doc/vimado/README.Debian` says what each is for.

Then log out and choose "vimado". What the package puts where, the session daemons and the login entries are
[those of `make install`](#system-wide) with `PREFIX=/usr`; the licences are in `/usr/share/doc/vimado/copyright`.
`vimado setup`, once per user, adds your own `config.lua`, kitty's themes and the session env
([per-user files](#per-user-files)).

There is no apt repository: to upgrade, install the next release's `.deb` the same way. To remove it, each user who
ran `vimado setup` first runs:

```bash
vimado setup --undo
```

Then:

```bash
sudo apt remove vimado
```

## install.sh

```bash
git clone https://github.com/vimado/vimado.git && cd vimado
./install.sh
```

It writes `~/.config/awesome/rc.lua` pointing at this checkout, seeds `~/.config/vimado/config.lua`
(from `config.example.lua`, once), installs the bundled fonts into `~/.local/share/fonts/vimado`, the
kitty themes, the [session env](#session-env) file, and links and enables the
[systemd user units](#autostart). Then it lists the programs of the desktop stack it didn't find
(printed only; a missing program never fails the install).

| flag | effect |
|------|--------|
| `--replace-rc` | back up an existing `rc.lua` (`rc.lua.bak.<timestamp>`) and replace it |
| `--no-fonts` | skip the font install |
| `--no-units` | skip the systemd user units (session daemons) |
| `--undo` | [remove what it installed](#undo); add `-n` to only print what would go |
| `-h`, `--help` | usage |

The checkout stays where you cloned it (move it => rerun). An `rc.lua` that install.sh didn't write
is kept unless you pass `--replace-rc`: vimado sets up tags, bars, keys and rules, so it can't be
mixed into another config. When it keeps yours, install.sh still installs the rest but exits 1,
since vimado is not active. Nothing else in `~/.config/awesome` is touched; older
copy/symlink installs are migrated. Log out and choose "awesome", or reload: `mod+ctrl+r` in stock awesome; later, inside vimado, `mod+shift+z R` (`ZR`).

Overrides go in `~/.config/vimado/config.lua`, never in the checkout: [docs/CUSTOMIZING.md](docs/CUSTOMIZING.md).
To use vimado from your own `rc.lua` instead, see [library use](docs/CUSTOMIZING.md#use-as-a-library).

### Per-user files

vimado runs on its defaults with none of these. `bin/vimado-setup`, which `install.sh` calls, puts them in place;
it is safe to rerun and never rewrites a file of yours (`-n` only prints):

| file | what for |
|------|----------|
| `~/.config/vimado/config.lua` (or `$VIMADO_CONFIG`) | your settings, seeded once from `config.example.lua` |
| `~/.config/kitty/themes/vimado-*.conf`, `vimado.conf` | kitty's themes (links) and the live one; you add `include vimado.conf` |
| `~/.config/environment.d/90-vimado.conf` | the [session env](#session-env), seeded once |

vimado itself writes these while it runs, so that GTK apps match the theme. Other desktops read them too.
A `settings.ini` or `gtk.css` of your own is kept; `gtk = false` in `config.lua` turns this off ([GTK](docs/CUSTOMIZING.md#gtk)):

| file | what for |
|------|----------|
| `~/.config/gtk-3.0/settings.ini`, `~/.config/gtk-4.0/settings.ini` | GTK's theme and font |
| `~/.config/gtk-4.0/gtk.css` | the colours of libadwaita apps |
| `~/.local/share/themes/vimado-a`, `vimado-b` | the GTK theme, twice: vimado switches between them when the ink changes |

### Undo

Log out of vimado first (a running one writes its theme files again). Then see what would go:

```bash
./install.sh --undo -n
```

And remove it:

```bash
./install.sh --undo
```

It removes the `rc.lua` stub, the units' links, the fonts, the somewm entry, and through `bin/vimado-setup --undo`
the per-user files plus the GTK, Qt and Onboard files vimado generates while it runs. Only what is still vimado's
goes: links into a vimado tree, seeds nobody edited, files with vimado's marker line. The rest is kept and
listed: an edited `config.lua` or session env, vimado AI's history, your lines in `kitty.conf` and `~/.xinitrc`.
An `rc.lua` that `--replace-rc` backed up is named, for you to move back.

## System-wide

The default is `PREFIX=/usr/local`:

```bash
sudo make install
```

Log out and choose "vimado" (or "vimado (somewm)"). Your awesome config, if you have one, is left alone and
"awesome" still starts it. vimado needs nothing in your home directory; for your own `config.lua`, kitty's themes
and the [session env](#session-env) file run `vimado setup` once ([per-user files](#per-user-files)).

| path under `PREFIX` | what |
|---|---|
| `bin/vimado` | the one command: `vimado setup`, `tutor`, `theme`, `mcp`, `dmenu`, `--version` |
| `share/vimado` | vimado itself, laid out as the checkout, docs included. Where a guide says `bin/vimado-tutor`, type `vimado tutor` |
| `share/xsessions`, `share/wayland-sessions` | the login entries |
| `lib/systemd/user` | the [session daemons](#autostart) |
| `share/fonts/vimado`, `share/licenses/vimado` | the bundled fonts, all licences |

- **Session daemons** need no enabling: the polkit agent, xss-lock, udiskie and xsettingsd start with a vimado
  session, for every user, and not with other desktops. One off: `systemctl --user mask vimado-udiskie.service`.
  picom and nm-applet stay opt-in, as below.
- **Login entries:** a display manager may read `/usr/share` only. If "vimado" isn't in its list:
  `sudo ln -s /usr/local/share/xsessions/vimado.desktop /usr/share/xsessions/`.
- **From a tty:** `exec /usr/local/share/vimado/bin/vimado-awesome` in `~/.xinitrc`.
- **Missing programs:** only `install.sh` prints them; the list is in [docs/ASSETS.md](docs/ASSETS.md#programs).
- **Upgrade:** `make uninstall`, then `make install`, from the new source. `make install` removes nothing.
- **Remove:** each user first runs `vimado setup --undo` (it goes with the rest), then `sudo make uninstall`
  with the same `PREFIX`. What vimado kept because you edited it stays in your home.
- **`PREFIX=~/.local`** is not a full install: systemd doesn't look for units in `~/.local/lib`, nor do display
  managers list `~/.local/share/xsessions`. For one user, use `install.sh`. If you do it anyway, `make uninstall` leaves
  vimado AI's history in `share/vimado`, but takes the fonts `install.sh` put in `share/fonts/vimado`.

**Packages** stage it: `make install DESTDIR="$pkgdir" PREFIX=/usr`, as vimado's own do (`packaging/`). It needs no git, so a tarball will do, and
nothing in the tree is written to at runtime. `WITHOUT_FONTS="Inter JetBrainsMono"` leaves out the families a
distro has at the right version ([docs/ASSETS.md](docs/ASSETS.md#fonts)); depend on those instead.

## Dependencies

awesome is the only program vimado can't start without. This line adds the ones its default keys and session
daemons use (**core** below) on Arch. `-Syu` also upgrades the system: Arch doesn't support partial upgrades.

```bash
sudo pacman -Syu --needed awesome git kitty neovim less pamixer brightnessctl thunar maim xclip \
  xorg-xset xss-lock i3lock xsettingsd polkit-gnome udiskie
```

| tool | used for | required? |
|------|----------|-----------|
| awesome 4.3 | the WM | yes |
| Inter Tight, Inter, JetBrains Mono, Iosevka Charon, Iosevka Charon Mono, Darumadrop One, Yusei Magic, Permanent Marker, Caveat Brush | fonts | bundled ([docs/ASSETS.md](docs/ASSETS.md#fonts): licences, packages) |
| kitty | terminal (`terminal`), themed from the tokens (`include vimado.conf`) | core |
| nvim | editor (`editor`): opens your `config.lua` from the palette | core |
| less | opens vimado's docs (`Zh`), unless `$PAGER` or `docs.viewer` names another | core |
| xset | X11: idle lock and screen blanking | core |
| qt6ct | Qt 6 apps themed from the tokens and ink, opt-in: `qt = true` ([Qt](docs/CUSTOMIZING.md#qt)) | optional |
| xsettingsd | GTK 3 apps follow the tag ink live ([GTK](docs/CUSTOMIZING.md#gtk)) | core (`vimado-xsettingsd.service`) |
| pamixer / amixer | volume widget and keys | core |
| nvidia-smi | gpu widget | optional |
| mpc / playerctl | now-playing, media keys, media mode | optional |
| brightnessctl | brightness keys | core |
| thunar | file manager (`file_manager`) | core |
| maim + xclip | Print keys (screenshots) | core |
| xprintidle | `theme.defer = { idle = n }`: switch day/night after n s without input (small, in [extra]; falls back to the idle lock) | optional |
| xss-lock + i3lock, polkit-gnome, udiskie | session daemons: lock button, polkit prompts, automount | core ([autostart](#autostart)) |
| picom, nm-applet | compositing, network tray applet | optional (opt-in units) |
| x11-ssh-askpass | ssh passphrase prompt without a tty ([session env](#session-env)) | optional |
| xinit (`startx`) | start awesome from a tty (`~/.xinitrc`) | optional |
| Ollama + curl | vimado AI | optional (`ai = true`) |
| xterm (+ figlet) | `bin/vimado-tutor`'s lesson windows; figlet draws the words big (else a large font) | optional (tutor only) |
| xprop | `bin/vimado-tutor` sees with it whether you pressed `Ctrl+Shift` | optional (tutor only) |
| Xephyr | `bin/vimado-tutor` and nested test sessions (`bin/test-xephyr.sh`) run in a nested window | optional (tutor, tests) |
| socat | MCP bridge (`bin/vimado-mcp`), `bin/vimado-dmenu` | optional (`mcp = true`; dmenu falls back without it) |
| onboard / wvkbd | `osk.cmd`: an external on-screen keyboard ([Tablets](#tablets)) | optional |
| gtk3 | MCP `screenshot` (Gdk 3); `mod+shift+digit` inside a mode off a `us` layout | optional (`screen` tier) |

Package names per distro, and which programs the default keys and units rely on ("core"):
[docs/ASSETS.md](docs/ASSETS.md#programs).

## Autostart

Session daemons run as systemd user units, not from the WM. After `make install` they start by themselves
([system-wide](#system-wide)). `install.sh` links
`systemd/user/vimado-*` into `~/.config/systemd/user` and enables the polkit agent, xss-lock
(the power menu's **lock** needs it), udiskie and xsettingsd; picom and nm-applet are opt-in
(`systemctl --user enable vimado-picom.service vimado-nm-applet.service`). vimado starts
`vimado-session.target` (bound to `graphical-session.target`) at startup and stops it on quit.
A unit whose program is missing is skipped. `VIMADO_SESSION=0` turns the session start off (the
nested test sessions set it). Details: [docs/ASSETS.md](docs/ASSETS.md#session-daemons).

**Your own apps** start once per session, after vimado's units, and not again when awesome restarts:

- **XDG autostart entries** (`~/.config/autostart/*.desktop`, `/etc/xdg/autostart`), which apps like
  nextcloud install, start through systemd: vimado starts `vimado-autostart.target`, and
  `systemd-xdg-autostart-generator(8)` turns each entry into an `app-<name>@autostart.service`, stopped
  when you quit vimado. Re-run `install.sh` after an update to link the target
  and the drop-ins below.
  - One entry off: `cp /etc/xdg/autostart/<name>.desktop ~/.config/autostart/` and add `Hidden=true`
    to the copy. All of them off: `systemctl --user mask xdg-desktop-autostart.target` (this holds
    for every desktop you log in to).
  - `OnlyShowIn=` / `NotShowIn=` match `vimado`, and `awesome` or `somewm`.
  - The generator reads the entries at login: for a new one, log in again (with lingering enabled,
    run `systemctl --user daemon-reload` first). It skips entries that set `X-systemd-skip` or
    `X-GNOME-Autostart-Phase`; start those with the knob below.
  - picom, nm-applet and the polkit agent come from vimado's units above, not from their entries:
    `install.sh` links a drop-in that skips those under vimado (other desktops still start them). Enable
    `vimado-picom.service` or `vimado-nm-applet.service` to have them.
- **Plain commands** go in the [`autostart`](docs/CUSTOMIZING.md#core) list in `config.lua`.

With `VIMADO_SESSION=0` neither starts.

## Session env

Toolkit variables live in one file, `~/.config/environment.d/90-vimado.conf`, which `install.sh`
seeds once and never rewrites (it's yours after that): `SSH_ASKPASS` (x11-ssh-askpass, for ssh
prompts without a tty; commented out if the helper isn't installed) and, commented out,
`QT_QPA_PLATFORMTHEME=qt6ct` for Qt theming (opt-in: uncomment it, needs qt6ct). The systemd
user manager reads it at start; awesome doesn't under startx/xinit, so source it in
`~/.xinitrc` before `exec awesome` (`install.sh` prints the line until it's there):

```bash
set -a; . "${XDG_CONFIG_HOME:-$HOME/.config}/environment.d/90-vimado.conf"; set +a
```

`exec /path/to/vimado/bin/vimado-awesome` does that by itself, and loads that tree's `rc.lua` whatever is in
`~/.config/awesome`.

vimado then imports `SSH_ASKPASS` and `QT_QPA_PLATFORMTHEME` into the manager at startup, so units
see what awesome sees even before the manager is reloaded. Log out and back in after editing it.

## somewm

[somewm](https://somewm.org) is awesome's Lua API as a Wayland compositor; vimado runs on it from the
same checkout and `rc.lua` (`vimado/compat.lua` is the seam). What differs from X (lock, idle,
screenshots, screens, GTK): [docs/THEMES.md](docs/THEMES.md#somewm-wayland).

**Install** the AUR `somewm-git` (LuaJIT; not `somewm`, stale at 1.4.7), or **build** v2.1.0 from
source. The Lua it is built on decides the lgi 0.9.2 it loads:

| `-Dlua_pkg` | vimado | lgi |
|---|---|---|
| `luajit` (meson's autodetect prefers it) | yes (#455) | Arch `lua51-lgi` |
| `lua5.3` | yes | Arch `lua53-lgi`, Ubuntu `lua-lgi` |
| plain Lua 5.1 / 5.2 | no, `vimado-somewm` refuses it | - |

wlroots comes as a bundled meson wrap. Keep PAM and systemd on for a real session (the test prefix in
[docs/somewm-tests.md](docs/somewm-tests.md) turns them off):

```sh
git clone --depth 1 -b v2.1.0 https://github.com/trip-zip/somewm ~/.cache/somewm-src
cd ~/.cache/somewm-src
meson setup build --prefix /usr/local -Dlua_pkg=lua5.3 --buildtype=release
ninja -C build && sudo ninja -C build install
```

**Wayland tools** vimado uses there, instead of their X counterparts (`install.sh` lists the missing
ones once `somewm` is on `PATH`):

| tool | Arch / Ubuntu package | used for | replaces |
|---|---|---|---|
| swaylock | `swaylock` | lock button, lock on idle and suspend (#404) | xss-lock + i3lock |
| swayidle | `swayidle` | idle lock, screen blank, idle hint for suspend (#403) | `xset s` / DPMS |
| wl-copy | `wl-clipboard` | Print keys: copy the shot (#405); somewm takes the shot itself, no grim | maim + xclip |
| wlr-randr | `wlr-randr` | arrange screens (#402), or kanshi / wdisplays | xrandr |
| wtype | `wtype` | tests only: `make test-somewm` types modal keys with it | - |

**Session**: `make install` adds a "vimado (somewm)" entry for every display manager. `install.sh` writes one to
`~/.local/share/wayland-sessions/vimado.desktop`, which runs `bin/vimado-somewm`. greetd (tuigreet
`--sessions`) and ly can list that directory; GDM and SDDM read only
`/usr/share/wayland-sessions`, so copy it there (install.sh prints the `sudo install` line). From a
tty, run `bin/vimado-somewm` directly. It sets `XDG_SESSION_TYPE=wayland` and
`XDG_CURRENT_DESKTOP=somewm:vimado` (somewm's portal config matches the first name), sources the
[session env](#session-env) file as `~/.xinitrc` does on X, uses the systemd user bus when the
login left no `DBUS_SESSION_BUS_ADDRESS` (else `dbus-run-session`), and starts somewm on its own tree's
`rc.lua`; the entry passes `-c ~/.config/awesome/rc.lua`, so an `rc.lua` you kept stays in use.

vimado then imports `WAYLAND_DISPLAY`, `XDG_SESSION_TYPE`, `XDG_CURRENT_DESKTOP` and the session bus
into the systemd user manager and D-Bus activation and starts `vimado-session.target`, as on X. The
X-only units (picom, xsettingsd, xss-lock, nm-applet) skip themselves on `WAYLAND_DISPLAY`; the
polkit agent and udiskie run on either display.

**Test** without a session: `make test-somewm SOMEWM_PREFIX=<prefix>` boots vimado on somewm's
headless host (private bus, no host display); details in
[docs/somewm-tests.md](docs/somewm-tests.md).

### Troubleshooting: empty screen

**Symptom:** only a pointer, and the log says `no working Lua config found` after
`vimado/lines.lua:99: unexpected symbol near '/'`.

**Cause:** a vimado checkout from before the LuaJIT port (#449), whose `//` LuaJIT cannot parse, on a
LuaJIT somewm: update the checkout. Or somewm is built on plain Lua 5.1 / 5.2, which vimado does not
support; `vimado-somewm` refuses to start such a build.

**Check** which binary runs and what it is built on:

```sh
command -v somewm
somewm --version | grep Lua
ldd "$(command -v somewm)" | grep -i lua
```

Good: `somewm --version` shows `LuaJIT 2.1.x`, or `compiled: Lua 5.3.x`. Bad: `ldd` lists `liblua5.1` or
`liblua5.2` without `libluajit`.

`ldd` may also list `liblua.so.5.5`: libinput's, for its plugins, not the Lua somewm runs.

**Fix** for a 5.1 / 5.2 build: rebuild as above; for an existing
`build` directory use `meson setup --wipe build ...`, or it keeps the old Lua. Afterwards
`command -v somewm` must resolve to `/usr/local/bin/somewm`: an older binary earlier on `PATH` wins.

## Tablets

vimado has no tablet mode yet (epic #461: rotation, touch mapping, tablet mode and fold policy are not built).
What there is works on a touch screen with a keyboard-less session:

- `density = "touch"`: 40px bar, 44px hit targets ([docs/THEMES.md](docs/THEMES.md#density)).
- Long press as right click, on by default at `touch` (`long_press`, [docs/CUSTOMIZING.md](docs/CUSTOMIZING.md#density)).
- Touch routes into the modal layer (#465): tap the bar's mode chip to enter normal mode;
  while a mode holds, the same tap presses Esc. Tap a keyhint strip or panel item to run its
  key, and tap the bar's palette button (`cmd` in manga, the palette pictogram in nahui) to
  open the command palette.
- vimado's own on-screen keyboard, on X11 and somewm, nothing to install ([docs/CUSTOMIZING.md](docs/CUSTOMIZING.md#on-screen-keyboard)).

```lua
-- ~/.config/vimado/config.lua
return {
  density = "touch",
  osk = { enabled = true },   -- Zk, the palette's `osk` row and the bar's keyboard button
}
```

Optional packages. `onboard` and `wvkbd` only matter with `osk.cmd` (an external keyboard instead of vimado's:
[docs/CUSTOMIZING.md](docs/CUSTOMIZING.md#core)); `iio-sensor-proxy` and `xf86-input-wacom` are for
features that are not built, so vimado does not use them yet:

| package | for |
|---------|-----|
| onboard | `osk = { cmd = "onboard" }` on X11: word suggestions, themed from the tokens |
| wvkbd | `osk = { cmd = { "wvkbd-mobintl" } }` on Wayland, themed by flags (0.21 loops on somewm, #467) |
| iio-sensor-proxy | later: rotation (#468), tablet mode (#470) |
| xf86-input-wacom | later: stylus and touch mapping (#469) |

Neither external keyboard has been run against vimado on real hardware yet.

## DPI

vimado has no DPI knob: it reads the session's (`Xft.dpi`, else the X server's) and scales its px
metrics by `dpi / 96` ([docs/THEMES.md](docs/THEMES.md#dpi)). Set it for the whole session,
before awesome starts, so kitty and GTK follow too; prefer multiples of 24
(96/120/144/168/192):

```bash
echo 'Xft.dpi: 144' >> ~/.Xresources
```

xinit and most display managers merge that file. In `~/.xinitrc`, before `exec awesome`, add:

```bash
xrdb -merge ~/.Xresources
xrandr --dpi 144
```

Restart awesome after a live change.
