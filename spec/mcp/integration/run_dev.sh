#!/usr/bin/env bash
# spec/mcp/integration/run_dev.sh — the dev tier in a nested session: Xephyr
# on the xvfb display (Xvfb can't change its own screen size), awesome with
# VIMADO_NESTED=1. make test-integration-mcp runs it after run_tiers.sh.
set -euo pipefail

# shellcheck source=spec/private_session.sh
source "$(dirname "$0")/../../private_session.sh"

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
# nahui: the other skin's bar has its own polling cell.
# act: vimado_ui toggles the gutter for screenshot_diff (no send_keys combo does)
# a user cell (#655) in nahui's bar
start_vimado 'return { gutter = true, theme = "nahui-midnight", mcp = { allow = { "read", "act", "dev" } },
  cells = { { name = "hello", command = { "echo", "hi" }, interval = 1 } },
  wibar = { right = { "hello", "sys", "tray", "palette", "osk", "kbd", "agent", "ai", "clock" } } }'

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
eq "vimado_widgets_state: the nahui wibar's user cell (#655) and sys cell" \
  "$(text 8 | jq -c '[.watchers[] | select(.bar == "wibar") | [.name, .runs > 0, .screen, .error]]')" \
  '[["hello",true,1,null],["sys",true,1,null]]'
eq "vimado_widget_tree: the nahui wibar" "$(text 9 | jq -c '[.bar, .nodes > 10, .truncated]')" '["wibar",true,false]'
# vimado_restart: the connection drops while awesome execs itself; wait for the
# new socket, then look again
wait_socket() {
  sleep 1
  for _ in $(seq 100); do
    [[ -S $sock ]] && break
    sleep 0.1
  done
  sleep 1
}
restart_session() {
  call 20 vimado_restart '{"overlay":{"mcp":{"allow":["danger"]}}}'
  call 21 vimado_restart '{"overlay":{"power":{"lock":"x"}}}'
  call 22 vimado_restart '{"overlay":{"theme":"manga-yoru","density":"tv","keyhint":true}}'
}
# a symlink planted at the overlay path is replaced, never written through
overlay="$tmp/vimado/overlay-${DISPLAY##*:}.json"
printf 'keep\n' >"$tmp/elsewhere"
ln -s "$tmp/elsewhere" "$overlay"
session restart_session "$tmp/restart.jsonl"
check "vimado_restart: a symlink at the overlay path is replaced" test ! -L "$overlay"
eq "vimado_restart: the symlink's target is untouched" "$(cat "$tmp/elsewhere")" keep
eq "vimado_restart: mcp can't be overlaid" "$(text 20)" "'mcp' can't be overlaid: set it in config.lua"
eq "vimado_restart: commands can't be overlaid" "$(text 21)" "'power' can't be overlaid: set it in config.lua"
eq "vimado_restart: restarting" "$(text 22 | jq -c '[.restarting, .overlay]')" '[true,["density","keyhint","theme"]]'
eq "vimado_restart: the overlay file is private to the user" "$(stat -c %a "$overlay")" 600
wait_socket
after_session() {
  call 23 vimado_state
  call 24 vimado_restart
}
session after_session "$tmp/after.jsonl"
eq "vimado_restart: overlay applied after the restart" \
  "$(text 23 | jq -c '[.theme, .skin, .density, .keyhint, .overlay]')" '["manga-yoru","manga","tv",true,["density","keyhint","theme"]]'
check "vimado_restart: no overlay removes the file" test ! -e "$overlay"
wait_socket
cleared_session() { call 25 vimado_state; }
session cleared_session "$tmp/cleared.jsonl"
eq "vimado_restart: back to config.lua alone" "$(text 25 | jq -c '[.theme, .density, .overlay]')" '["nahui-midnight","normal",null]'
input_session() {
  call 30 spawn_test_client '{"class":"Firefox","urgent":true}'
  call 31 spawn_test_client '{"class":"bad/class"}'
  call 32 send_keys '["Mod4+Return"]'
  call 33 send_keys '{"keys":["Mod4+Return"]}'
  call 34 send_keys '{"keys":["Mod4+l"]}'
  call 47 send_keys '{"keys":["Mod4+Shift+#10"]}'
  call 48 spawn_test_client '{"class":"-x"}'
  call 35 send_keys '{"keys":["Mod4+#12","Mod4+#14"]}'
  sleep 0.5 # it yields between combos: later requests would overtake it
  call 36 list_tags
  call 37 list_windows
  call 38 send_keys '{"keys":["Shift+Mod4+#11"]}'
  sleep 1
  call 39 list_windows
}
session input_session "$tmp/input.jsonl"
eq "spawn_test_client: on the cursor line, urgent" "$(text 30 | jq -c '[.class, (.tags | length), .urgent]')" '["Firefox",1,true]'
eq "spawn_test_client: class checked" "$(text 31)" "class starts with a letter or digit, then letters, digits, _ . -"
eq "spawn_test_client: no leading dash (an xterm option)" "$(text 48)" "class starts with a letter or digit, then letters, digits, _ . -"
eq "send_keys: launchers refused" "$(text 33)" \
  "keys[1] Mod4+Return (terminal) starts programs (the danger tier's spawn) (0 sent before it)"
