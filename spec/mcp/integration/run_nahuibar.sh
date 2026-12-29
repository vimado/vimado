#!/usr/bin/env bash
# spec/mcp/integration/run_nahuibar.sh — nahui's bar while the gutter shows (#769):
# the bar's sys monitor is not polled twice (the gutter's runs) and its launcher
# hint gives its room up (the corner holds the launcher); with the gutter hidden
# both come back. Then the palette in nahui: a key row, a window, a line command.
# make test-integration-mcp runs it.
set -euo pipefail

# shellcheck source=spec/private_session.sh
source "$(dirname "$0")/../../private_session.sh"
unset VIMADO_NESTED

# shellcheck source=spec/mcp/integration/lib.sh
source "$(dirname "$0")/lib.sh"
start_vimado "return { theme = 'nahui-midnight', gutter = true, mcp = { allow = { 'read', 'act', 'private' } } }"

seq_id=100
mcp() {
  seq_id=$((seq_id + 1))
  one_call() { call "$seq_id" "$@"; }
  one() { one_call "${mcp_args[@]}"; }
  mcp_args=("$@")
  session one "$tmp/one.jsonl"
  text "$seq_id"
}
# how often the top bar's sys watcher ran in the last 5 s (it polls every 2 s)
runs() { mcp vimado_widgets_state | jq '[.watchers[] | select(.name == "sys" and .bar == "wibar") | .runs] | add'; }
polled() { local a b; a=$(runs); sleep 5; b=$(runs); echo $((b - a)); }

eq "gutter shown: the bar's sys is not polled" "$(polled)" 0
mcp vimado_ui '{"what":"gutter","action":"toggle"}' >/dev/null
sleep 0.5
eq "gutter hidden: the bar's sys polls again" "$([[ $(polled) -gt 0 ]] && echo true || echo false)" true
mcp vimado_ui '{"what":"gutter","action":"toggle"}' >/dev/null
sleep 0.5
eq "gutter shown again: the bar's sys stops" "$(polled)" 0

enter() {
  mcp vimado_ui '{"what":"cmdpalette","action":"open"}' >/dev/null
  xdotool type --delay 40 "$1"
  sleep 0.3
  xdotool key Return
  sleep 0.5
}
toasts() { mcp list_notifications '{"limit":3}' | jq -r '.notifications[] | .title + ": " + .text'; }
hint='"hint " .. require("awful").screen.focused().vimado_hint.levels[1]'
enter "= $hint"
check "gutter shown: the hint takes no room" grep -Eq 'hint 0([^0-9.]|$)' <(toasts)
enter "toggle gutter"
enter "= $hint"
check "palette: 'toggle gutter' hides it, the hint is back" grep -Eq 'hint [1-9]' <(toasts)
enter "rename mail"
eq "palette: a line command" "$(mcp list_tags | jq -c '[.tags[] | select(.selected)][0].name')" '"mail"'
check "no Lua error on the way" quiet 'attempt to\|stack traceback'

finish
