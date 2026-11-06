#!/usr/bin/env bash
# spec/mcp/integration/run_dev.sh — the dev tier in a nested session: Xephyr
# on the xvfb display (Xvfb can't change its own screen size), awesome with
# VIMADO_NESTED=1. make test-integration-mcp runs it after run_tiers.sh.
set -euo pipefail

[[ -z ${VIMADO_TEST_BUS:-} ]] && VIMADO_TEST_BUS=1 exec dbus-run-session -- "$0" "$@"

command -v Xephyr >/dev/null || {
  echo "ERROR: Xephyr not found (xorg-server-xephyr)"
  exit 1
}

# -displayfd: Xephyr picks a free display and writes its number there
dfile=$(mktemp)
Xephyr -ac -dpi 96 -screen 1280x800 -displayfd 3 3>"$dfile" >/dev/null 2>&1 &
xephyr_pid=$!
trap 'kill "$xephyr_pid" 2>/dev/null || true; rm -f "$dfile"' EXIT
for _ in $(seq 50); do
  [[ -s $dfile ]] && break
  sleep 0.1
done
[[ -s $dfile ]] || {
  echo "FAIL Xephyr never started"
  exit 1
}
DISPLAY=:$(tr -d '\n' <"$dfile")
export DISPLAY VIMADO_NESTED=1
rm -f "$dfile"

# shellcheck source=spec/mcp/integration/lib.sh
source "$(dirname "$0")/lib.sh"
# lib.sh's trap replaces ours: hand Xephyr to its cleanup
pids+=("$xephyr_pid")
# nahui: the other skin's bar has its own polling cell
start_vimado 'return { theme = "nahui-midnight", mcp = { allow = { "read", "dev" } } }'

dev_session() {
  req 2 tools/list
  call 3 set_screen_size '{"width":1024,"height":768}'
  sleep 1
  call 4 list_screens
  call 5 set_screen_size '{"width":1000,"height":700}'
  call 6 set_screen_size '{"width":480,"height":640}'
  sleep 1
  call 7 list_screens
  call 8 vimado_widgets_state
  call 9 vimado_widget_tree '{"bar":"wibar"}'
}
session dev_session "$tmp/dev.jsonl"

size() { text "$1" | jq -c '[.screens[0].geometry.width, .screens[0].geometry.height]'; }

check "tools/list: set_screen_size offered when nested" grep -q '"name":"set_screen_size"' <(r 2)
eq "set_screen_size: 1024x768" "$(text 3 | jq -c '[.width, .height]')" '[1024,768]'
eq "list_screens: awesome sees 1024x768" "$(size 4)" '[1024,768]'
eq "set_screen_size: unlisted mode refused" "$(text 5)" \
  "xrandr -s 1000x700 failed: Size 1000x700 not found in available modes"
eq "list_screens: portrait 480x640" "$(size 7)" '[480,640]'
eq "vimado_widgets_state: the nahui wibar's sys cell" \
  "$(text 8 | jq -c '[.watchers[] | select(.bar == "wibar") | [.name, .runs > 0, .screen, .error]]')" '[["sys",true,1,null]]'
eq "vimado_widget_tree: the nahui wibar" "$(text 9 | jq -c '[.bar, .nodes > 10, .truncated]')" '["wibar",true,false]'
check "no dev warning when nested" quiet "dev tools off"
check "awesome still alive" alive

finish