check "send_keys: focus bindings refused off a test window" grep -q "only on a spawn_test_client window" <(text 34)
check "send_keys: a global binding on the focused window refused off a test window" \
  grep -q "^keys\[1\] Mod4+Shift+#10 (move to tag 1) acts on the focused window" <(text 47)
eq "send_keys: mod+3 then mod+5" "$(text 35 | jq -c '[.sent[].description]')" '["view tag 3","view tag 5"]'
eq "send_keys: past the last line, the last viewed" "$(text 36 | jq -c '[.tags[] | select(.selected) | .index]')" '[1]'
eq "send_keys: the test window has focus" "$(text 37 | jq -c '[.windows[] | select(.class == "Firefox") | .focused]')" '[true]'
eq "send_keys: move to tag runs on a test window" "$(text 38 | jq -c '[.sent[].description]')" '["move to tag 2"]'
# lines are unnamed (ADR 0015): moved off the viewed line, it loses focus
eq "send_keys: the test window moved off its line" "$(text 39 | jq -c '[.windows[] | select(.class == "Firefox") | .focused]')" '[false]'
diff_session() {
  call 40 screenshot_diff '{"target":"screen","save":"s0"}'
  call 41 screenshot_diff '{"target":"screen","baseline":"snap/s0"}'
  sleep 2
  call 42 vimado_ui '{"what":"gutter","action":"toggle"}'
  sleep 0.5
  call 43 screenshot_diff '{"target":"screen","baseline":"snap/s0"}'
  sleep 2
  call 44 screenshot_diff '{"target":"screen","baseline":"screens/../../rc.lua"}'
  call 45 screenshot_diff '{"target":"screen","baseline":"screens/empty-tag.png"}'
  call 46 screenshot_diff '{"target":"screen","baseline":"snap/never"}'
  # the gutter is still toggled: diff with s0, then save over it
  call 49 screenshot_diff '{"target":"screen","baseline":"snap/s0","save":"s0"}'
  sleep 2
  call 50 screenshot_diff '{"target":"screen","baseline":"snap/s0"}'
  sleep 2
  printf 'not a png' >"$diffdir/snap-bad.png"
  call 51 screenshot_diff '{"target":"screen","baseline":"snap/bad"}'
  for n in $(seq 14); do : >"$diffdir/snap-f$n.png"; done
  call 52 screenshot_diff '{"target":"screen","save":"one-more"}'
  call 53 screenshot_diff '{"target":"screen","save":"s0"}'
}
diffdir="$tmp/vimado/diff-${DISPLAY##*:}"
session diff_session "$tmp/diff.jsonl"
dtext() { r "$1" | jq -r '.result.content[] | select(.type == "text") | .text'; }
eq "screenshot_diff: snapshot saved" "$(text 40 | jq -r .saved)" snap/s0
eq "screenshot_diff: unchanged screen, numbers only without the screen tier" \
  "$(dtext 41 | jq -c '[.baseline, .fraction]'),$(r 41 | jq -c '[.result.content[].type]')" '["snap/s0",0],["text"]'
# never a still screen: both bars' cpu and net cells show the host's live load
# and traffic, and a new value re-lays out its neighbours (under 0.001 between
# two captures, ~0.002 seen under parallel runs). The gutter is ~0.019 (portrait
# nahui: a thin row), so 0.01 tells it from that noise; > 0 doesn't (#537)
eq "screenshot_diff: the gutter toggled shows" "$(dtext 43 | jq -c '.fraction > 0.01')" true
eq "screenshot_diff: no paths" "$(text 44)" "a screens baseline is screens/<name>.png or screens/dpi/<name>.png"
check "screenshot_diff: sizes must match" grep -q '^sizes differ: capture 480x640, screens/empty-tag.png' <(text 45)
eq "screenshot_diff: missing snapshot" "$(text 46)" "no baseline snap/never"
eq "screenshot_diff: save over the baseline compares first" "$(dtext 49 | jq -c '[.fraction > 0.01, .saved]')" '[true,"snap/s0"]'
# not saving would leave s0 a gutter toggle away, 49's own fraction: 50 must be
# well under that
eq "screenshot_diff: ...then the snapshot is the new screen" \
  "$(jq -n --argjson a "$(dtext 49)" --argjson b "$(dtext 50)" '$b.fraction < $a.fraction / 2')" true
