#!/usr/bin/env bash
# spec/mcp/integration/run_palette.sh — Enter runs a row of each kind the
# command palette offers (#507): MCP opens the palette, xdotool types the
# query and the Return (its keygrabber takes no MCP keys), MCP reads what
# changed. make test-integration-mcp runs it. Pick lists from outside:
# run_dmenu.sh; the mode palette (`?`): run_tiers.sh.
set -euo pipefail

# shellcheck source=spec/private_session.sh
source "$(dirname "$0")/../../private_session.sh"
unset VIMADO_NESTED

# shellcheck source=spec/mcp/integration/lib.sh
source "$(dirname "$0")/lib.sh"

# the apps: one that leaves a mark, one whose name starts the command
# "rename", one whose program is gone
export XDG_DATA_HOME=$tmp/data
apps=$XDG_DATA_HOME/applications
mkdir -p "$apps" "$tmp/bin"
app() { printf '[Desktop Entry]\nType=Application\nName=%s\nExec=%s\n' "$2" "$3" >"$apps/$1.desktop"; }
app marker "Marker App" "touch $tmp/app.ran"
app bulk "Rename Files In Bulk" "touch $tmp/bulk.ran"
app ghost "Ghost App" "$tmp/bin/ghost"
# a name and a port per run: the kill row goes by name, and another session may
# run a copy of this script (#537)
victim_name=vimav$$ # comm holds 15 characters
cp "$(command -v sleep)" "$tmp/bin/$victim_name"
"$tmp/bin/$victim_name" 300 &
victim=$!
pids+=("$victim")
# the same program on another display: the machine around a trial window
DISPLAY=:0.elsewhere "$tmp/bin/$victim_name" 300 &
bystander=$!
pids+=("$bystander")
port=$(python3 -c 'import socket; s = socket.socket(); s.bind(("127.0.0.1", 0)); print(s.getsockname()[1])')
MOCK_RESPONSE='{"type":"answer","text":"pong"}' python3 "$root/spec/ai/integration/mock_ollama.py" "$port" >/dev/null &
pids+=($!)

# power commands that only leave a mark, should the guard ever fail
start_vimado "return { power = { lock = 'touch $tmp/power.ran', suspend = 'touch $tmp/power.ran',
  reboot = 'touch $tmp/power.ran', shutdown = 'touch $tmp/power.ran' }, mcp = { allow = { 'read', 'act', 'private' } }, ai = { ollama = { host = '127.0.0.1', port = $port } } }"

seq_id=100
# mcp TOOL [ARGS]: one call in a session of its own, its text
mcp() {
  seq_id=$((seq_id + 1))
  one_call() { call "$seq_id" "$@"; }
  one() { one_call "${mcp_args[@]}"; }
  mcp_args=("$@")
  session one "$tmp/one.jsonl"
  text "$seq_id"
}
# enter QUERY [KEY...]: open the palette, type, Return, then the KEYs
enter() {
  local query=$1
  shift
  mcp vimado_ui '{"what":"cmdpalette","action":"open"}' >/dev/null
  xdotool type --delay 40 "$query"
  sleep 0.3
  xdotool key Return
  sleep 0.5
  for k in "$@"; do
    if [[ $k == type:* ]]; then xdotool type --delay 40 "${k#type:}"; else xdotool key "$k"; fi
    sleep 0.4
  done
}
tags() { mcp list_tags | jq -c "$1"; }
viewed() { tags '[.tags[] | select(.selected) | .index]'; }
focused() { mcp list_windows | jq -c "[.windows[] | select(.focused)][0] | $1"; }
toasts() { mcp list_notifications '{"limit":5}' | jq -r '.notifications[] | .title + ": " + .text'; }
wait_file() {
  for _ in $(seq 30); do
    [[ -e $1 ]] && return
    sleep 0.1
  done
  return 1
}

# two windows beside start_vimado's, then the last one to a line of its own
for class in First Other; do
  xterm -class "$class" -T "${class,,}win" -e sleep 300 2>/dev/null &
  pids+=($!)
  sleep 1.5
done
enter "lua require('vimado.modes').run_once({ '>', 'o' })"
eq "lua: the chunk ran (the window has a line of its own)" "$(tags '[.tags[].clients]')" '[2,1]'

enter "= 6*7"
check "= <expr>: the value toasts" grep -q 'lua: 42' <(toasts)

# windows and lines
enter "view tag n" type:1 Return
eq "view tag n: lists the keys, Enter views line 1" "$(viewed)" '[1]'
enter "lua client.focus = nil"
eq "no window has focus" "$(focused .class)" null
enter "focus previous client"
check "keybinding: focus previous client with none focused" test "$(focused .class)" != null
enter "otherwin"
eq "window: Enter jumps to it" "$(focused .class)" '"Other"'

