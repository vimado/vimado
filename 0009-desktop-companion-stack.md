---
status: accepted
---

# 9. Desktop companion stack: GTK-first, Qt theming opt-in, no LXQt or power daemon

Date: 2026-11-24

## Status

Accepted. Closes #40. Arch only; Ubuntu is deferred (see Consequences).

## Context

vimado themes chrome only and leaves the rest to real apps. #40 listed the gaps that leaves: no polkit
agent, no file manager default, no Qt theming, no power policy beyond the lock. It asked which
LXQt parts to adopt as a companion stack, with seven open questions. By the time the plan
(`docs/plans` 2026-11-23-daily-desktop.md) was approved, `main` already had session daemons as
systemd user units (#87, ADR 0010), polkit-gnome in `vimado-polkit.service`, Print -> maim (#80),
idle lock (#85) and suspend (#86).

Two spikes in Xephyr (`bin/test-xephyr.sh`, `VIMADO_SESSION=0`, helpers started by hand) settled
the rest:

- **S1, toolkit and Qt theming** ([#40 comment 5116][s1]). Arch: qt6-base 6.12.0, lxqt-qtplugin,
  lxqt-policykit and pcmanfm-qt 2.5.0, qt6ct 0.11, polkit-gnome 0.105, thunar from `extra`.
  Theme files from a scratch generator over `vimado/tokens.lua` (manga-kami, manga-yoru).
- **S2, power daemons** ([#40 comment 5216][s2]). lxqt-powermanagement 2.5.0,
  xfce4-power-manager 4.20.1, systemd 262, xss-lock 0.4.0. logind.conf untouched, nothing
  suspended.
- **S3, GTK live repaint** ([#41 comment 5114][s3]): the two-slot theme flip via xsettingsd.

GTK3 is a sunk cost: #41 themes GTK apps (Firefox, GIMP, file dialogs), and polkit-gnome on `main`
already needs it. So the real question was what each option adds *on top of GTK3*.

Package cost (`pacman -Sp --needed`, clean `archlinux:base`, synced 2026-11-23):

| Path | Packages | Download |
|---|---|---|
| `gtk3` alone (baseline) | 88 | 104.8 MiB |
| `qt6-base` alone (baseline) | 56 | 87.8 MiB |
| on top of gtk3: **polkit-gnome, thunar, xsettingsd** | 16 | 4.0 MiB |
| on top of gtk3: qt6ct | 25 | 20.1 MiB |
| on top of gtk3: lxqt-qtplugin, lxqt-policykit, pcmanfm-qt | 38 | 23.1 MiB |
| qt6ct when Qt6 is already installed | 1 | 0.2 MiB |

Power daemons, over the GTK-first set plus xss-lock and i3lock (`pactree -s -u` closure minus the
GTK-first closure, sizes from `pacman -Si`): lxqt-powermanagement 53 packages / 144.1 MiB (Qt6,
KIdleTime, Solid, udisks2, liblxqt, upower, and `lxqt-globalkeys` as a hard dependency);
xfce4-power-manager 7 / 11.3 MiB (6 / 7.8 MiB of it upower and its libimobiledevice chain).

## Decision

**GTK-first companion stack.** The session's helpers are GTK apps, themed by #41's generated CSS:

- **Polkit agent: polkit-gnome**, as already run by `vimado-polkit.service`. `pkexec true` prompted
  with both polkit-gnome and lxqt-policykit, and both dialogs were themed (paper, buttons, entry).
  Swapping gains nothing, so #139 is closed. The remaining gap (polkit-gnome's focus ring stays
  Adwaita blue) is a #41 selector rule.
- **File manager: thunar** (#138), as a plain app, never a desktop. Themed by the same GTK CSS, it
  follows the ink through #41's theme flip. RSS 48 MiB on a 7-entry dir, against 64 MiB for
  pcmanfm-qt.
- **Settings daemon: xsettingsd** (#41): 1 package, 0.03 MiB. It pushes `Net/ThemeName`, fonts,
  icon and cursor theme to GTK; it is not a second writer of vimado's files.

**Qt theming is opt-in, via qt6ct** (#137). vimado doesn't pull Qt6 in. Users with Qt apps turn on a
knob; vimado then writes a qt6ct colour scheme and `qt6ct.conf`, and `QT_QPA_PLATFORMTHEME=qt6ct`
has to be in the session env (#136). Rejected, from S1:

- **lxqt-qtplugin.** Its `lxqt.conf` `[Palette]` has 8 keys (`window`, `window_text`,
  `highlight`, `highlighted_text`, `link`, `link_visited`, `tooltip_base`, `tooltip_text`; read
  from `libqtlxqt.so` 2.5.0). Qt derives Base, Button and AlternateBase from `window_color`, so
  under manga-yoru item views render `#000000`, and no key fixes that. It live-reloads better
  (repaint within 1.5 s, against qt6ct's ~3 s debounce), but that doesn't outweigh wrong colours
  and the LXQt libs. qt6ct takes all 21 QPalette roles per colour group and themes any Qt6 app.
- **`QT_QPA_PLATFORMTHEME=gtk3`.** No package, but only the selection colour follows the GTK CSS;
  window and views stay Adwaita (`#faf9f8` light, `#323232` dark).

**No LXQt companion.** Every LXQt part pulls the same Qt6 + liblxqt base: 38 packages / 23.1 MiB
over GTK3 for the trio, paid by every user even with no Qt app installed, for no gain over the
GTK trio.

**No lxqt-session** (#40 Q5, ruled out without a spike). Running it with
`window_manager=awesome` would own WM launch, autostart, `lxqt-leave` and global keys, which
conflict with ADR 0010's units, `vimado/power.lua` and awesome's keygrabber; it sets
`XDG_CURRENT_DESKTOP=LXQt`; and it doesn't carry over to a Wayland vimado (#40 comment 2294).

**No power daemon** (#40 Q6). logind + `vimado-xss-lock.service` + `config.power` cover it, and #141
fills the gaps. Rejected, from S2:

- **lxqt-powermanagement.** It doesn't start on an X server without DPMS (an unguarded
  `xcb_dpms_get_timeouts`, then `_XIOError` in KIdleTime, then a hang in exit still holding its
  D-Bus name). With a spike-only shim it runs without `lxqt-globalkeysd`, but then its
  power/suspend keys are inert. It takes inhibitors for the power, suspend and hibernate keys but
  **not** `handle-lid-switch`, so a lid action set in it would run alongside logind's. 144.1 MiB.
- **xfce4-power-manager.** It works: its tray icon docks in the wibar systray via XEmbed, and it
  takes the lid from logind by inhibitor instead of fighting it. Skipped anyway, because
  everything it adds (idle suspend, DPMS timeouts, critical action, battery toasts, lock on
  suspend) overlaps vimado (#84, #85) or #141, from a second config store (xfconf) to keep coherent
  with `config.power`. A valid user opt-in, not a vimado dependency.

What logind covers, measured on this session (Arch defaults, via busctl): power, suspend and
hibernate keys, and the lid (`HandleLidSwitch=suspend`, `LidSwitchIgnoreInhibited=yes`). vimado
binds no XF86Power*/Sleep keys. `IdleAction` is system-wide (root) and only gets an idle hint
while xss-lock runs: without it a graphical session stays `IdleHint=no`.

The gaps left for #141: DPMS blank (`xset dpms`, guarded on `xset q`, because on a server without
DPMS `xset dpms` prints usage and exits 0), suspend after idle, a critical-battery action, and
lid docs. Also found: nothing owns `org.freedesktop.ScreenSaver` on the session bus, so video
inhibits go nowhere.

**Scope** (#40 Q7). Generating a toolkit's colour theme for real apps (GTK CSS, a qt6ct scheme)
is chrome, by the same reading as #38 (kitty): a colour theme is theming, not app content.
Recommending an app (thunar) is a package hint in install.sh and a `file_manager` knob, not vimado
code that drives the app.

**Arch only for now** (#40 Q1, maintainer, 2026-11-23). noble ships LXQt 1.4 on Qt5 and GTK 4.14;
none of the Ubuntu side was tested.

## Consequences

- Default footprint over GTK3: 16 packages / 4.0 MiB. Qt6 enters only with a user's Qt app; then
  qt6ct is 1 package / 0.2 MiB (25 / 20.1 MiB if Qt6 isn't there yet).
- Theming work is #41 (GTK, required) and #137 (Qt, opt-in). Qt windows follow a tag switch
  about 3 s late (qt6ct's debounce); the generator writes the scheme first, then `qt6ct.conf`,
  each atomically, because qt6ct watches its config dir, not the scheme file.
- New session daemons from this ADR (xsettingsd) start as user units under ADR 0010. thunar and
  qt6ct are not daemons.
- The env half (`QT_QPA_PLATFORMTHEME`, `SSH_ASKPASS`) is #136; the package table is #142.
- Out of scope, flagged: keyring/secret service, portal file chooser
  (`xdg-desktop-portal-*`), clipboard manager, Wayland.
- **Not confirmed:**
  - Ubuntu (noble, resolute): package names, Qt5-only qtplugin on noble, GTK 4.14. Deferred with
    Q1; #142 marks the Ubuntu names unverified.
  - Real DPMS blanking, lid close and battery levels: the test machine has no DPMS-capable X server
    (Xephyr, Xvfb and xpra all lack the extension), no lid and no battery.
  - lxqt-powermanagement on real Xorg without the shim, and its tray icon (needs a battery).
  - xfce4-power-manager's inhibitors on a seat0 session (refused here: no seat).
  - `IdleAction` actually suspending: not exercised.
  - Whether an LXQt theme QSS could fix qtplugin's derived Base: not tried, qt6ct makes it moot.
  - Polkit dialogs under manga-yoru (both were checked on kami only); screengrab (maim stays,
    #140).

[s1]: old-40
[s2]: old-40
[s3]: old-41
