#!/usr/bin/env bash
# spec/mcp/integration/run_longpress.sh — long press on the chrome (#575): with
# density = "touch" a held button 1 runs the right (or middle) click, a tap acts
# on release, a titlebar drag still moves; with density = "normal" button 1
# acts on press as before. make test-integration-mcp runs it. The pointer is
# xdotool's; MCP reads the state.
set -euo pipefail

[[ -z ${VIMADO_TEST_BUS:-} ]] && VIMADO_TEST_BUS=1 exec dbus-run-session -- "$0" "$@"
unset VIMADO_NESTED

# shellcheck source=spec/mcp/integration/lib.sh
source "$(dirname "$0")/lib.sh"

seq_id=100
mcp() {
  seq_id=$((seq_id + 1))
  one_call() { call "$seq_id" "$@"; }
  one() { one_call "${mcp_args[@]}"; }
  mcp_args=("$@")
  session one "$tmp/one.jsonl"
  text "$seq_id"
}
layout() { mcp list_tags | jq -r '.tags[0].layout'; }
selected() { mcp list_tags | jq -r '.tags[0].selected'; }
xid() { mcp list_windows | jq '[.windows[] | select(.focused)][0].id'; }
win_x() { mcp list_windows | jq "[.windows[] | select(.id == $1)][0].geometry.x"; }
floating() { mcp list_windows | jq "[.windows[] | select(.id == $1)][0].floating"; }
# awesome's own mapped windows: the bars, plus a menu or the palette when open
drawins() { xdotool search --onlyvisible --name '^Awesome drawin$' 2>/dev/null | wc -l; }
hold() { # x y: a still press past the 500 ms timer
  xdotool mousemove "$1" "$2" mousedown 1
  sleep 0.7
  xdotool mouseup 1
  sleep 0.3
}
# the layout glyph's centre, from the wibar's tree: the textbox right of the
# pictogram, the layout's label (manga's copy: tile reads MASTER)
glyph_at() {
  local label
  label=$(layout | sed 's/^tile$/master/; s/^max$/mono/' | tr '[:lower:]' '[:upper:]')
  mcp vimado_widget_tree '{"bar":"wibar"}' |
    jq -r --arg l "$label" '[.. | objects | select(.text == $l)][0] | "\(.x + 4) \(.y + (.height / 2 | floor))"'
}

# the gutter starts at the minimap (no head launcher, #766): the holds below aim at its rows
start_vimado "return { gutter = true, density = 'touch', mcp = { allow = { 'read', 'act' } },
  gutter_sections = { 'taglist', 'sys', 'player', 'palette', 'osk', 'kbd', 'tray', 'clock' } }"
bar_h=$(mcp vimado_widget_tree '{"bar":"wibar"}' | jq '.geometry.height')
read -r gx gy <<<"$(glyph_at)"

# the layout glyph. An MCP query outlasts the 500 ms timer, so none runs
# inside a short press: a press slid off past the slop shows the press alone
# did nothing; a tap steps forward on its release; a hold steps back while
# the button is still down, and its release adds nothing
first=$(layout) # a new line's default
xdotool mousemove "$gx" "$gy" mousedown 1
sleep 0.1
xdotool mousemove_relative 0 30
sleep 0.1
xdotool mouseup 1
sleep 0.7
eq "touch: a press slid off the glyph does nothing" "$(layout)" "$first"
xdotool mousemove "$gx" "$gy" mousedown 1
sleep 0.15
xdotool mouseup 1
sleep 0.3
check "touch: a tap steps the layout on release" test "$(layout)" != "$first"
xdotool mousedown 1
sleep 0.7
eq "touch: a hold steps it back before the release" "$(layout)" "$first"
xdotool mouseup 1
sleep 0.3
eq "touch: the hold's release adds nothing" "$(layout)" "$first"

# the gutter's tag: a hold toggles it like button 3
gutter_tag_y=$((bar_h + 18))
hold 20 "$gutter_tag_y"
eq "touch: a hold on the gutter's tag toggles it off" "$(selected)" false
hold 20 "$gutter_tag_y"
eq "touch: and on again" "$(selected)" true

# the xterm floats out of the way: the desktop and a titlebar to drag
c1=$(xid)
mcp move_window "{\"id\":$c1,\"x\":400,\"y\":200}" >/dev/null
mcp resize_window "{\"id\":$c1,\"width\":400,\"height\":300}" >/dev/null
sleep 0.3
# off the gutter: its number's hover tip (#638) is a drawin while the pointer is on it
xdotool mousemove 700 600
sleep 0.5
n=$(drawins)
hold 1100 650
eq "touch: a hold on the desktop opens the desk menu" "$(drawins)" $((n + 1))
xdotool key Escape
sleep 0.3
eq "touch: Escape closes it" "$(drawins)" "$n"

# the titlebar: a drag moves the window (from the slop on)
x0=$(win_x "$c1")
xdotool mousemove 560 212 mousedown 1
sleep 0.05
for _ in 1 2 3 4 5 6 7 8 9 10; do
  xdotool mousemove_relative 10 5
  sleep 0.03
done
xdotool mouseup 1
sleep 0.3
check "touch: a titlebar drag moves the window" test "$(win_x "$c1")" -ge $((x0 + 80))
# a still hold on it starts button 3's resize drag instead
size() { mcp list_windows | jq -c "[.windows[] | select(.id == $1)][0].geometry | [.width, .height]"; }
was=$(size "$c1")
xdotool mousemove 660 262 mousedown 1
sleep 0.7
for _ in 1 2 3 4; do
  xdotool mousemove_relative 10 10
  sleep 0.03
done
xdotool mouseup 1
sleep 0.3
check "touch: a titlebar hold resizes the window" test "$(size "$c1")" != "$was"

# the minimap cell: a hold opens its action list, whose first row (floating) Enter runs
hold 35 $((bar_h + 16))
eq "touch: a hold on a minimap cell opens the action list" "$(drawins)" $((n + 1))
xdotool key Return
sleep 0.3
eq "touch: its first row toggled floating" "$(floating "$c1")" false

# a second client shows the tasklist: a hold on a task opens its action list
xterm -e sleep 60 &
pids+=($!)
sleep 1
n=$(drawins)
hold 500 "$gy"
eq "touch: a hold on a task opens the action list" "$(drawins)" $((n + 1))
xdotool key Escape
sleep 0.3
check "awesome still alive (touch)" alive
check "touch: a long press stops no stopped timer (#752)" quiet "timer not started"

# normal density: long press is off, button 1 acts on the press as before
kill "$awesome_pid"
wait "$awesome_pid" 2>/dev/null || true
rm -f "$sock"
start_vimado "return { gutter = true, density = 'normal', mcp = { allow = { 'read', 'act' } } }"
read -r gx gy <<<"$(glyph_at)"
first=$(layout)
xdotool mousemove "$gx" "$gy" mousedown 1
sleep 0.7
check "normal: the press steps the layout at once" test "$(layout)" != "$first"
was=$(layout)
xdotool mouseup 1
sleep 0.3
eq "normal: a hold adds nothing" "$(layout)" "$was"
check "awesome still alive (normal)" alive

finish
