#!/usr/bin/env bash
# spec/mcp/integration/run_osk.sh — a tap on the on-screen keyboard (#805): with
# the palette open, a tap on vimado's own keyboard types into the query (a space,
# here completing a `kill` command) and leaves the palette up (#763 used to close
# it); a press off it still closes, and a key released off it does not stay held.
# make test-integration-mcp runs it. The palette's keygrabber takes no MCP keys:
# xdotool types.
set -euo pipefail

# shellcheck source=spec/private_session.sh
source "$(dirname "$0")/../../private_session.sh"
unset VIMADO_NESTED

# shellcheck source=spec/mcp/integration/lib.sh
source "$(dirname "$0")/lib.sh"
start_vimado "return { osk = { enabled = true }, mcp = { allow = { 'read', 'act' } } }"

seq_id=100
mcp() {
  seq_id=$((seq_id + 1))
  one_call() { call "$seq_id" "$@"; }
  one() { one_call "${mcp_args[@]}"; }
  mcp_args=("$@")
  session one "$tmp/one.jsonl"
  text "$seq_id"
}
# open the palette, type a query, Return: the palette's own keygrabber
enter() {
  mcp vimado_ui '{"what":"cmdpalette","action":"open"}' >/dev/null
  xdotool type --delay 40 "$1"
  sleep 0.3
  xdotool key Return
  sleep 0.5
}
palette() { mcp vimado_state | jq -r .palette_open; }
held() { mcp vimado_state | jq -r '.osk.pressed'; }
repeating() { mcp vimado_state | jq -r '.osk.repeating'; }

# a process `kill <name>` can find: the query only matches with the space the
# on-screen keyboard supplies
mkdir -p "$tmp/bin"
victim_name=vimav$$ # comm holds 15 characters
cp "$(command -v sleep)" "$tmp/bin/$victim_name"
"$tmp/bin/$victim_name" 300 &
victim=$!
pids+=("$victim")

# show vimado's own keyboard from the palette's `osk` row
enter "on-screen keyboard"

# the keyboard fills the bottom edge: the tap lands in the bottom row's padding
# and osk.hit gives it to the space key. xwininfo, not getdisplaygeometry:
# Xvfb's RandR reports a mode the framebuffer need not have.
w=$(xwininfo -root | awk '/Width:/ {print $2}')
h=$(xwininfo -root | awk '/Height:/ {print $2}')

# the palette again over the shown keyboard: `kill` then a tap on its space key
# then the name must run the kill. A tap that closed the palette, or a space that
# went nowhere, leaves the process alive.
mcp vimado_ui '{"what":"cmdpalette","action":"open"}' >/dev/null
sleep 0.4
xdotool type --delay 40 "kill"
sleep 0.3
xdotool mousemove $((w / 2)) $((h - 2)) click 1
sleep 0.4
eq "osk: the tap leaves the palette up" "$(palette)" true
xdotool type --delay 40 "$victim_name"
sleep 0.4
xdotool key Return
sleep 0.4
xdotool key Return
sleep 0.5
check "osk: the keyboard's space typed into the query (kill ran)" bash -c "! kill -0 $victim 2>/dev/null"

# a key whose release lands off the keyboard must not stay held (#805): press
# space, drag off, release. The press and its repeat both clear, and the palette
# stays up.
mcp vimado_ui '{"what":"cmdpalette","action":"open"}' >/dev/null
sleep 0.4
xdotool mousemove $((w / 2)) $((h - 2)) mousedown 1
sleep 0.1
xdotool mousemove 20 400
sleep 0.1
xdotool mouseup 1
sleep 0.6
eq "osk: a release off the keyboard clears the key" "$(held)" false
eq "osk: and stops its repeat" "$(repeating)" false
eq "osk: the palette stays up after the drag" "$(palette)" true
xdotool key Escape
sleep 0.3

# a press off the keyboard still closes it, like #763
mcp vimado_ui '{"what":"cmdpalette","action":"open"}' >/dev/null
sleep 0.3
xdotool mousemove 20 400 click 1
sleep 0.4
eq "osk: a press off the keyboard still closes it" "$(palette)" false

check "no Lua error on the way" quiet 'attempt to\|stack traceback'
check "awesome still alive" alive

finish
