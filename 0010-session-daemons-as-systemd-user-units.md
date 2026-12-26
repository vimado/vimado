---
status: accepted
---

# 10. Session daemons are systemd user units

Date: 2026-11-24

## Status

Accepted. Records the decision made on #40 (Q4, [comment 2895][decision], 2026-10-28) and
implemented in #87. Companion daemons are chosen in 0009.

## Context

Some programs run for the whole session: the polkit agent, the screen-lock listener, the
automounter, optionally a compositor and nm-applet, and with 0009 xsettingsd. vimado is an
AwesomeWM config, not a session manager, and `mod+ctrl+r` re-runs the whole config, so anything
spawned from `rc.lua` either starts again on every reload or needs a guard.

Options weighed on #40 ([comment 2886][wiki], from the Arch Wiki):

- **XDG autostart via `dex`**, from an `awful.spawn.with_shell` snippet guarded by an `xrdb` flag
  so a reload doesn't relaunch. It honours `~/.config/autostart` and `/etc/xdg/autostart`. Cost:
  one Python package, and nothing restarts a daemon that dies.
- **A Lua autostart list** (`awful.spawn.once` or similar): no package, but the same reload guard,
  no supervision, and daemons tied to awesome's process lifetime in ways a restart blurs.
- **lxqt-session** as the session: ruled out in 0009.
- **systemd user units** bound to `graphical-session.target`: the wiki recommends them for daemons
  without a tray icon because they are monitored and restarted. They need the X env imported into
  the user manager.

## Decision

Session daemons run as systemd user units shipped in `systemd/user/`, not from the WM.

- **`vimado-session.target`** `BindsTo=graphical-session.target` (and wants
  `graphical-session-pre.target`). It is started by vimado, never enabled.
- **One service per daemon**, `PartOf=` and `After=graphical-session.target`,
  `WantedBy=graphical-session.target`, `Restart=on-failure`, `ConditionEnvironment=DISPLAY` and
  `ConditionPathExists=` on the program, so a missing package skips the unit instead of failing
  it. `NoNewPrivileges=yes` everywhere except polkit and xss-lock, which need setuid helpers
  (`polkit-agent-helper-1`, PAM's `unix_chkpwd`). On `main`: `vimado-polkit` (polkit-gnome),
  `vimado-xss-lock`, `vimado-udiskie` (enabled by install.sh), `vimado-picom`, `vimado-nm-applet`
  (opt-in).
- **`bin/vimado-session.sh start [rrggbb] | stop`**, spawned from `vimado/init.lua`. `start` imports
  `DISPLAY`, `XAUTHORITY` and `DBUS_SESSION_BUS_ADDRESS` into the user manager
  (`systemctl --user import-environment`, which works on any bus, plus
  `dbus-update-activation-environment --systemd` when installed, for D-Bus activation), writes
  `$XDG_RUNTIME_DIR/vimado/session.env` (0600: i3lock's colour from the theme, xss-lock's
  `--session=$XDG_SESSION_ID`, since a user service is in no logind session), and starts the
  target with `--no-block`. It runs on every reload, which is idempotent; a theme change restarts
  xss-lock. `stop` runs only on a real quit (awesome's `exit` signal with `restarting == false`):
  it stops the target and unsets `DISPLAY` and `XAUTHORITY` in the manager.
- **`VIMADO_SESSION=0`** makes the script a no-op (exit 0), as does a missing user manager. A nested
  vimado (Xephyr) shares the real session's user manager and must not point it at its display:
  `bin/test-xephyr.sh` (unless `-s`) and `bin/capture-ui.sh` set it.
- **install.sh** links the units like the kitty themes (a `vimado-*` file or link it didn't make is
  kept), enables the core three, and `--no-units` skips this.

**Companion daemons from 0009 start the same way.** xsettingsd joins as a `vimado-*.service` with
#41, under the same conditions. The ink flip's `SIGHUP` goes through the manager
(`systemctl --user kill -s HUP` or an `ExecReload=`), not a PID vimado tracks. thunar and qt6ct are
not daemons: thunar is an app the `file_manager` knob launches (#138); qt6ct is a platform plugin
each Qt app loads, which only needs `QT_QPA_PLATFORMTHEME` in the env (#136). No power daemon
(0009).

## Consequences

- Daemons are supervised and logged (`journalctl --user -u vimado-polkit`), restart on failure,
  survive `mod+ctrl+r`, and stop when awesome quits. Users turn them on and off with
  `systemctl --user enable|disable --now`, not by editing `config.lua`.
- vimado needs a systemd user manager for any of this. Without one install.sh prints a note, the
  script exits 0, and the daemons don't run; `power.lock` remains the fallback for locking.
- **No logind session** (e.g. an xpra desktop under a lingering user unit, #88): logind refuses
  `lock-session`, so `vimado-xss-lock` is skipped by `ExecCondition` and the lock button runs i3lock
  itself; there is no lock on idle or suspend, and the polkit agent fails too.
- The units only see the env vimado imports. Toolkit vars (`QT_QPA_PLATFORMTHEME`, `SSH_ASKPASS`)
  must reach both the manager and awesome's own env. #136 owns that: one
  `~/.config/environment.d/90-vimado.conf`, with `vimado-session.sh` extending `VARS`.
- **Open, owned by #136:** whether `environment.d` reaches awesome under xinit/startx. The
  expectation is that it doesn't (it feeds the user manager, not a process xinit starts), so
  install.sh prints an `.xinitrc` line that sources it before `exec awesome`. Not verified yet;
  #136's Xephyr check (`systemctl --user show-environment` and a kitty spawned from awesome) settles
  it.
- Not tested in #87: an actual udiskie mount (no removable media on garden) and multi-seat logins.

[decision]: old-40
[wiki]: old-40
