#!/usr/bin/env bash
# bin/test-xephyr.sh — launch this rice in a nested Xephyr X server for testing.
#
# Usage: bin/test-xephyr.sh [-d :N] [-r WxH] [-D DPI] [-m] [-s] [-w] [-c]
#   -d  nested display to use (default :5); must be free
#   -r  screen size (default 1280x800)
#   -D  screen DPI (default 96; prefer multiples of 24: 120, 144, 168, 192)
#   -m  multi-head: two WxH heads side by side (Xinerama, RandR off, so the
#       MCP dev tool fake_screen can add / remove screens; set_screen_size can't)
#   -s  start the session units (bin/vimado-session.sh): points the shared
#       systemd user manager at this display until awesome quits. Needs the
#       host session bus (the manager gets its address), so -s skips the
#       private bus below
#   -w  watch vimado/, rc.lua, theme.lua; restart the nested awesome 1s after the
#       last change (needs inotify-tools; skipped if the syntax check fails)
#   -c  print the manual smoke checklist
# Press Ctrl+Shift in the window first: Xephyr then takes the whole keyboard and
# mouse, else the keys your own window manager grabs go to it. Again releases.
# Your home stays as it is: the cache (launch counts, ex history, fontconfig's)
# is a throwaway, and vimado writes no kitty, GTK or Qt file when nested. fonts/
# is loaded through a private fontconfig, so an uninstalled checkout has them.
# The nested awesome runs on a private session bus (dbus-run-session, like
# spec/mcp/integration/run_*.sh): it can't take the host's
# org.freedesktop.Notifications, and awesome-client only reaches it. The address
# is printed at startup; VIMADO_XEPHYR_BUS=host forces the host bus.
# AWESOME (env): the awesome binary (default: awesome on PATH), e.g. a LuaJIT build.
# Requires: xorg-server-xephyr (Xephyr) + awesome + dbus-run-session; -w: inotify-tools.
set -euo pipefail
SRC="$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd -P)"
ARGS=("$@")
DISP=":5"
SESSION=0
WATCH=0
CHECKLIST=0
MULTI=0
AWESOME="${AWESOME:-awesome}"
RES=1280x800
DPI=96

while getopts "d:r:D:mswch" opt; do
  case "$opt" in
    d) DISP="$OPTARG" ;;
    r) RES="$OPTARG" ;;
    D) DPI="$OPTARG" ;;
    m) MULTI=1 ;;
    s) SESSION=1 ;;
    w) WATCH=1 ;;
    c) CHECKLIST=1 ;;
    *) sed -n '2,27p' "$0" | sed 's/^# \{0,1\}//'; exit 2 ;;
  esac
done

# -s hands DBUS_SESSION_BUS_ADDRESS to the shared systemd user manager
# (vimado-session.sh): a private bus would point the real session's units at a
# bus that dies with this script. So -s, and only -s, keeps the host bus.
if [[ "$SESSION" -eq 0 && "${VIMADO_XEPHYR_BUS:-}" != host && -z "${VIMADO_XEPHYR_PRIVATE_BUS:-}" ]]; then
  command -v dbus-run-session >/dev/null || {
    echo "install dbus (dbus-run-session) first" >&2
    exit 1
  }
  VIMADO_XEPHYR_PRIVATE_BUS=1 exec dbus-run-session -- "$0" "${ARGS[@]}"
fi

command -v Xephyr >/dev/null || { echo "install xorg-server-xephyr first"; exit 1; }
[[ "$WATCH" -eq 0 ]] || command -v inotifywait >/dev/null ||
  { echo "-w needs inotify-tools (pacman -Syu inotify-tools | apt install inotify-tools)" >&2; exit 1; }
# another nested session may own it; Xephyr would fail late and awesome would
# then attach to that session instead
[[ -e "/tmp/.X11-unix/X${DISP#:}" ]] && { echo "display $DISP is in use; pick another with -d" >&2; exit 1; }

echo "config syntax check..."
"$AWESOME" -k -c "$SRC/rc.lua"

# What vimado froze here (vimado/freezer.lua) stays stopped when the window is
# closed: awesome then dies without its exit signal. Thaw it, by the start time,
# so a reused pid is left alone; the programs then end with their display.
FROZEN="${XDG_RUNTIME_DIR:-/nonexistent}/vimado/frozen-${DISP##*:}"
thaw_left() {
  local pid start stat
  local -a f
  [[ -f "$FROZEN" ]] || return 0
  while read -r pid start; do
    stat="$(cat "/proc/$pid/stat" 2>/dev/null)" || continue
    read -ra f <<<"${stat##*) }"   # from the state on: the start time is the 20th
    [[ "${f[19]}" != "$start" ]] || kill -CONT "$pid" 2>/dev/null || true
  done <"$FROZEN"
  rm -f "$FROZEN"
}

# set before launching anything; INT/TERM too, since bash skips EXIT traps on
# untrapped signals and background jobs ignore Ctrl-C -> orphaned Xephyr.
XPID="" APID="" WPID="" SCRATCH=""
trap '[[ -z "$WPID" ]] || pkill -P "$WPID" 2>/dev/null || true; kill $WPID $APID $XPID 2>/dev/null || true; thaw_left; [[ -z "$SCRATCH" ]] || rm -rf "$SCRATCH"' EXIT
trap 'exit 130' INT TERM

[[ "$RES" =~ ^[0-9]+x[0-9]+$ ]] || { echo "bad -r '$RES'; want WxH" >&2; exit 2; }
[[ "$DPI" =~ ^[0-9]+$ ]] || { echo "bad -D '$DPI'; want an integer" >&2; exit 2; }

