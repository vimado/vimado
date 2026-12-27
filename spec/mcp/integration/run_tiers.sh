#!/usr/bin/env bash
# spec/mcp/integration/run_tiers.sh — the opt-in tiers (private, screen, danger), dev
# outside a nested session, and a tier left out (act) in a real awesome; make test-integration-mcp runs it
# after run.sh, under xvfb-run.
set -euo pipefail

# shellcheck source=spec/private_session.sh
source "$(dirname "$0")/../../private_session.sh"
# a terminal inside bin/test-xephyr.sh inherits VIMADO_NESTED=1; this test isn't nested
unset VIMADO_NESTED

# shellcheck source=spec/mcp/integration/lib.sh
source "$(dirname "$0")/lib.sh"
# titlebars_on_tiled off from the start: the tiled xterm's titlebar is never drawn
# user cells (#655): one in the bar and the gutter, one whose parse raises
start_vimado 'return { gutter = true, titlebars_on_tiled = false, mcp = { allow = { "read", "private", "screen", "danger", "dev", "vimado_notify" } },
  cells = {
    { name = "hello", command = { "echo", "hi there" }, interval = 1,
      parse = function(ctx) return { text = ctx.output, level = 50 } end },
    { name = "boom", fn = function(ctx) ctx.report("x") end, interval = 1,
      parse = function() error("kaboom") end },
  },
  wibar = { right = { "hello", "boom", "tray", "clock" } },
  gutter_sections = { "taglist", "sys", "player", "hello" } }'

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
  call 20 vimado_widget_tree "{\"bar\":\"titlebar\",\"window\":$xid}"
  call 8 focus_window "{\"id\":$xid}"
  call 9 spawn '{"argv":["xterm","-e","sleep","30"]}'
  call 10 spawn '{"argv":[]}'
  sleep 1.5
  call 11 list_windows
  call 12 kill_window "{\"id\":$xid}"
  sleep 1
  call 13 list_windows
  call 14 vimado_notify '{"title":"<b>it</b>","text":"from the integration test"}'
  call 15 list_notifications '{"limit":1}'
  sleep 0.2  # call only queues the request: let 15 answer before the D-Bus toast
  # a real D-Bus Notify: naughty's own path, not vimado_notify's
  gdbus call --session --dest org.freedesktop.Notifications \
    --object-path /org/freedesktop/Notifications \
    --method org.freedesktop.Notifications.Notify \
    it-app 0 '' 'over dbus' 'body' '[]' '{"urgency": <byte 2>}' 5000 >/dev/null
  sleep 0.2
  call 16 list_notifications '{"limit":1}'
  sleep 1.5 # the cells' second runs
  call 17 vimado_widgets_state
}
session tiers_session "$tmp/tiers.jsonl"

# the first 8 bytes of a PNG, as hex
png_sig() { r "$1" | jq -r '.result.content[0].data' | base64 -d | head -c 8 | od -An -tx1 | tr -d ' \n'; }
xterm_count() { text "$1" | jq '[.windows[] | select(.class == "XTerm")] | length'; }

eq "tools/list: read, private, screen, danger, one act tool by name; no dev unless nested" "$(r 2 | jq -c '[.result.tools[].name] | sort')" \
  '["kill_window","list_keys","list_notifications","list_rules","list_screens","list_tags","list_windows","screenshot","session_state","spawn","vimado_config_validate","vimado_contrast","vimado_log","vimado_notify","vimado_state","vimado_tokens","vimado_widget_tree","vimado_widgets_state"]'
eq "screenshot screen: image content" "$(r 3 | jq -c '[.result.content[0].type, .result.content[0].mimeType]')" '["image","image/png"]'
eq "screenshot screen: a PNG" "$(png_sig 3)" 89504e470d0a1a0a
check "screenshot screen: says its size" grep -qE '"text":"screen [0-9]+x[0-9]+"' <(r 3)
eq "screenshot wibar: a PNG" "$(png_sig 4)" 89504e470d0a1a0a
eq "screenshot sidebar: a PNG" "$(png_sig 5)" 89504e470d0a1a0a
eq "screenshot window: a PNG" "$(png_sig 6)" 89504e470d0a1a0a
eq "screenshot window: unknown id" "$(text 7)" "no window with id 1"
eq "vimado_widget_tree: a titlebar hidden since manage" "$(text 20 | jq -c '[.visible, .nodes, .root]')" '[false,0,null]'
eq "list_windows: titles with the private tier" \
  "$(text 11 | jq -c '[([.windows[] | select(.class == "XTerm") | .title | type] | unique), has("withheld")]')" '[["string"],false]'