eq "screenshot_diff: a baseline that isn't an image" "$(text 51)" "snap/bad is not an image"
eq "screenshot_diff: at most 16 snapshots" "$(text 52)" "16 snapshots already: save over an old name"
eq "screenshot_diff: saving over a name still works at the cap" "$(text 53 | jq -r .saved)" snap/s0
check "screenshot_diff: no capture or diff files left behind" test -z "$(find "$diffdir" -type f \( -name 'current-*' -o -name 'diff-*' \))"
check "no dev warning when nested" quiet "dev tools off"
check "awesome still alive" alive

# with the screen tier too, screenshot_diff also returns the diff image
kill "$awesome_pid"
wait "$awesome_pid" 2>/dev/null || true
start_vimado 'return { gutter = true, mcp = { allow = { "read", "dev", "screen" } } }'
pixels_session() {
  # s0 exists: a new name would hit the cap the cases above filled
  call 60 screenshot_diff '{"target":"wibar","save":"s0"}'
  call 61 screenshot_diff '{"target":"wibar","baseline":"snap/s0"}'
  sleep 2
}
session pixels_session "$tmp/pixels.jsonl"
eq "screenshot_diff: the diff image with the screen tier" \
  "$(r 61 | jq -c '[.result.content[].type]'),$(r 61 | jq -r '.result.content[0].mimeType')" '["image","text"],image/png'
check "awesome still alive" alive

# marks (#806): m{a} sets a letter mark, client mode m toggles c.marked, and
# both survive a restart (vimado/docstate). xdotool: the modal keygrabber reads
# real keys, send_keys injects none. The checks wait on state, never a fixed
# sleep (#807): under load a press or the grabber lags, and awesome can miss a
# press entirely (#197). A session function and its bridge run together, so it
# polls the reply file between presses (the run.sh pattern).
kill "$awesome_pid"
wait "$awesome_pid" 2>/dev/null || true
start_vimado 'return { gutter = true, mcp = { allow = { "read", "act", "dev" } } }'

# wait_id FILE ID: block until the session output FILE holds reply ID
wait_id() {
  for _ in $(seq 1 200); do
    grep -q "\"id\":$2[,}]" "$1" 2>/dev/null && return 0
    sleep 0.05
  done
  return 1
}
# reply_text FILE ID: reply ID's tool text (the inner JSON)
reply_text() { grep -m1 "\"id\":$2[,}]" "$1" | jq -r '.result.content[0].text'; }
# new_id: the next request id, in ID (the fixed ids 110-124 stay the eq reads).
# Not a command substitution: the helpers emit requests to the session pipe, so
# they return their value in WAIT_V, never on stdout.
MCPID=2000
new_id() { MCPID=$((MCPID + 1)); ID=$MCPID; }
# wait_pending FILE: poll vimado_state until the modal has a pending key (or ~1 s
# pass); WAIT_V its value, "none" when no grabber came up
wait_pending() {
  local v
  for _ in $(seq 1 20); do
    new_id
    call "$ID" vimado_state
    wait_id "$1" "$ID"
    v=$(reply_text "$1" "$ID" | jq -r '.modal.pending // "none"')
    [[ $v != none ]] && { WAIT_V=$v; return 0; }
    sleep 0.05
  done
  WAIT_V=none
  return 1
}
# wait_mode FILE: as wait_pending, the modal's mode
wait_mode() {
  local v
  for _ in $(seq 1 20); do
    new_id
    call "$ID" vimado_state
    wait_id "$1" "$ID"
    v=$(reply_text "$1" "$ID" | jq -r '.modal.mode // "none"')
    [[ $v != none ]] && { WAIT_V=$v; return 0; }
    sleep 0.05
  done
  WAIT_V=none
  return 1
}
# enter_sub KEY FILE: press KEY until a grabber is up; a press awesome never saw
# (#197) is retried only while none is (pressing again inside it types a letter)
enter_sub() {
  for _ in 1 2 3; do
    xdotool key "$1"
    wait_pending "$2" && return 0
  done
  return 1
}
# wait_mark FILE CLASS WANT: poll list_windows until CLASS's mark is WANT
wait_mark() {
  local v
  for _ in $(seq 1 60); do
    new_id
    call "$ID" list_windows
    wait_id "$1" "$ID"
    v=$(reply_text "$1" "$ID" | jq -r "[.windows[] | select(.class == \"$2\")][0].mark")
    [[ $v == "$3" ]] && return 0
    sleep 0.05
  done
  return 1
}
# wait_focused FILE CLASS: poll list_windows until CLASS has focus
wait_focused() {
  local v
  for _ in $(seq 1 60); do
    new_id
    call "$ID" list_windows
    wait_id "$1" "$ID"
    v=$(reply_text "$1" "$ID" | jq -r '[.windows[] | select(.focused)][0].class')
    [[ $v == "$2" ]] && return 0
    sleep 0.05
  done
  return 1
}

