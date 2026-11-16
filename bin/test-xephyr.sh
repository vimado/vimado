#!/usr/bin/env bash
# bin/test-xephyr.sh — launch this rice in a nested Xephyr X server for testing.
#
# Usage: bin/test-xephyr.sh [-d :N] [-r WxH] [-D DPI] [-s]
#   -d  nested display to use (default :5); must be free
#   -r  screen size (default 1280x800)
#   -D  screen DPI (default 96; prefer multiples of 24: 120, 144, 168, 192)
#   -s  start the session units (bin/vimado-session.sh): points the shared
#       systemd user manager at this display until awesome quits
# Requires: xorg-server-xephyr (Xephyr) + awesome.
set -euo pipefail
SRC="$(cd "$(dirname "$0")/.." && pwd)"
DISP=":5"
SESSION=0
RES=1280x800
DPI=96

while getopts "d:r:D:sh" opt; do
  case "$opt" in
    d) DISP="$OPTARG" ;;
    r) RES="$OPTARG" ;;
    D) DPI="$OPTARG" ;;
    s) SESSION=1 ;;
    *) sed -n '2,10p' "$0" | sed 's/^# \{0,1\}//'; exit 2 ;;
  esac
done

command -v Xephyr >/dev/null || { echo "install xorg-server-xephyr first"; exit 1; }
# another nested session may own it; Xephyr would fail late and awesome would
# then attach to that session instead
[[ -e "/tmp/.X11-unix/X${DISP#:}" ]] && { echo "display $DISP is in use; pick another with -d" >&2; exit 1; }

echo "config syntax check..."
awesome -k -c "$SRC/rc.lua"

# set before launching anything; INT/TERM too, since bash skips EXIT traps on
# untrapped signals and background jobs ignore Ctrl-C -> orphaned Xephyr.
XPID="" APID=""
trap 'kill $APID $XPID 2>/dev/null || true' EXIT
trap 'exit 130' INT TERM

[[ "$RES" =~ ^[0-9]+x[0-9]+$ ]] || { echo "bad -r '$RES'; want WxH" >&2; exit 2; }
[[ "$DPI" =~ ^[0-9]+$ ]] || { echo "bad -D '$DPI'; want an integer" >&2; exit 2; }

echo "starting Xephyr on $DISP ($RES @ $DPI dpi)..."
# -dpi: Xephyr reports 75 otherwise, and awesome scales every font by it
Xephyr "$DISP" -ac -dpi "$DPI" -screen "$RES" >/dev/null 2>&1 &
XPID=$!
sleep 1
# cd first: package.path tries ./?.lua before ~/.config/awesome, so this makes
# require("vimado.*") load the repo's modules instead of an installed copy.
# A fresh session starts from config.lua alone: vimado_restart's overlay (MCP dev
# tier) is for restarts within the session that wrote it.
overlay_id=${DISP##*:}
rm -f "${XDG_RUNTIME_DIR:-/nonexistent}/vimado/overlay-${overlay_id//[^[:alnum:]._-]/_}.json"
# VIMADO_NESTED=1: a throwaway session, so MCP may serve the dev tier if allowed.
(cd "$SRC" && DISPLAY="$DISP" VIMADO_SESSION="$SESSION" VIMADO_NESTED=1 exec awesome -c "$SRC/rc.lua") &
APID=$!

cat <<EOF

Xephyr running. Manual smoke checklist:
  [ ] top wibar renders (launcher ▣, aux toggle, viewed tags, layout glyph, tasklist, clock)
  [ ] mod+2..mod+5 switches tags -> accent + wallpaper SFX color changes
  [ ] mod+r opens launcher (rofi if installed, else native menu)
  [ ] mod+p opens the centred palette; typing filters, up/down + enter runs, esc closes
  [ ] mod+enter opens the terminal; tiling places it
  [ ] mod+space cycles layout; glyph updates in wibar
  [ ] cpu/mem/vol widgets show values or '--'
  [ ] left aux bar: tags, cpu/mem/gpu/net/vol, rotated now-playing + progress
  [ ] mod+b hides it; top taglist then shows all 9 tags; windows reflow
  [ ] mod+ctrl+3 / shift+click views a tag alongside (both listed, tasks merged)
  [ ] empty tag (mod+8) shows the SHIIN speech bubble
  [ ] right-click desktop opens the desk menu; Esc / left-click close it
  [ ] desk menu "logout / shutdown" opens the power dialog; cancel / Esc close it
Close this window or Ctrl-C here to stop.
EOF
wait $APID
