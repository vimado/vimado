---
status: accepted
amends: [10]
---

# 19. vimado serves org.freedesktop.ScreenSaver inside awesome

Date: 2026-12-05

## Status

Accepted. Decided on #146 (human approval relayed by the coordinator, 2026-12-05). An exception
to 0010 for one bus service; 0010 stands for external programs.

## Context

Nothing on vimado's session bus owned `org.freedesktop.ScreenSaver` (#40, spike S2), so the idle
lock (`power.idle`, #85), the DPMS blank (`power.blank`) and the idle suspend
(`power.suspend_after`, #141) fired mid-video. The survey on #146 (X11):

- **Chromium 158**, measured under Xvfb: with no owner it makes no D-Bus call and does not fall
  back to `XScreenSaverSuspend` (the X screensaver still activates). With an owner it calls
  `Inhibit("/usr/lib/chromium/chromium", "Video Wake Lock")`; killed, it never calls
  `UnInhibit`. Electron apps share its power-save blocker; SDL2 tries D-Bus first.
- **Firefox, mpv, VLC**, from their source (not run): Firefox falls back to
  `XScreenSaverSuspend`, mpv uses it directly (plus DPMS off), VLC falls back to
  `xdg-screensaver`, which on a generic desktop runs `xset s off` / `xset -dpms`. They worked
  already.

So the D-Bus interface is needed. Where to serve it:

- **A session daemon** (0010: a systemd user unit). No minimal ScreenSaver-only daemon is known in
  Arch's repos; desktop power managers (xfce4-power-manager) bring a whole policy of their own. A
  vimado script would need a runtime, would have to learn `power.idle` / `power.blank` to restore
  them (or snapshot `xset q`, as xdg-screensaver does), and would still need a way into
  `vimado/autosuspend.lua`.
- **Inside awesome**, with lgi's Gio (already used for the MCP socket, the reload monitors and
  file writes). awesome already owns `org.freedesktop.Notifications` in-process (naughty). The
  restore values and the suspend poller are right there. The cost: `awesome.restart()` execs, so
  the bus name and the Lua state go away on every `mod+ctrl+r`.

## Decision

vimado serves `org.freedesktop.ScreenSaver` inside awesome, not as a daemon.

- **`vimado/inhibit.lua`** (pure, busted): cookies (non-zero uint32, never a live one reused), each
  with the caller's unique bus name; `drop_sender` when that name vanishes; unknown cookies are
  ignored (as KDE does); JSON encode/decode tied to awesome's pid, like `vimado/docstate.lua`.
- **`vimado/screensaver.lua`** (runtime): registers `Inhibit`, `UnInhibit` and
  `SimulateUserActivity` (`xset s reset`) on `/org/freedesktop/ScreenSaver` and `/ScreenSaver`,
  subscribes to `NameOwnerChanged` to drop vanished callers, and owns the name with
  `DO_NOT_QUEUE` and no replace: another owner wins, with one warning. While any cookie is held
  the X screensaver and DPMS are off (`xset s off`, `xset -dpms` where the server has DPMS) and
  the `suspend_after` poller skips; on the last release vimado reapplies `power.idle` and
  `power.blank`. It also does that startup apply, which moved out of `vimado/init.lua`.
- **Across `mod+ctrl+r`**: on `exit` with `restarting`, the cookies go to
  `$XDG_RUNTIME_DIR/vimado/inhibit-<display>.json` (0600). The new Lua state reads it once, deletes
  it, drops callers no longer on the bus (`NameHasOwner`; unique names are never reused on a
  bus), re-owns the name and starts paused if any cookie remains.
- **No knob** (YAGNI): someone else owning the name is the opt-out.
- **Nested vimado** (`VIMADO_NESTED=1` or `VIMADO_SESSION=0`) owns the name only when its session bus
  is not the host's (`unix:path=$XDG_RUNTIME_DIR/bus`), i.e. under `dbus-run-session`; on the
  host's bus it would take the host's inhibitors and pause the wrong display.

## Consequences

- Chromium and Electron videos keep the screen awake, and the lock and suspend don't fire mid-video;
  the screensaver comes back when the video stops or the browser quits or crashes.
- A cookie lives as long as its caller's bus connection: a one-shot `busctl --user call ...
  Inhibit` is dropped as soon as busctl exits. Scripts need a caller that stays connected.
- Between the exec and the re-own (about a second), calls to the name fail; an `UnInhibit` lost in
  that gap leaves the cookie until its caller quits.
- `xdg-screensaver`'s own `xset s off` can be undone by vimado's restore if both overlap.
- If awesome crashes while inhibited, the screensaver stays off until the next vimado start applies
  `power.idle` again (the state file is refused by another pid).
- Not covered: the Flatpak portal (`org.freedesktop.portal.Inhibit`), which sandboxed browsers use;
  whether its backends reach this name was not checked. No bar indicator for an active inhibit yet.
- Not tested: the `xset -dpms` path (Xephyr and Xvfb have no DPMS), Firefox, mpv and VLC.
