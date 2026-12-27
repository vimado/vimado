#!/usr/bin/env bash
# spec/mcp/integration/run_multihead.sh — multi-head in a nested session (#276):
# Xephyr with two Xinerama heads and RandR off (its RandR reports one output
# whatever the heads, and awesome prefers it), so awesome sees two screens and
# fake_screen's add / remove stick. Keys go by xdotool: the modal sequences run
# on a keygrabber send_keys can't reach. make test-integration-mcp runs it.
set -euo pipefail

# shellcheck source=spec/private_session.sh
source "$(dirname "$0")/../../private_session.sh"

command -v Xephyr >/dev/null || {
  echo "ERROR: Xephyr not found (xorg-server-xephyr)"
  exit 1
}

dfile=$(mktemp)
Xephyr -ac -dpi 96 -extension RANDR -screen 960x600 -screen 960x600 +xinerama \
  -displayfd 3 3>"$dfile" >/dev/null 2>&1 &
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
pids+=("$xephyr_pid")

# normal mode (mod+;), the keys, then back out
normal() {
  xdotool key --delay 150 super+semicolon "$@" Escape
  sleep 0.5
}
# the screen of the window of class $1 in list_windows reply $2
on() { text "$2" | jq -c "[.windows[] | select(.class == \"$1\") | .screen]"; }
# tag count per screen in list_tags reply $1
per_screen() { text "$1" | jq -c '[.tags | group_by(.screen)[] | length]'; }
geoms() { text "$1" | jq -c '[.screens[] | [.geometry.x, .geometry.width]]'; }
errors() { text "$1" | jq -c '[.lines[] | select(.level == "error")] | length'; }

# a user cell (#655) in every gutter: it stops with its screen
start_vimado 'return { gutter = true, mcp = { allow = { "read", "act", "dev" } },
  cells = { { name = "hello", command = { "echo", "hi" }, interval = 1 } },
  gutter_sections = { "taglist", "sys", "player", "hello" } }'

heads_session() {
  call 2 list_screens
  call 3 list_tags
  call 4 vimado_widget_tree '{"bar":"wibar","screen":2}'
  call 5 vimado_widget_tree '{"bar":"sidebar","screen":2}'
}
session heads_session "$tmp/heads.jsonl"
eq "two heads, side by side" "$(geoms 2)" '[[0,960],[960,960]]'
eq "a gutter on each head" "$(text 2 | jq -c '[.screens[].gutter]')" '[true,true]'
check "lines on each head" grep -q '^\[[1-9][0-9]*,[1-9][0-9]*\]$' <(per_screen 3)
eq "the second head's wibar" "$(text 4 | jq -c '[.bar, .nodes > 10]')" '["wibar",true]'
eq "the second head's gutter" "$(text 5 | jq -c '[.bar, .nodes > 5]')" '["sidebar",true]'

# gt / gT: a new window lands on the focused screen
normal g t
gt_session() { call 10 spawn_test_client '{"class":"OnTwo"}'; }
session gt_session "$tmp/gt.jsonl"
normal g T
gT_session() {
  call 11 spawn_test_client '{"class":"OnOne"}'
  sleep 1 # spawn_test_client yields: a later request would overtake it
  call 12 list_windows
}
session gT_session "$tmp/gT.jsonl"
eq "gt focuses the next screen" "$(on OnTwo 12)" '[2]'
eq "gT focuses the previous screen" "$(on OnOne 12)" '[1]'

# ^W T: the focused window (OnOne) to the next screen
normal ctrl+w T
wT_session() { call 13 list_windows; }
session wT_session "$tmp/wT.jsonl"
eq "^W T moves the client to the next screen" "$(on OnOne 13)" '[2]'