# commands, keybindings and the modes section
was=$(tags '[.tags[] | select(.selected)][0].layout')
enter "cycle layout"
check "command: cycle layout" test "$(tags '[.tags[] | select(.selected)][0].layout')" != "$was"
was=$(tags '[.tags[] | select(.selected)][0].layout')
enter "next layout"
check "keybinding: next layout" test "$(tags '[.tags[] | select(.selected)][0].layout')" != "$was"
sleep 1
eq "keybinding: the layout switcher goes without a Mod release" "$(mcp vimado_state | jq .held.layoutswitcher)" false
was=$(focused .floating)
enter "toggle floating"
check "modes: a client mode key runs" test "$(focused .floating)" != "$was"
enter "toggle floating"
# a reference row until #507: it needs a letter, so the mode waits for it
enter "jump to mark"
eq "modes: a key that takes a letter waits for it" "$(mcp vimado_state | jq -c '[.modal.mode, .modal.pending]')" '["normal","'"'"'"]'
xdotool key --delay 100 Escape Escape
sleep 0.3

# line commands
enter "rename foo"
eq "rename <name>: names the line" "$(tags '[.tags[] | select(.selected)][0].name')" '"foo"'
enter "rename"
eq "rename: clears it, with an app of that name installed" "$(tags '[.tags[] | select(.selected)][0].name')" null
check "rename: the app stayed closed" test ! -e "$tmp/bulk.ran"
eq "before m0: the other window is on line 2" "$(viewed)" '[2]'
enter "m0"
eq "m <address>: moves the line" "$(viewed)" '[1]'
enter 'g/other/m$'
eq "g/pat/cmd: moves the matched line" "$(viewed)" '[2]'

# a client's actions: the pick list
enter "lua require('vimado.clientmenu').open(client.focus)" type:maximized Return
eq "client actions: maximized" "$(focused .maximized)" true
enter "lua require('vimado.clientmenu').open(client.focus)" type:maximized Return

# programs
enter "marker app"
check "app: launched" wait_file "$tmp/app.ran"
rm -f "$tmp/app.ran"
enter "open launcher" type:marker Return
check "launcher: launched" wait_file "$tmp/app.ran"
enter "ghost app"
check "app: a program that can't start toasts" grep -q 'vimado · launch: .*ghost' <(toasts)
enter "kill $victim_name"
check "kill: the first Enter only asks" kill -0 "$victim"
sleep 0.3
xdotool key Return
sleep 0.5
check "kill: the second Enter kills" bash -c "! kill -0 $victim 2>/dev/null"
check "kill: not the same program outside this display" kill -0 "$bystander"

# the power dialog's buttons, as pressed: cancel, lock, suspend, logout, reboot, shutdown after the close ×
enter "lua local b, fns, awful = require('awful').button, {}, require('awful') awful.button = function(m, n, fn) fns[#fns + 1] = fn return b(m, n, fn) end require('vimado.power').open() awful.button = b for _, i in ipairs{ 3, 4, 6, 7 } do fns[i]() end"
sleep 1
eq "power: a trial window names each command" "$(toasts | grep -c "trial window.*touch $tmp/power.ran")" 4
check "power: and runs none" test ! -e "$tmp/power.ran"

enter "ask ping"
sleep 1
enter "= 'chat ' .. tostring(require('vimado.ai')._chat._visible)"
check "ask: the chat is up" grep -q 'chat true' <(toasts)

# #763: a click or tap outside the popup closes it and reaches nothing under it
up() { mcp vimado_state | jq -r .palette_open; }
open_pal() { mcp vimado_ui '{"what":"cmdpalette","action":"open"}' >/dev/null; sleep 0.4; }
open_pal
eq "click away: the palette is up" "$(up)" true
xdotool mousemove 20 400 click 1
sleep 0.4
eq "click away: the desktop / a client closes it" "$(up)" false
open_pal
# the bar's top-left (the launcher mark): the click closes the palette and
# does not open the launcher in its place
xdotool mousemove 10 6 click 1
sleep 0.5
eq "click away: the bar closes it, its button does not act" "$(up)" false
open_pal
# inside the popup (centred; its head): a click stays in it
xdotool mousemove 640 290 click 1
sleep 0.4
eq "click inside: the palette stays up" "$(up)" true
xdotool key Escape
sleep 0.3
eq "Escape still closes it" "$(up)" false

# a shell ex command whose child holds the pipe (sleep 30 &) still toasts: its
# output_done never comes, so it falls back ~1s after the exit (vimado/exrun.lua)
enter "!sleep 30 &"
sleep 1.5
check "ex: a child holding the pipe still toasts the exit" grep -q '!sleep 30 &' <(toasts)

check "no Lua error on the way" quiet 'attempt to\|stack traceback'
check "awesome still alive" alive

finish