mark_spawn() {
  call 110 spawn_test_client '{"class":"MarkA"}'
  call 111 spawn_test_client '{"class":"MarkB"}'
  sleep 0.5
  call 112 list_windows
}
session mark_spawn "$tmp/marks.jsonl"
ma=$(text 112 | jq -r '[.windows[] | select(.class == "MarkA")][0].id')
mb=$(text 112 | jq -r '[.windows[] | select(.class == "MarkB")][0].id')
check "marks: two test clients" test -n "$ma" -a -n "$mb"
mark_set() {
  local o=$tmp/marks-set.jsonl
  call 113 focus_window "{\"id\":$ma}"
  wait_id "$o" 113
  enter_sub super+m "$o" || true
  for _ in 1 2 3; do
    xdotool key a
    wait_mark "$o" MarkA a && break
  done
  call 114 list_windows
  call 115 focus_window "{\"id\":$mb}"
  wait_id "$o" 115
  for _ in 1 2 3; do
    xdotool key super+z
    wait_mode "$o"
    [[ $WAIT_V == client || $WAIT_V != none ]] && break
  done
  # a lost press (#197) is retried while the flag is off; a toggle that worked
  # sets it and stops the loop
  for _ in 1 2 3; do
    xdotool key m
    wait_mark "$o" MarkB true && break
  done
  xdotool key Escape
  call 116 list_windows
}
session mark_set "$tmp/marks-set.jsonl"
eq "marks: m a sets the letter mark" \
  "$(text 114 | jq -c '[.windows[] | select(.class == "MarkA")][0].mark')" '"a"'
eq "marks: client mode m flags marked" \
  "$(text 116 | jq -c '[.windows[] | select(.class == "MarkB")][0].marked')" true
marks_restart() { call 117 vimado_restart; }
session marks_restart "$tmp/marks-restart.jsonl"
wait_socket
mark_after() {
  local o=$tmp/marks-after.jsonl
  wait_mark "$o" MarkA a || true
  call 118 list_windows
  enter_sub super+apostrophe "$o" || true
  for _ in 1 2 3; do
    xdotool key a
    wait_focused "$o" MarkA && break
  done
  call 119 list_windows
}
session mark_after "$tmp/marks-after.jsonl"
eq "marks: the letter mark survives the restart" \
  "$(text 118 | jq -c '[.windows[] | select(.class == "MarkA")][0].mark')" '"a"'
eq "marks: the marked flag survives the restart" \
  "$(text 118 | jq -c '[.windows[] | select(.class == "MarkB")][0].marked')" true
eq "marks: 'a jumps to the marked client" \
  "$(text 119 | jq -c '[.windows[] | select(.focused)][0].class')" '"MarkA"'
check "marks: awesome still alive" alive

# :delm a (#807): the palette's :delmarks drops a letter mark, 'a then misses,
# and with the letter gone from the marks vimado/docstate keeps it is gone after
# a restart too
mark_del() {
  local o=$tmp/marks-del.jsonl v
  call 120 vimado_ui '{"what":"cmdpalette","action":"open"}'
  wait_id "$o" 120
  # wait for the palette's grabber before typing into it (the run.sh pattern)
  for _ in $(seq 1 40); do
    new_id
    call "$ID" vimado_state
    wait_id "$o" "$ID"
    v=$(reply_text "$o" "$ID" | jq -r '.palette_open')
    [[ $v == true ]] && break
    sleep 0.05
  done
  xdotool type --delay 40 "delm a"
  sleep 0.2
  xdotool key Return
  wait_mark "$o" MarkA null || true
  call 121 focus_window "{\"id\":$mb}"
  wait_id "$o" 121
  enter_sub super+apostrophe "$o" || true
  for _ in 1 2 3; do
    xdotool key a
    wait_focused "$o" MarkB && break
  done
  call 122 list_windows
}
session mark_del "$tmp/marks-del.jsonl"
eq "marks: :delm a drops the letter mark" \
  "$(text 122 | jq -c '[.windows[] | select(.class == "MarkA")][0].mark')" null
eq "marks: 'a misses after :delm a" \
  "$(text 122 | jq -c '[.windows[] | select(.focused)][0].class')" '"MarkB"'
marks_del_restart() { call 123 vimado_restart; }
session marks_del_restart "$tmp/marks-del-restart.jsonl"
wait_socket
mark_del_after() {
  wait_mark "$tmp/marks-del-after.jsonl" MarkA null || true
  call 124 list_windows
}
session mark_del_after "$tmp/marks-del-after.jsonl"
eq "marks: the deleted letter stays gone after a restart" \
  "$(text 124 | jq -c '[.windows[] | select(.class == "MarkA")][0].mark')" null

finish