# t s: the line with OnTwo (focused screen 2, after ^W T followed or not)
normal g T
tag_session() {
  call 14 spawn_test_client '{"class":"Rider"}'
  sleep 1
  call 15 list_tags
}
session tag_session "$tmp/tag.jsonl"
lines15=$(per_screen 15)
normal t s
ts_session() {
  call 16 list_windows
  call 17 list_tags
}
session ts_session "$tmp/ts.jsonl"
lines17=$(per_screen 17)
eq "t s carries the line's client to the next screen" "$(on Rider 16)" '[2]'
# screen 1 had that one line: an empty one fills its place (tagmove's fill)
eq "t s: one line more on screen 2, screen 1 keeps one" \
  "$(jq -n --argjson a "$lines15" --argjson b "$lines17" '[$a[0], $b[0], $b[1] - $a[1]]' -c)" '[1,1,1]'

# g> on screen 2 (t s followed): swaps every line with the other screen
normal g greater
gswap_session() { call 18 list_tags; }
session gswap_session "$tmp/gswap.jsonl"
eq "g> swaps the screens' lines" "$(per_screen 18)" "$(jq -c reverse <<<"$lines17")"

# t o: every other line of the focused screen to the next one
normal t o
to_session() {
  call 19 list_tags
  call 20 list_screens
}
session to_session "$tmp/to.jsonl"
eq "t o leaves one line on one screen" "$(per_screen 19 | jq -c 'map(select(. == 1)) | length > 0')" true

# screens come and go: a fake third, then head 2 itself
add_session() {
  call 30 fake_screen '{"action":"add","x":100,"y":100,"width":480,"height":360}'
  sleep 1
  call 31 list_screens
  call 32 vimado_widget_tree '{"bar":"wibar","screen":3}'
  call 33 list_tags
  call 40 vimado_widgets_state
}
session add_session "$tmp/add.jsonl"
eq "fake_screen add: screen 3" "$(text 30 | jq -c '[.screen, .count]')" '[3,3]'
eq "screen 3 has a gutter" "$(text 31 | jq -c '.screens[2].gutter')" true
eq "screen 3 has a wibar" "$(text 32 | jq -r .bar)" wibar
hellos() { text "$1" | jq -c '[.watchers[] | select(.name == "hello") | .screen] | sort'; }
eq "a user cell per gutter, screen 3's too" "$(hellos 40)" '[1,2,3]'
eq "screen 3 has lines" "$(text 33 | jq -c '[.tags[] | select(.screen == 3)] | length > 0')" true
remove_session() {
  call 34 fake_screen '{"action":"remove","screen":3}'
  sleep 1
  call 41 vimado_widgets_state
  call 35 fake_screen '{"action":"remove","screen":2}'
  sleep 1
  call 36 list_screens
  call 37 list_windows
  call 38 fake_screen '{"action":"remove","screen":1}'
  call 39 vimado_log '{"level":"error"}'
}
session remove_session "$tmp/remove.jsonl"
eq "fake_screen remove: back to two, then one" "$(text 34 | jq .count),$(text 35 | jq .count)" "2,1"
eq "screen 3's user cell stopped with it" "$(hellos 41)" '[1,2]'
eq "one screen left" "$(geoms 36)" '[[0,960]]'
eq "every window rehomed on screen 1" "$(text 37 | jq -c '[.windows[].screen] | unique')" '[1]'
eq "the last screen stays" "$(text 38)" "won't remove the last screen"
eq "no Lua errors across add / remove" "$(errors 39)" 0
check "awesome alive after the screen changes" alive

