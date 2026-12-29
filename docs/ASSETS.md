# Assets

How every font and asset the vimado design system names reaches the user: **shipped** (in this
repo, with its licence text), **package** (Arch / Ubuntu names) or **not needed**.
Spec: `type.families` in `tokens.json` on `docs/vimado-design`. `make check-assets` fails when a
family there (first name only) is neither shipped nor a row in the font table below.

`make install` puts the shipped faces in `share/fonts/vimado` under its `PREFIX`. vimado's own packages ship them all; one
that takes some from the distro leaves those out: `WITHOUT_FONTS="Inter JetBrainsMono"`, the two whose packages have
the same version.
`install.sh` copies them to `~/.local/share/fonts/vimado` and prints the missing programs
for the rest. Font package names for Ubuntu 24.04 (noble) and 26.04 (resolute) were checked against Launchpad.

## Fonts

All files are unmodified upstream binaries. None of the OFL texts declares a Reserved Font Name, so a subset or
converted copy may keep the family's name; it stays under the OFL, with its licence text. Inter is a trademark of rsms.

| Family | Token | How | Files, version, licence | Arch | Ubuntu |
|--------|-------|-----|-------------------------|------|--------|
| Inter Tight | `display`, `ui` | shipped | `fonts/InterTight-{Regular,Medium,SemiBold,Bold}.ttf`, v3.004; OFL 1.1, no RFN (`InterTight-OFL.txt`, `-AUTHORS.txt`, `-CONTRIBUTORS.txt`) | none | none |
| Inter | `text` | shipped | `fonts/Inter-Regular.ttf`, v4.1; OFL 1.1, no RFN (`Inter-OFL.txt`) | `inter-font` | `fonts-inter` |
| JetBrains Mono | `mono` | shipped | `fonts/JetBrainsMono-{Regular,Medium,Bold}.ttf`, v2.304; OFL 1.1, no RFN (`JetBrainsMono-OFL.txt`, `-AUTHORS.txt`) | `ttf-jetbrains-mono` | `fonts-jetbrains-mono` |
| Iosevka Charon | `manga-mono` | shipped | `fonts/IosevkaCharon-Bold.ttf`, v34.100; OFL 1.1 (`IosevkaCharon-LICENSE.md`) | none (`ttc-iosevka` is a different family) | none |
| Iosevka Charon Mono | kitty in manga (not a token: kitty takes monospace faces only, #42) | shipped | `fonts/IosevkaCharonMono-{Regular,Bold}.ttf`, v34.100 (google/fonts `ofl/iosevkacharonmono`); OFL 1.1 (`IosevkaCharonMono-OFL.txt`) | none | none |
| Darumadrop One | `title` | shipped | `fonts/darumadrop-one-v14-latin-regular.ttf` (+ woff2); OFL 1.1 (`DarumadropOne-OFL.txt`) | none | none |
| Permanent Marker | `sfx` | shipped | `fonts/PermanentMarker-Regular.ttf`; **Apache 2.0**, not OFL (`PermanentMarker-LICENSE.txt`) | none | none |
| Caveat Brush | `hand` | shipped | `fonts/CaveatBrush-Regular.ttf`; OFL 1.1 (`CaveatBrush-OFL.txt`) | none | none |
| Yusei Magic | `jp` | shipped | `fonts/yusei-magic-v16-japanese_latin-regular.ttf` (+ woff2); OFL 1.1 (`YuseiMagic-OFL.txt`) | none | `fonts-yusei-magic` (older build; the shipped one is used) |

### Provenance of the vendored nahui fonts

| File | Source (pinned) | sha256 |
|------|-----------------|--------|
| `Inter-Regular.ttf` | `extras/ttf/` of rsms/inter release v4.1 (`Inter-4.1.zip`, sha256 `9883fdd4a49d4fb66bd8177ba6625ef9a64aa45899767dde3d36aa425756b11e`) | `40d692fce188e4471e2b3cba937be967878f631ad3ebbbdcd587687c7ebe0c82` |
| `JetBrainsMono-Regular.ttf` | `fonts/ttf/` of JetBrains/JetBrainsMono release v2.304 (`JetBrainsMono-2.304.zip`, sha256 `6f6376c6ed2960ea8a963cd7387ec9d76e3f629125bc33d1fdcd7eb7012f7bbf`) | `a0bf60ef0f83c5ed4d7a75d45838548b1f6873372dfac88f71804491898d138f` |
| `JetBrainsMono-Medium.ttf` | same | `31c92d01a8a08528b718a43addf0ad3df0af2ca4b7b3290a452f70f358e14d3d` |
| `JetBrainsMono-Bold.ttf` | same | `5590990c82e097397517f275f430af4546e1c45cff408bde4255dad142479dcb` |
| `InterTight-Regular.ttf` | googlefonts/inter-gf-tight `fonts/ttf/` at commit `c194f94c60b569b47876811321f5ef1f0c2614a2` | `d85c374020716713e4ff2ff223d602919a1bb38f940205ea75b404859f0313a3` |
| `InterTight-Medium.ttf` | same | `a930b0f99037dfacab9f1f071b3bdd61dd940f9e87a0a3f3a21345b41c8c72df` |
| `InterTight-SemiBold.ttf` | same | `975a7f22d6e9a45a7989e6d3cbec6ff5b3089cc2272099ac95638b36d4fc948a` |
| `InterTight-Bold.ttf` | same | `54b8da2868f28324213e89607255c90e1ff8f2ff156b658ed8cf347f39b23843` |

Inter Tight (the repo formerly rsms/inter-tight) has one release, `20220701-1`, which ships only
the variable font. The static TTFs exist only in the repo tree, so they are pinned by commit
(the last one, 2022-12-08). Weights are the ones the nahui tokens use: Inter Tight 400/500/600/700,
Inter 400, JetBrains Mono 400/500/700 (500: gutter, zen strip; 700: pointer pills, mark letter). No italics, no variable fonts.

Licence texts are the upstream files, byte for byte, renamed only to sit next to their font.
`Inter-OFL.txt` is upstream's `LICENSE.txt`; `IosevkaCharon-LICENSE.md` is be5invis/Iosevka
`LICENSE.md` at v34.1.0, and the Darumadrop One / Yusei Magic texts are google/fonts
`ofl/<family>/OFL.txt`. Each matches the OFL 1.1 statement embedded in the font's own name table.

## Other assets

| Asset | Used by the WM | How |
|-------|----------------|-----|
| wallpaper-midnight, wallpaper-paper (nahui wallpapers) | yes | shipped as `wallpapers/nahui-midnight.svg`, `wallpapers/nahui-paper.svg` (named by theme id); byte-identical to the design snapshot |
| manga-city (wallpaper) | yes | shipped as `wallpapers/city.svg`; byte-identical to the design snapshot |
| cat-warrior (wallpaper) | yes | `wallpapers/cat-warrior.svg`; drawn for vimado in code by its AI agent, vimi ([credits](CREDITS.md)), and replaces the design snapshot's manga-cat-warrior. Its lettering is paths: no font |
| nahui-aero, nahui-vaporwave (nahui wallpapers) | yes | shipped as `wallpapers/nahui-aero.svg`, `wallpapers/nahui-vaporwave.svg`; drawn for vimado from the Cool Chess design system |
| nahui's line pictograms (`vimado/lineicons.lua`) | yes | path data; several are [Lucide](CREDITS.md)'s, licence text in `docs/licenses/Lucide-LICENSE.txt` |
| `assets/Icons/*.svg`, `assets/Logos/*.svg` | no (nothing in `vimado/` references them) | not needed |

## Programs

The desktop stack, one row per program; `install.sh` keeps the same rows in its `STACK` table and
prints the ones not found (print only: a missing program, core or not, never fails the install). **core**: the default keys and the enabled session units use it.
**optional**: vimado degrades gracefully without it. The Ubuntu names were checked against
the package lists of 24.04 (noble) and 26.04 (resolute), and apt installs the core ones with vimado's `.deb`. The
packages have these programs as dependencies too: core is *recommended* in the `.deb`, everything else *suggested*, and
all are optional on Arch (`packaging/`, checked by `spec/packaging_spec.lua`). What was run on Ubuntu: the `.deb` in
containers and `make check`, on both releases, and the [trial](../README.md#try-it-first), on 24.04. The programs
themselves were tried only on Arch.

| Command | Role | Arch | Ubuntu | Tier |
|---------|------|------|---------------------|------|
| kitty | terminal | `kitty` | `kitty` | core |
| nvim | editor (`editor`) | `neovim` | `neovim` | core |
| less | vimado's docs (`Zh`), unless `$PAGER` or `docs.viewer` names another | `less` | `less` | core |
| pamixer | volume widget; amixer without it | `pamixer` | `pamixer` | core |
| brightnessctl | brightness keys | `brightnessctl` | `brightnessctl` | core |
| thunar | file manager (`file_manager`) | `thunar` | `thunar` | core |
| maim | Print keys: screenshots | `maim` | `maim` | core |
| xclip | Print keys: copy the shot | `xclip` | `xclip` | core |
| xss-lock | lock button, lock on suspend (`vimado-xss-lock.service`) | `xss-lock` | `xss-lock` | core |
| i3lock | screen locker | `i3lock` | `i3lock` | core |
| xset | idle lock and screen blanking on X11 | `xorg-xset` | `x11-xserver-utils` | core |
| swaylock | screen locker on somewm (Wayland) | `swaylock` | `swaylock` | core on somewm |
| wl-clipboard | Print keys on somewm: copy the shot | `wl-clipboard` | `wl-clipboard` | core on somewm |
| swayidle | idle lock, blank and suspend on somewm | `swayidle` | `swayidle` | core on somewm |
| wlr-randr | arrange screens on somewm | `wlr-randr` | `wlr-randr` | optional |
| xsettingsd | GTK apps follow the tag ink live (`vimado-xsettingsd.service`) | `xsettingsd` | `xsettingsd` | core |
| polkit-gnome | polkit agent, pkexec prompts (`vimado-polkit.service`); found by path, not on `PATH` | `polkit-gnome` | `policykit-1-gnome` | core |
| udiskie | automount removable media (`vimado-udiskie.service`) | `udiskie` | `udiskie` | core |
| playerctl | now-playing | `playerctl` | `playerctl` | optional |
| mpc | now-playing | `mpc` | `mpc` | optional |
| picom | compositing (`vimado-picom.service`, opt-in) | `picom` | `picom` | optional |
| nm-applet | network tray applet (`vimado-nm-applet.service`, opt-in) | `network-manager-applet` | `network-manager-gnome` | optional |
| startx | start awesome from a tty (`~/.xinitrc`, [session env](../INSTALL.md#session-env)) | `xorg-xinit` | `xinit` | optional |
| ssh-askpass | `SSH_ASKPASS` in `environment.d/90-vimado.conf`; found by path | `x11-ssh-askpass` | `ssh-askpass` | optional |
| qt6ct | Qt apps follow the theme and ink (opt-in: `qt = true`; [Qt](CUSTOMIZING.md#qt)) | `qt6ct` | `qt6ct` | optional |
| Xephyr | nested test sessions and `bin/vimado-tutor`: `bin/test-xephyr.sh` runs vimado in a nested window | `xorg-server-xephyr` | `xserver-xephyr` | optional |
| inotifywait | dev: `bin/test-xephyr.sh -w` restarts the nested awesome on edits | `inotify-tools` | `inotify-tools` | optional |
| nvidia-smi | gpu widget | `nvidia-utils` | `nvidia-utils-<driver version>` | optional |

The Inter font is shipped (see Fonts), so it has no row here.

## Session daemons

The programs above that run for the whole session start as systemd user units
(`systemd/user/`), not from `rc.lua` (#40). Every service is `WantedBy=graphical-session.target`
and has `ConditionPathExists=` on its program, so a missing package skips the unit instead of
failing it. `make install` starts the ones marked "yes" with `vimado-session.target` instead, for every user and
under vimado only.

| Unit | Runs | Enabled by `install.sh` |
|------|------|-------------------------|
| `vimado-session.target` | binds `graphical-session.target` while vimado runs | started by vimado, not enabled |
| `vimado-autostart.target` | your XDG autostart entries, on the session's first start ([INSTALL.md](../INSTALL.md#autostart)) | started by vimado, not enabled |
| `vimado-polkit.service` | polkit-gnome authentication agent | yes |
| `vimado-xss-lock.service` | `xss-lock --transfer-sleep-lock -- i3lock`, coloured from the theme | yes |
| `vimado-udiskie.service` | `udiskie --notify` | yes |
| `vimado-xsettingsd.service` | `xsettingsd -c $XDG_RUNTIME_DIR/vimado/xsettingsd.conf`: GTK theme slot + font, reloaded on each ink change ([GTK](CUSTOMIZING.md#gtk)) | yes |
| `vimado-picom.service` | `picom` | no |
| `vimado-nm-applet.service` | `nm-applet` | no |

- **Session plumbing.** At startup (and on every reload) vimado runs `bin/vimado-session.sh start`:
  it imports `DISPLAY`, `XAUTHORITY`, `DBUS_SESSION_BUS_ADDRESS` and, when set, `SSH_ASKPASS` and
  `QT_QPA_PLATFORMTHEME` ([session env](../INSTALL.md#session-env)) into the user manager
  (`systemctl --user import-environment`, which works on any bus, plus
  `dbus-update-activation-environment --systemd` for D-Bus activation when it is installed),
  writes i3lock's colour (the theme's surface-0) and xss-lock's `--session=$XDG_SESSION_ID` (a service is in no logind session) to `$XDG_RUNTIME_DIR/vimado/session.env` and
  starts `vimado-session.target`, and on the first start also `vimado-autostart.target`. The manager's
  `XDG_CURRENT_DESKTOP` gets `vimado` appended (`awesome:vimado` when nothing set it, `somewm:vimado` on
  somewm), which autostart entries match on; awesome's own is left alone on X. Quitting awesome stops it, which stops the daemons. Without a
  systemd user manager the script does nothing. `VIMADO_SESSION=0` turns it off (nested test
  sessions set this, so they leave the real session's manager alone; `bin/test-xephyr.sh -s` opts in).
- **Enable/disable:** `systemctl --user enable --now vimado-picom.service`,
  `systemctl --user disable --now vimado-udiskie.service`. `install.sh --no-units` skips the units.
  `install.sh` leaves a `vimado-*` unit alone if it is a file or a link it did not make.
- **XDG twins.** picom, nm-applet and the polkit agent may also ship an autostart entry. `install.sh` links (`make install` copies)
  `systemd/user/xdg-twin.conf` as a drop-in on each (`app-picom@autostart.service.d/vimado.conf`), which skips
  the entry when `XDG_CURRENT_DESKTOP` names vimado: the `vimado-*` unit is the one that runs.
- **Lock.** The power menu's lock runs `loginctl lock-session`, and `vimado-xss-lock.service` is
  the listener that runs i3lock. Without it, set `power.lock` in `config.lua` to a locker command.
  The same listener locks after `power.idle` seconds (default 600, `0` = never), on the X
  screensaver vimado sets with `xset s`.
- **No logind session** (awesome without `XDG_SESSION_ID`, e.g. an xpra desktop under a lingering
  user unit, #88): logind refuses `lock-session`, and xss-lock 0.4 aborts whenever it locks, so
  `vimado-xss-lock.service` is skipped (`ExecCondition`) and the lock button runs
  `i3lock --color=<surface-0>` itself. There is no lock on suspend or idle, and the polkit agent
  fails too (it needs a session; creating one takes root, e.g. a system unit with `PAMName=`).
- **Notifications.** No unit owns `org.freedesktop.Notifications`: awesome's naughty does.
  udiskie and nm-applet only send to it. Don't add dunst or another daemon (#78).
  If one owns the name anyway, vimado logs a warning and shows a critical toast naming it: D-Bus
  starts dunst, mako or xfce4-notifyd from their service file on the first notification sent before
  awesome is up, or an XDG autostart entry does. Remove the autostart entry (or the daemon) and
  restart awesome; awesome queued for the name, so it also takes over once the other daemon exits.
- **X only.** `vimado-picom.service`, `vimado-xsettingsd.service`, `vimado-xss-lock.service` and
  `vimado-nm-applet.service` (an XEmbed tray icon) don't start on a Wayland session (somewm, which
  locks with swaylock: [THEMES.md](THEMES.md#somewm-wayland)); the polkit agent and udiskie run on
  either display. Starting vimado on somewm: [INSTALL.md](../INSTALL.md#somewm).
- **picom.** Opt-in (`vimado-picom.service`); whether vimado should start it by default is open (#40).
  It adds real transparency in the shadow corners and tear-free redraws; vimado needs neither.
  vimado draws its own hard shadows (toasts, OSD, command palette, layout switcher) and paints the
  corners itself, so picom's `shadow` or `blur` would double them. Its popups are plain wiboxes
  with no `WM_CLASS`, so match by window type (`notification`: toasts and OSD; `dialog`: palette
  and layout switcher; this also excludes real dialogs):

  ```
  shadow-exclude = [
    "window_type = 'notification'",
    "window_type = 'dialog'",
  ];
  blur-background-exclude = [
    "window_type = 'notification'",
    "window_type = 'dialog'",
  ];
  ```

  Or set `shadow = false;` and `blur-method = "none";` to turn both off globally.
