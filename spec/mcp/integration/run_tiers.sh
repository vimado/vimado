#!/usr/bin/env bash
# spec/mcp/integration/run_tiers.sh — the opt-in tiers (screen, danger), dev
# outside a nested session, and a tier left out (act) in a real awesome; make test-integration-mcp runs it
# after run.sh, under xvfb-run.
set -euo pipefail

[[ -z ${VIMADO_TEST_BUS:-} ]] && VIMADO_TEST_BUS=1 exec dbus-run-session -- "$0" "$@"
# a terminal inside bin/test-xephyr.sh inherits VIMADO_NESTED=1; this test isn't nested
unset VIMADO_NESTED

# shellcheck source=spec/mcp/integration/lib.sh
source "$(dirname "$0")/lib.sh"
# titlebars_on_tiled off from the start: the tiled xterm's titlebar is never drawn
start_vimado 'return { titlebars_on_tiled = false, mcp = { allow = { "read", "screen", "danger", "dev" } } }'

list_session() { call 2 list_windows; }
session list_session "$tmp/list.jsonl"
xid=$(text 2 | jq '.windows[] | select(.class == "XTerm") | .id')

tiers_session() {
  req 2 tools/list
  call 3 screenshot '{"target":"screen"}'
  call 4 screenshot '{"target":"wibar"}'
  call 5 screenshot '{"target":"sidebar"}'
  call 6 screenshot "{\"target\":\"window\",\"id\":$xid}"
  call 7 screenshot '{"target":"window","id":1}'
  call 14 vimado_widget_tree "{\"bar\":\"titlebar\",\"window\":$xid}"
  call 8 focus_window "{\"id\":$xid}"
  call 9 spawn '{"argv":["xterm","-e","sleep","30"]}'
  call 10 spawn '{"argv":[]}'
  sleep 1.5
  call 11 list_windows
  call 12 kill_window "{\"id\":$xid}"
  sleep 1
  call 13 list_windows
}
session tiers_session "$tmp/tiers.jsonl"

# the first 8 bytes of a PNG, as hex
png_sig() { r "$1" | jq -r '.result.content[0].data' | base64 -d | head -c 8 | od -An -tx1 | tr -d ' \n'; }
xterm_count() { text "$1" | jq '[.windows[] | select(.class == "XTerm")] | length'; }

eq "tools/list: read, screen, danger; no act, no dev unless nested" "$(r 2 | jq -c '[.result.tools[].name] | sort')" \
  '["kill_window","list_keys","list_notifications","list_rules","list_screens","list_tags","list_windows","screenshot","spawn","vimado_config_validate","vimado_contrast","vimado_log","vimado_state","vimado_tokens","vimado_widget_tree","vimado_widgets_state"]'
eq "screenshot screen: image content" "$(r 3 | jq -c '[.result.content[0].type, .result.content[0].mimeType]')" '["image","image/png"]'
eq "screenshot screen: a PNG" "$(png_sig 3)" 89504e470d0a1a0a
check "screenshot screen: says its size" grep -qE '"text":"screen [0-9]+x[0-9]+"' <(r 3)
eq "screenshot wibar: a PNG" "$(png_sig 4)" 89504e470d0a1a0a
eq "screenshot sidebar: a PNG" "$(png_sig 5)" 89504e470d0a1a0a
eq "screenshot window: a PNG" "$(png_sig 6)" 89504e470d0a1a0a
eq "screenshot window: unknown id" "$(text 7)" "no window with id 1"
eq "vimado_widget_tree: a titlebar hidden since manage" "$(text 14 | jq -c '[.visible, .nodes, .root]')" '[false,0,null]'
eq "act tier withheld" "$(r 8 | jq -r .error.message)" "tool not allowed by mcp.allow: focus_window"
check "spawn: returns a pid" grep -qE '"text":"\{\\"pid\\":[0-9]+\}"' <(r 9)
eq "spawn: empty argv refused" "$(text 10)" "argv needs a program"
eq "spawn: a second xterm" "$(xterm_count 11)" 2
eq "kill_window: back to one" "$(xterm_count 13)" 1
check "agent connect logged" logged "vimado: mcp: agent connected"
# #93: danger calls always toast; a refusal toasts and shows denied
check "agent toast: spawn" logged "vimado: mcp: toast spawn"
check "agent toast: kill_window" logged "vimado: mcp: toast kill_window"
deny_session() {
  call 2 focus_window "{\"id\":$xid}"
  call 3 vimado_state
}
session deny_session "$tmp/deny.jsonl"
eq "agent cell: denied on a refused call" "$(text 3 | jq -r .agent.state)" denied
check "agent toast: refusal" logged "vimado: mcp: toast denied focus_window"
check "dev dropped outside a nested session" logged "dev tools off: set_screen_size"
check "awesome still alive" alive

finish
