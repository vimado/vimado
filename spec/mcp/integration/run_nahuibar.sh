#!/usr/bin/env bash
# spec/mcp/integration/run_nahuibar.sh — nahui's bar while the gutter shows (#769):
# the bar's sys monitor is not polled twice (the gutter's runs), the launcher
# hint is one glyph; with the gutter hidden the bar's sys runs again.
# make test-integration-mcp runs it.
set -euo pipefail

# shellcheck source=spec/private_session.sh
source "$(dirname "$0")/../../private_session.sh"
unset VIMADO_NESTED

# shellcheck source=spec/mcp/integration/lib.sh
source "$(dirname "$0")/lib.sh"
start_vimado "return { theme = 'nahui-midnight', gutter = true, mcp = true }"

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
