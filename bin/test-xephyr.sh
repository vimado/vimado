#!/usr/bin/env bash
# bin/test-xephyr.sh — launch this rice in a nested Xephyr X server for testing.
# Requires: xorg-server-xephyr (Xephyr) + awesome.
set -euo pipefail
SRC="$(cd "$(dirname "$0")/.." && pwd)"
DISP=":5"

command -v Xephyr >/dev/null || { echo "install xorg-server-xephyr first"; exit 1; }

echo "config syntax check..."
awesome -k -c "$SRC/rc.lua"

echo "starting Xephyr on $DISP (1280x800)..."
Xephyr "$DISP" -ac -screen 1280x800 >/dev/null 2>&1 &
XPID=$!
sleep 1
DISPLAY="$DISP" awesome -c "$SRC/rc.lua" &
APID=$!

cat <<EOF

Xephyr running. Manual smoke checklist:
  [ ] top wibar renders (launcher ▣, numbered tags, layout glyph, clock)
  [ ] mod+2..mod+5 switches tags -> accent + wallpaper SFX color changes
  [ ] mod+r opens launcher (rofi if installed, else native menu)
  [ ] mod+enter opens the terminal; tiling places it
  [ ] mod+space cycles layout; glyph updates in wibar + taskbar
  [ ] cpu/mem/vol widgets show values or '--'
  [ ] bottom taskbar shows tag/layout/focus + now-playing
  [ ] empty tag (mod+8) shows the SHIIN speech bubble
Close this window or Ctrl-C here to stop.
EOF
trap 'kill $APID $XPID 2>/dev/null || true' EXIT
wait $APID