heads=(-screen "$RES")
# Xephyr's RandR reports one output whatever the heads, and awesome prefers
# RandR over Xinerama: turn it off so awesome sees each head as a screen
[[ "$MULTI" -eq 0 ]] || heads=(-extension RANDR -screen "$RES" -screen "$RES" +xinerama)
echo "starting Xephyr on $DISP (${heads[*]} @ $DPI dpi)..."
# -dpi: Xephyr reports 75 otherwise, and awesome scales every font by it
Xephyr "$DISP" -ac -dpi "$DPI" "${heads[@]}" >/dev/null 2>&1 &
XPID=$!
sleep 1
# cd first: package.path tries ./?.lua before ~/.config/awesome, so this makes
# require("vimado.*") load the repo's modules instead of an installed copy.
# A fresh session starts from config.lua alone: vimado_restart's overlay (MCP dev
# tier) is for restarts within the session that wrote it.
overlay_id=${DISP##*:}
rm -f "${XDG_RUNTIME_DIR:-/nonexistent}/vimado/overlay-${overlay_id//[^[:alnum:]._-]/_}.json"
SCRATCH="$(mktemp -d)"
xml() { sed 's/&/\&amp;/g; s/</\&lt;/g' <<<"$1"; }
cat >"$SCRATCH/fonts.conf" <<EOF
<?xml version="1.0"?>
<!DOCTYPE fontconfig SYSTEM "fonts.dtd">
<fontconfig>
  <include ignore_missing="yes">$(xml "${FONTCONFIG_FILE:-/etc/fonts/fonts.conf}")</include>
  <dir>$(xml "$SRC/fonts")</dir>
</fontconfig>
EOF
# VIMADO_NESTED=1: a throwaway session, so MCP may serve the dev tier if allowed.
# VIMADO_XEPHYR_HOST: where Xephyr's window is, for the tutor (vimado/tutorrun.lua).
HOST_DISPLAY="${DISPLAY:-}"
(cd "$SRC" && VIMADO_XEPHYR_HOST="$HOST_DISPLAY" DISPLAY="$DISP" VIMADO_SESSION="$SESSION" VIMADO_NESTED=1 \
  XDG_CACHE_HOME="$SCRATCH/cache" FONTCONFIG_FILE="$SCRATCH/fonts.conf" exec "$AWESOME" -c "$SRC/rc.lua") &
APID=$!

# Restart = SIGHUP to our own awesome PID (documented in the awesome FAQ). Not
# awesome-client: with -s (host bus) the real session owns org.awesomewm.awful,
# so it could restart the wrong instance.
watch_restart() {
  local _
  while read -r _; do
    # debounce: wait until 1s passes without further events
    while read -r -t 1 _; do :; done
    # a broken config would drop the nested awesome to its default rc;
    # awesome -k parses rc.lua only, make syntax covers every module
    if ! make -s -C "$SRC" syntax >/dev/null 2>&1; then
      echo "watch: syntax check failed, not restarting" >&2
      continue
    fi
    echo "watch: change detected, restarting awesome ($APID)"
    kill -HUP "$APID" 2>/dev/null || return 0
  done < <(cd "$SRC" && exec inotifywait -m -r -q -e close_write,moved_to,create,delete \
    --exclude '(\.sw[a-z]$|~$|/\.#|/[0-9]+$)' --format x vimado rc.lua theme.lua)
}
if [[ "$WATCH" -eq 1 ]]; then
  watch_restart &
  WPID=$!
fi

if [[ -n "${VIMADO_XEPHYR_PRIVATE_BUS:-}" ]]; then
  echo "session bus (private): $DBUS_SESSION_BUS_ADDRESS"
  echo "  DBUS_SESSION_BUS_ADDRESS='$DBUS_SESSION_BUS_ADDRESS' awesome-client 'return 1'"
else
  echo "session bus: HOST ($DBUS_SESSION_BUS_ADDRESS); awesome-client here reaches the real awesome"
fi
cat <<EOF

vimado runs in the Xephyr window. Press Ctrl+Shift in it first, so it gets every key;
until then your own window manager takes the ones it grabs. Ctrl+Shift again releases.
Close the window or Ctrl-C here to stop.
EOF
[[ "$CHECKLIST" -eq 0 ]] || cat <<EOF

Manual smoke checklist:
  [ ] the top bar renders (launcher, line, layout glyph, tasks, clock); one line, so no gutter yet
  [ ] an empty line shows the hint (manga: SHIIN)
  [ ] mod+enter opens the terminal; tiling places it
  [ ] mod+o opens an app on a new line below; the gutter shows, windows reflow
  [ ] mod+j / mod+k switch lines -> accent + wallpaper SFX color change
  [ ] mod+r opens the launcher: installed apps, typing ranks them, enter launches, esc closes
  [ ] mod+: opens the centred palette; typing filters, up/down + enter runs, esc closes
  [ ] mod+space cycles the layout; the bar's glyph updates
  [ ] left gutter: lines with their clients, cpu/mem/... show values or '--'
  [ ] mod+shift+z b hides it: the bar's minimap shows the lines instead; windows reflow
  [ ] mod+ctrl+2 / shift+click views a line alongside (both listed, tasks merged)
  [ ] -m: both heads have the bar; gt / gT focus the other head
  [ ] -m: t s moves the line to the other head and follows it; ^W T moves the client
  [ ] right-click desktop opens the desk menu; Esc / left-click close it
  [ ] desk menu "logout / shutdown" opens the power dialog; cancel / Esc close it
EOF
wait $APID