# the lines across a restart: two heads again (a restart rescans Xinerama)
kill "$awesome_pid"
wait "$awesome_pid" 2>/dev/null || true
start_vimado 'return { gutter = true, mcp = { allow = { "read", "act", "dev" } } }'
normal g t
before_session() {
  call 40 spawn_test_client '{"class":"Stays"}'
  sleep 1
  # the scroll layout (#608): four half-width columns overflow head 2 toward head 1
  for i in 1 2 3; do
    call "4$((i + 6))" spawn_test_client "{\"class\":\"Col$i\"}"
    sleep 1
  done
  call 41 list_tags
  call 42 list_windows
}
session before_session "$tmp/before.jsonl"
lines41=$(per_screen 41)
# the strip's words: on head 2, on one line, the off-strip ones parked far away
strip() { text "$1" | jq -c '[.windows[] | select(.class | test("^(Stays|Col[0-9])$"))]'; }
parked() { strip "$1" | jq -c '[.[] | select(.geometry.y > 20000 or .geometry.y < -20000) | .class] | length'; }
eq "scroll: the strip stays on head 2" "$(strip 42 | jq -c '[.[].screen] | unique')" '[2]'
eq "scroll: every word on one line of head 2" \
  "$(text 41 | jq -c '[.tags[] | select(.screen == 2 and .clients > 0) | [.layout, .clients]]')" '[["scroll",4]]'
parked42=$(parked 42)
check "scroll: off-strip clients are parked" test "$parked42" -gt 0
eq "scroll: parked, never minimized or hidden" "$(strip 42 | jq -c '[.[] | .minimized or .hidden] | unique')" '[false]'
# focusing a parked word scrolls the view to it, on head 2
far=$(strip 42 | jq -r '[.[] | select(.geometry.y > 20000 or .geometry.y < -20000)][0].id')
focus_session() {
  call 60 focus_window "{\"id\":$far}"
  sleep 0.5
  call 61 list_windows
}
session focus_session "$tmp/focus.jsonl"
eq "scroll: focus brings the parked word onto head 2" \
  "$(text 61 | jq -c --argjson id "$far" '[.windows[] | select(.id == $id) | [.screen, .geometry.x >= 960, .geometry.y < 20000]][0]')" '[2,true,true]'
eq "scroll: as many words parked after the scroll" "$(parked 61)" "$parked42"
restart_session() { call 43 vimado_restart; }
session restart_session "$tmp/restart.jsonl"
sleep 1
for _ in $(seq 100); do
  [[ -S $sock ]] && break
  sleep 0.1
done
sleep 1
after_session() {
  call 44 list_tags
  call 45 list_windows
  call 46 vimado_log '{"level":"error"}'
}
session after_session "$tmp/after.jsonl"
eq "restart keeps the lines per screen" "$(per_screen 44)" "$lines41"
eq "restart keeps the window on screen 2" "$(on Stays 45)" '[2]'
eq "restart keeps the strip on head 2" "$(strip 45 | jq -c '[.[].screen] | unique')" '[2]'
eq "restart keeps the strip on one line" \
  "$(text 44 | jq -c '[.tags[] | select(.screen == 2 and .clients > 0) | [.layout, .clients]]')" '[["scroll",4]]'
eq "no Lua errors across the restart" "$(errors 46)" 0

# the vanilla preset's screen keys: mod+ctrl+j / k focus, mod+o moves
kill "$awesome_pid"
wait "$awesome_pid" 2>/dev/null || true
start_vimado 'return { keys = require("vimado.keys.vanilla"), mcp = { allow = { "read", "act", "dev" } } }'
sleep 2 # the earlier runs' windows are managed again first
# the focused screen is the pointer's: it stayed on head 2 across the restart
xdotool mousemove 10 10
xdotool key super+ctrl+j
sleep 0.5
vj_session() {
  call 50 spawn_test_client '{"class":"VanTwo"}'
  sleep 1
}
session vj_session "$tmp/vj.jsonl"
xdotool key super+o
sleep 0.5
vo_session() { call 51 list_windows; }
session vo_session "$tmp/vo.jsonl"
van51=$(on VanTwo 51)
xdotool key super+ctrl+k
sleep 0.5
vk_session() {
  call 52 spawn_test_client '{"class":"VanOne"}'
  sleep 1
  call 53 list_windows
}
session vk_session "$tmp/vk.jsonl"
eq "vanilla mod+o moves the client to the next screen" "$van51" '[1]'
eq "vanilla mod+ctrl+k focuses the previous screen" "$(on VanOne 53)" '[2]'
check "awesome still alive" alive

finish
