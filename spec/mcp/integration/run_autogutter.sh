#!/usr/bin/env bash
# spec/mcp/integration/run_autogutter.sh — gutter = "auto" (#765): the gutter
# shows with two lines that hold clients, not for an empty line, hides again
# with one; Zb (vimado_ui gutter toggle) pins, the next Zb unpins.
# make test-integration-mcp runs it.
set -euo pipefail

# shellcheck source=spec/private_session.sh
source "$(dirname "$0")/../../private_session.sh"
unset VIMADO_NESTED

# shellcheck source=spec/mcp/integration/lib.sh
source "$(dirname "$0")/lib.sh"
start_vimado "return { gutter = 'auto', mcp = true }"

seq_id=100
mcp() {
  seq_id=$((seq_id + 1))
  one_call() { call "$seq_id" "$@"; }
  one() { one_call "${mcp_args[@]}"; }
  mcp_args=("$@")
  session one "$tmp/one.jsonl"
  text "$seq_id"
}
shown() { mcp list_screens | jq .screens[0].gutter; }
xterms() { mcp list_windows | jq '[.windows[] | select(.class == "XTerm") | .id]'; }

eq "one line: hidden" "$(shown)" false

mcp add_tag '{}' >/dev/null
sleep 0.3
eq "an empty second line: still hidden" "$(shown)" false

xterm -e sleep 60 &
pids+=($!)
sleep 1
second=$(xterms | jq '.[1]')
mcp move_to_tag "{\"id\":$second,\"tag\":2}" >/dev/null
sleep 0.3
eq "two lines with clients: shown" "$(shown)" true

mcp move_to_tag "{\"id\":$second,\"tag\":1}" >/dev/null
sleep 0.3
eq "back to one held line: hidden" "$(shown)" false

mcp vimado_ui '{"what":"gutter","action":"toggle"}' >/dev/null
sleep 0.2
eq "Zb: shown, pinned" "$(shown)" true
mcp move_to_tag "{\"id\":$second,\"tag\":2}" >/dev/null
mcp move_to_tag "{\"id\":$second,\"tag\":1}" >/dev/null
sleep 0.3
eq "a pin holds over line changes" "$(shown)" true

mcp vimado_ui '{"what":"gutter","action":"toggle"}' >/dev/null
sleep 0.2
eq "the next Zb: unpinned, back to auto (hidden)" "$(shown)" false

# the emptied line 2 may have been swept (ADR 0015): open one again
mcp add_tag '{}' >/dev/null
mcp move_to_tag "{\"id\":$second,\"tag\":2}" >/dev/null
sleep 0.3
eq "auto again: shown with two" "$(shown)" true
check "nothing logged from autogutter" quiet "autogutter"
check "awesome still alive" alive

finish
