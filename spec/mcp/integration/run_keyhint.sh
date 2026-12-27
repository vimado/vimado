#!/usr/bin/env bash
# spec/mcp/integration/run_keyhint.sh — keyhint = { show = "palette" } (#511): a
# mode that holds with no key opens the palette on its keys; Enter runs the
# row's key in the mode, Escape hands back to it. make test-integration-mcp
# runs it. The palette's keygrabber takes no MCP keys: xdotool types.
set -euo pipefail

# shellcheck source=spec/private_session.sh
source "$(dirname "$0")/../../private_session.sh"
unset VIMADO_NESTED

# shellcheck source=spec/mcp/integration/lib.sh
# shellcheck source=spec/mcp/integration/lib.sh
source "$(dirname "$0")/lib.sh"
start_vimado "return { keyhint = { show = 'palette', timeout = 500 }, mcp = { allow = { 'read', 'private' } } }"

seq_id=100
mcp() {
  seq_id=$((seq_id + 1))
  one_call() { call "$seq_id" "$@"; }
  one() { one_call "${mcp_args[@]}"; }
  mcp_args=("$@")
  session one "$tmp/one.jsonl"
  text "$seq_id"
}
mode() { mcp vimado_state | jq -r '.modal.mode'; }
floating() { mcp list_windows | jq '[.windows[] | select(.focused)][0].floating'; }

# client mode, once (mod+z): no key follows, so the palette opens on its keys;
# Escape closes it and the mode still runs
xdotool key --delay 100 super+z
sleep 1.2
xdotool key Escape
sleep 0.3
eq "Escape: back in the mode, not out of it" "$(mode)" client

# the palette again: a row's Enter runs its key in the mode
was=$(floating)
xdotool key --delay 100 super+z
sleep 1.2
xdotool type --delay 50 'toggle floating'
sleep 0.2
xdotool key Return
sleep 0.5
check "Enter: the row's key ran in client mode" test "$(floating)" != "$was"

# the pick left the mode running: leave it. A key within the timeout runs as its own key
xdotool key Escape
sleep 0.3
was=$(floating)
xdotool key --delay 150 super+z f
sleep 1.2
xdotool key Escape
check "a key before the timeout runs without the palette" test "$(floating)" != "$was"
check "awesome still alive" alive

finish