eq "act tier withheld" "$(r 8 | jq -r .error.message)" "tool not allowed by mcp.allow: focus_window"
check "spawn: returns a pid" grep -qE '"text":"\{\\"pid\\":[0-9]+\}"' <(r 9)
eq "spawn: empty argv refused" "$(text 10)" "argv needs a program"
eq "spawn: a second xterm" "$(xterm_count 11)" 2
eq "kill_window: back to one" "$(xterm_count 13)" 1
eq "list_notifications: vimado_notify's toast, active" \
  "$(text 15 | jq -c '[(.notifications | length), .notifications[0].text, .notifications[0].active, .notifications[0].closed]')" \
  '[1,"from the integration test",true,null]'
eq "list_notifications: a D-Bus toast, by its urgency" \
  "$(text 16 | jq -c '.notifications[0] | [.app, .title, .text, .preset, .active]')" \
  '["it-app","over dbus","body","critical",true]'
eq "list_notifications: the daemon check ran" "$(text 15 | jq -r '.daemon.status | type')" string
eq "vimado_widgets_state: the user cell in the bar and the gutter, with its output (#655)" \
  "$(text 17 | jq -c '[.watchers[] | select(.name == "hello") | [.bar, .command, .runs > 1, .output, .error]]')" \
  '[["wibar","echo hi there",true,"hi there\n",null],["sidebar","echo hi there",true,"hi there\n",null]]'
eq "vimado_widgets_state: a raising parse still reports its runs" \
  "$(text 17 | jq -c '[.watchers[] | select(.name == "boom") | [(.command | startswith("cells.boom.fn")), .runs > 1]]')" \
  '[[true,true]]'
eq "a raising parse is logged each run" "$(grep -c 'cells.boom.parse.*kaboom' "$log" | awk '{ print ($1 > 1) }')" 1
check "awesome alive with a raising cell" alive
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
eq "version: vimado_state and initialize agree (#824)" "$(text 3 | jq -r .version)" "$(r 1 | jq -r .result.serverInfo.version)"
check "agent toast: refusal" logged "vimado: mcp: toast denied focus_window"
check "dev dropped outside a nested session" logged "dev tools off: fake_screen, screenshot_diff, send_keys, set_screen_size, spawn_test_client, vimado_restart"
# #169: kill_window thaws a frozen client first, or it could never answer the close
freeze_spawn() { call 30 spawn '{"argv":["xterm","-e","sleep","30"]}'; }
session freeze_spawn "$tmp/fspawn.jsonl"
fpid=$(text 30 | jq .pid)
sleep 1.5
freeze_list() { call 31 list_windows; }
session freeze_list "$tmp/flist.jsonl"
# the new xterm has focus: freeze it, and close it by its id
fid=$(text 31 | jq '[.windows[] | select(.focused)][0].id')
# client mode z freezes (ADR 0016: mod+z z); the grabber needs a gap between keys
xdotool key --delay 100 super+z z
sleep 0.5
eq "freeze: the focused xterm is stopped" "$(awk '/^State:/ {print $2}' "/proc/$fpid/status")" T
freeze_kill() { call 32 kill_window "{\"id\":$fid}"; }
session freeze_kill "$tmp/fkill.jsonl"
sleep 1
check "kill_window: a frozen xterm thawed and closed" bash -c "! kill -0 $fpid 2>/dev/null"
# review #241: ? in a once-run (mod+z) holds the mode's 1.5 s timeout while the
# palette is up; a pick made after it still runs in the mode
pal_float() { call 33 list_windows; }
session pal_float "$tmp/pal0.jsonl"
was=$(text 33 | jq '[.windows[] | select(.focused)][0].floating')
xdotool key --delay 100 super+z question
sleep 2.5
xdotool type --delay 50 'toggle floating'
xdotool key Return
sleep 0.5
session pal_float "$tmp/pal1.jsonl"
eq "mode palette: a pick after the once-run's timeout runs" \
  "$(text 33 | jq '[.windows[] | select(.focused)][0].floating')" "$([[ $was == true ]] && echo false || echo true)"
check "awesome still alive" alive

finish
