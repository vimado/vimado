#!/usr/bin/env bash
# spec/mcp/integration/run.sh — vimado's MCP socket in a real awesome (make
# test-integration-mcp runs it under xvfb-run). Private D-Bus and
# XDG_RUNTIME_DIR: never touches a live session's socket.
set -euo pipefail

[[ -z ${VIMADO_TEST_BUS:-} ]] && VIMADO_TEST_BUS=1 exec dbus-run-session -- "$0" "$@"
# a terminal inside bin/test-xephyr.sh inherits VIMADO_NESTED=1; this test isn't nested
unset VIMADO_NESTED

# shellcheck source=spec/mcp/integration/lib.sh
source "$(dirname "$0")/lib.sh"
start_vimado 'return { mcp = true, modal = true }'

eq "socket is 0600" "$(stat -c %a "$sock")" 600
eq "socket dir is 0700" "$(stat -c %a "$tmp/vimado")" 700

# a client that sends half a line and stalls must not block the others
{
  printf '{"jsonrpc":"2.0",'
  sleep 8
} | socat - UNIX-CONNECT:"$sock" >/dev/null &
pids+=($!)
sleep 0.3

read_session() {
  req 2 tools/list
  call 3 list_windows
  call 4 list_tags
  call 5 vimado_state
  call 6 vimado_config_validate '{"overlay":{"global_ink":"pink"}}'
  call 7 spawn '{"argv":["xterm"]}'
  call 8 list_windows '{"x":1}'
  call 9 list_screens
  call 40 vimado_widgets_state
  call 41 vimado_widget_tree '{"bar":"wibar"}'
  call 42 vimado_widget_tree '{"bar":"sidebar","id":"num"}'
  call 43 list_keys
  call 44 list_rules
  call 45 session_state
}
session read_session "$tmp/read.jsonl"

eq "initialize: server is vimado" "$(r 1 | jq -r .result.serverInfo.name)" vimado
eq "tools/list: the read and act tiers" "$(r 2 | jq -c '[.result.tools[].name] | sort')" \
  '["add_tag","delete_tag","focus_window","list_keys","list_rules","list_screens","list_tags","list_windows","move_to_tag","move_window","resize_window","session_state","set_layout","view_tag","vimado_config_apply","vimado_config_validate","vimado_contrast","vimado_log","vimado_notify","vimado_state","vimado_tokens","vimado_ui","vimado_widget_tree","vimado_widgets_state"]'
eq "list_windows: sees the xterm" "$(text 3 | jq '[.windows[] | select(.class == "XTerm")] | length')" 1
eq "list_windows: titles withheld without the private tier" \
  "$(text 3 | jq -c '[([.windows[] | has("title")] | any), .withheld]')" '[false,["title"]]'
eq "list_tags: 9 tags, dev first" "$(text 4 | jq -c '[(.tags | length), .tags[0].name, .tags[0].ink]')" '[9,"dev","blue"]'
eq "vimado_state: theme and allowance" "$(text 5 | jq -c '[.theme, .skin, .mcp_allow]')" '["manga-kami","manga",["read","act"]]'
eq "vimado_state: no modal mode running" "$(text 5 | jq -c '.modal')" null
eq "vimado_config_validate: rejects a bad ink" "$(text 6 | jq .valid)" false
eq "spawn: not offered" "$(r 7 | jq .error.code)" -32602
eq "schema: stray argument refused" "$(r 8 | jq -r .error.message)" "invalid arguments: unknown key 'x'"
eq "list_screens: one screen with the aux bar" "$(text 9 | jq -c '[(.screens | length), .screens[0].aux_bar]')" '[1,true]'
eq "vimado_widgets_state: the cpu cell ran" "$(text 40 | jq -c '[.watchers[] | select(.name == "cpu") | [.command, .runs > 0, (.output | length > 0), .error]]')" \
  '[["cat /proc/stat",true,true,null]]'
# a command that can't spawn is an error, not a cell that never ran
if ! command -v nvidia-smi >/dev/null; then
  eq "vimado_widgets_state: a missing command is reported" \
    "$(text 40 | jq -c '[.watchers[] | select(.name == "gpu") | [.runs, (.error | startswith("spawn: "))]]')" '[[1,true]]'
fi
eq "vimado_widgets_state: cells on screen 1" "$(text 40 | jq -c '[.watchers[] | select(.name != "player") | .screen] | unique')" '[1]'
eq "vimado_widgets_state: every sys cell" "$(text 40 | jq -c '[.watchers[].name] | map(select(. != "player")) | sort')" '["cpu","gpu","mem","net","vol"]'
eq "vimado_widget_tree: the wibar, full height, a font" \
  "$(text 41 | jq -c '[.bar, .root.height == .geometry.height, ([.. | objects | select(.font != null)] | length > 0), .truncated]')" \
  '["wibar",true,true,false]'
eq "vimado_widget_tree: a sidebar subtree by id" "$(text 42 | jq -c '[.root.id, (.nodes < 10), (.root.text | test("^[0-9]$"))]')" '["num",true,true]'
eq "list_keys: terminal is global, close is per client" \
  "$(text 43 | jq -c '[.keys[] | select(.description == "terminal" or .description == "close") | [.description, .scope, .combo]]')" \
  '[["terminal","global","Mod4+Return"],["close","client","Mod4+Shift+c"]]'
eq "list_keys: no conflicts" "$(text 43 | jq -c .conflicts)" '[]'
eq "list_rules: kitty routes to tag 1" "$(text 44 | jq -cS '[.rules[] | select(.rule.class == "Kitty") | .app_tag]')" '[{"name":"dev","tag":1}]'
# a private bus with no user manager: systemd reads as an error, the rest works
eq "session_state: each section answers" \
  "$(text 45 | jq -c '[(.systemd | has("units") or has("error")), (.xrdb | type == "object"), .xrandr.width, (.xrandr.outputs | length > 0)]')" \
  '[true,true,1280,true]'
eq "list_rules: the catch-all hands out the client keys" "$(text 44 | jq -c '.rules[0] | [.properties.keys, .callback]')" '["<table>",false]'
xid=$(text 3 | jq '.windows[] | select(.class == "XTerm") | .id')
act_session() {
  call 10 view_tag '{"tag":4}'
  sleep 0.3
  call 11 vimado_state
  call 12 set_layout '{"layout":"max","tag":1}'
  call 13 list_tags
  call 36 vimado_config_apply '{"overlay":{"titlebars_on_tiled":false}}'
  sleep 0.2
  call 35 vimado_widget_tree "{\"bar\":\"titlebar\",\"window\":$xid}"
  call 37 vimado_config_apply '{"overlay":{"titlebars_on_tiled":true}}'
  call 14 move_window "{\"id\":$xid,\"x\":100,\"y\":120}"
  call 15 resize_window "{\"id\":$xid,\"width\":400,\"height\":300}"
  call 16 move_to_tag "{\"id\":$xid,\"tag\":5}"
  call 17 focus_window "{\"id\":$xid}"
  call 34 vimado_widget_tree '{"bar":"titlebar"}'
  call 18 vimado_config_apply '{"overlay":{"global_ink":"cyan","tag_inks":false,"wallpaper_mode":"panel"}}'
  sleep 0.3
  call 19 vimado_state
  call 20 vimado_config_apply '{"overlay":{"theme":"manga-yoru"}}'
  call 21 vimado_ui '{"what":"aux_bar","action":"toggle"}'
  call 22 list_screens
  call 23 vimado_ui '{"what":"launcher","action":"hide"}'
  call 24 vimado_notify '{"title":"<b>it</b>","text":"from the integration test"}'
  # a real D-Bus Notify whose body must not reach any default-on tool
  gdbus call --session --dest org.freedesktop.Notifications \
    --object-path /org/freedesktop/Notifications \
    --method org.freedesktop.Notifications.Notify \
    it-app 0 '' 'over dbus' 'otp-424242' '[]' '{"urgency": <byte 2>}' 5000 >/dev/null
  sleep 0.2
  call 39 list_notifications '{"limit":1}'
  call 25 vimado_log '{"lines":500}'
  call 26 vimado_log '{"level":"error"}'
  call 27 vimado_tokens
  call 28 vimado_contrast '{"theme":"nahui-midnight"}'
  req 29 resources/list
  req 30 resources/read '{"uri":"vimado://docs/mcp.md"}'
  req 31 resources/read '{"uri":"file:///etc/passwd"}'
  req 32 logging/setLevel '{"level":"info"}'
  call 33 list_tags
}
session act_session "$tmp/act.jsonl"
eq "view_tag: vimado re-inks to tag 4's ink" "$(text 11 | jq -r .ink)" green
eq "set_layout: tag 1 is max" "$(text 13 | jq -r '.tags[0].layout')" max
eq "move_window: floating at 100,120" "$(text 14 | jq -c '[.floating, .geometry.x, .geometry.y]')" '[true,100,120]'
# xterm rounds to its character cell (size hints): at most 300, within a cell
eq "resize_window: about 400x300" "$(text 15 | jq -c '[.geometry.width <= 400 and .geometry.width > 380, .geometry.height <= 300 and .geometry.height > 280]')" '[true,true]'
eq "move_to_tag: on tag 5" "$(text 16 | jq -c .tags)" '["web"]'
eq "focus_window: focused" "$(text 17 | jq .focused)" true
eq "vimado_widget_tree: a tiled window's titlebar is hidden (titlebars_on_tiled off)" "$(text 35 | jq .visible)" false
# floating since move_window: its titlebar is shown
eq "vimado_widget_tree: the focused window's titlebar" "$(text 34 | jq -c "[.bar, .position, .window == $xid, .nodes > 3, .visible]")" '["titlebar","top",true,true,true]'
eq "vimado_widget_tree: the titlebar's title withheld without the private tier" \
  "$(text 34 | jq -c '[.. | objects | select(.withheld == true) | has("text")]')" '[false]'
eq "vimado_config_apply: applied keys" "$(text 18 | jq -c .applied)" '["global_ink","tag_inks","wallpaper_mode"]'
eq "vimado_config_apply: live ink and wallpaper" "$(text 19 | jq -c '[.ink, .tags[0].wallpaper.mode]')" '["cyan","panel"]'
eq "vimado_config_apply: theme needs a restart" "$(text 20)" "'theme' needs a restart: set it in config.lua"
eq "vimado_ui: aux bar hidden" "$(text 22 | jq .screens[0].aux_bar)" false
eq "vimado_ui: launcher can't hide" "$(text 23)" "launcher can: open"
eq "vimado_notify: shown" "$(r 24 | jq .result.isError)" false
eq "list_notifications: private tier withheld" "$(r 39 | jq -r .error.message)" "tool not allowed by mcp.allow: list_notifications"
eq "a notification body reaches no default-on tool" "$(grep -c otp-424242 "$out")" 0
eq "vimado_log: has the audit lines" "$(text 25 | jq '[.lines[] | select(.source == "mcp" and .text == "call list_windows")] | length > 0')" true
eq "vimado_log: no errors in a clean start" "$(text 26 | jq -c .lines)" '[]'
eq "vimado_tokens: the live theme, with metrics" "$(text 27 | jq -c '[.theme, .live, (.metrics.wibar_height > 0), (.roles.wibar_bg | test("^#"))]')" '["manga-kami",true,true,true]'
eq "initialize: logging capability" "$(jq -c 'select(.id == 1) | .result.capabilities.logging' "$out")" '{}'
eq "logging/setLevel: info" "$(r 32 | jq -c .result)" '{}'
eq "logging: the audit line pushed" \
  "$(jq -c 'select(.method == "notifications/message") | .params | select(.data == "call list_tags") | [.level, .logger]' "$out" | head -n 1)" \
  '["info","mcp"]'
eq "resources/list: docs and tokens" "$(r 29 | jq -c '[.result.resources[].uri]')" \
  '["vimado://docs/mcp.md","vimado://docs/CUSTOMIZING.md","vimado://tokens"]'
eq "resources/read: docs/mcp.md" "$(r 30 | jq -r '.result.contents[0].text' | head -n 1)" "# MCP: let an agent see and drive your vimado session"
eq "resources/read: no paths" "$(r 31 | jq -c '[.error.code, .error.message]')" '[-32002,"unknown resource: file:///etc/passwd"]'
eq "vimado_contrast: another theme, worst first" "$(text 28 | jq -c '[.theme, (.pairs | length > 10), (.pairs[0].ratio <= .pairs[-1].ratio)]')" '["nahui-midnight",true,true]'

tags_session() {
  call 50 add_tag '{"name":"x"}'
  call 51 delete_tag '{"tag":5}'
  call 52 view_tag '{"tag":6}'
  call 53 delete_tag '{"tag":6}'
  call 54 list_tags
  call 55 list_rules
  call 56 add_tag '{"name":"scratch","ink":"cyan","layout":"max"}'
  call 57 list_tags
  call 58 vimado_state
  # each view, delete and add repaints the (panel) wallpaper: let the replies drain
  sleep 3
}
session tags_session "$tmp/tags.jsonl"
eq "add_tag: refused at 9" "$(text 50)" "vimado has 9 tags already (mod+1..9)"
eq "delete_tag: refused with a window on it" "$(text 51)" "tag 5 on screen 1 holds 1 window"
eq "delete_tag: the viewed, empty tag 6" "$(text 53 | jq -c '[.name, .count]')" '["chat",8]'
eq "list_tags: 8 left, mpv moved down, a tag still viewed" \
  "$(text 54 | jq -c '[(.tags | length), .tags[5].name, ([.tags[] | select(.selected)] | length > 0)]')" '[8,"mpv",true]'
eq "list_rules: app_tags follow the shift" \
  "$(text 55 | jq -cS '[.rules[] | select(.app_tag) | select(.rule.class == "Mpv" or .rule.class == "Less" or .rule.class == "Weechat") | [.rule.class, .app_tag.tag, .app_tag.name]] | sort')" \
  '[["Less",7,"docs"],["Mpv",6,"mpv"]]'
eq "add_tag: appended as 9" "$(text 57 | jq -c '.tags[8] | [.index, .name, .layout]')" '[9,"scratch","max"]'
eq "vimado_state: config follows" "$(text 58 | jq -c '[(.tags | length), .tags[8].name, .tags[8].ink]')" '[9,"scratch","cyan"]'
check "tags: awesome still alive" alive

ui_session() {
  call 60 vimado_ui '{"what":"layoutswitcher","action":"open"}'
  call 61 vimado_ui '{"what":"layoutswitcher","action":"hide"}'
  call 62 vimado_ui '{"what":"osd","action":"open","kind":"brightness","level":30}'
  call 63 vimado_ui '{"what":"osd","action":"hide"}'
  call 64 vimado_ui '{"what":"power","action":"open","level":3}'
  call 65 vimado_notify '{"text":"t","preset":"critical","actions":["retry","skip"],"icon":"no-such-icon-xyz"}'
  call 66 vimado_notify '{"text":"t","icon":"/etc/passwd"}'
  call 67 vimado_notify '{"text":"t","preset":"low"}'
  call 68 vimado_ui '{"what":"osd","action":"open","kind":"brightness","muted":true}'
  # an agent-opened switcher, then a real Mod+Space cycle: none may stay up
  call 69 vimado_ui '{"what":"layoutswitcher","action":"open"}'
  call 70 vimado_state
  # requests are pipelined: the key must come after the open, not before it
  for _ in $(seq 50); do
    grep -q '"id":70' "$tmp/ui.jsonl" 2>/dev/null && break
    sleep 0.1
  done
  # held, as a user does: the grabber starts on the press, closes on Mod's release.
  # One run in ten, awesome never sees the press at all (#197: the layout stays
  # put for seconds), so a press that did nothing is retried; a release is only
  # sent once the press was handled, since one that comes first is lost.
  before=$(grep '"id":70' "$tmp/ui.jsonl" | jq -c '.result.content[0].text | fromjson | [.tags[].layout]')
  n=90
  for attempt in 1 2 3; do
    xdotool keydown super key space
    for _ in $(seq 20); do
      n=$((n + 1))
      call "$n" vimado_state
      sleep 0.1
      now=$(grep "\"id\":$n[,}]" "$tmp/ui.jsonl" 2>/dev/null | jq -c '.result.content[0].text | fromjson | [.tags[].layout]' 2>/dev/null || true)
      [[ -n $now && $now != "$before" ]] && break 2
    done
    echo "NOTE: Mod+Space press $attempt did nothing, retrying (#197)" >&2
    xdotool keyup super
    sleep 0.3
  done
  sleep 0.2
  xdotool keyup super
  sleep 0.5
  call 71 vimado_state
  call 72 vimado_ui '{"what":"osd","action":"open","level":10}'
  call 73 vimado_state
}
session ui_session "$tmp/ui.jsonl"
eq "vimado_ui: layout switcher open and hide" "$(r 60 | jq .result.isError),$(r 61 | jq .result.isError)" "false,false"
eq "vimado_ui: osd open and hide" "$(text 62 | jq -cS .),$(r 63 | jq .result.isError)" '{"action":"open","what":"osd"},false'
eq "vimado_ui: osd arguments only for osd" "$(text 64)" "level is only for osd"
eq "vimado_notify: critical, icon not found" "$(text 65 | jq -c '[.preset, .icon_found, (.id > 0)]')" '["critical",false,true]'
eq "vimado_notify: no icon paths" "$(text 66)" "icon must be an icon name (letters, digits, _ . -), not a path"
eq "vimado_notify: low" "$(text 67 | jq -c '[.preset, .icon_found]')" '["low",null]'
eq "vimado_ui: muted only for volume" "$(text 68)" "muted is only for kind volume"
eq "vimado_ui: the opened switcher is held" "$(text 70 | jq -c .held.layoutswitcher)" true
eq "vimado_ui: a Mod+Space cycle leaves no switcher up" "$(text 71 | jq -c .held.layoutswitcher)" false
eq "vimado_ui: the osd is held" "$(text 73 | jq -c .held.osd)" true
check "ui: awesome still alive" alive
# the ui session's agent has gone: held chrome went with it
held_session() { call 74 vimado_state; }
session held_session "$tmp/held.jsonl"
eq "vimado_ui: held chrome hidden when the agent left" "$(text 74 | jq -cS .held)" '{"layoutswitcher":false,"osd":false}'

# #163: the modal state while a mode runs (keys by xdotool: the tool injects none)
modal_session() {
  xdotool key super+semicolon
  sleep 0.5
  call 80 vimado_state
  xdotool key 3
  sleep 0.3
  call 82 vimado_state
  xdotool key t
  sleep 0.3
  call 83 vimado_state
  xdotool key Escape # clears the pending keys and count, stays in normal
  sleep 0.3
  call 84 vimado_state
  xdotool key Escape # nothing pending: leaves
  sleep 0.5
  call 81 vimado_state
}
session modal_session "$tmp/modal.jsonl"
eq "vimado_state: modal state in normal mode" \
  "$(text 80 | jq -c '.modal | [.mode, .mode_label, .pending, .count, .keys, (.help | type)]')" '["normal","normal","",null,[],"array"]'
eq "vimado_state: modal count" "$(text 82 | jq -c '.modal | [.pending, .count]')" '["3",3]'
eq "vimado_state: modal sub-state label and its keys" \
  "$(text 83 | jq -c '.modal | [.pending, .count, .label, .mode_label, .keys, ([.help[].key] | contains(["m", "l"]))]')" \
  '["3t",3,"tag","normal",["t"],true]'
eq "vimado_state: Escape clears pending first" "$(text 84 | jq -c '.modal | [.mode, .pending, .count, .keys]')" '["normal","",null,[]]'
eq "vimado_state: modal gone after the second Escape" "$(text 81 | jq -c '.modal')" null
check "ui: awesome alive after the modal session" alive

# a peer that never sends a newline is cut off at 1 MiB
head -c 1100000 /dev/zero | tr '\0' 'a' | timeout 5 socat - UNIX-CONNECT:"$sock" >/dev/null 2>&1 || true
check "line cap: awesome still alive" alive

# at most 4 connections: hold 4, the 5th gets nothing back
holders=()
for _ in 1 2 3 4; do
  { sleep 3; } | socat - UNIX-CONNECT:"$sock" >/dev/null &
  holders+=($!)
  pids+=($!)
done
sleep 0.5
fifth=$({
  req 1 ping
  sleep 0.5
} | timeout 3 socat - UNIX-CONNECT:"$sock" 2>/dev/null || true)
eq "connection cap: 5th refused" "$fifth" ""
wait "${holders[@]}" 2>/dev/null || true

# a client that never reads its replies is cut off, not queued for ever; at
# info level it is also subscribed to the very line that announces it
{
  req 1 initialize '{"protocolVersion":"2025-06-18","capabilities":{},"clientInfo":{"name":"deaf"}}'
  echo '{"jsonrpc":"2.0","method":"notifications/initialized"}'
  req 2 logging/setLevel '{"level":"info"}'
  for i in $(seq 3 1000); do call "$i" vimado_tokens; done
  sleep 3
} | timeout 10 socat -u - UNIX-CONNECT:"$sock" 2>/dev/null || true
eq "write cap: a deaf client is closed, once" "$(grep -c 'vimado: mcp: closed a connection: not reading' "$log")" 1
check "write cap: awesome still alive" alive

# the wibar agent cell (#93): an act call shows its verb for 1.2s
agent_session() {
  call 2 move_window "{\"id\":$xid,\"x\":140,\"y\":140}"
  call 3 vimado_state
  sleep 1.5
  call 4 vimado_state
}
session agent_session "$tmp/agent.jsonl"
eq "agent cell: acting on an act call" "$(text 3 | jq -c '[.agent.state, .agent.verb]')" '["acting","move"]'
eq "agent cell: connected once the hold ends" "$(text 4 | jq -c '[.agent.state, .agent.count]')" '["connected",1]'

check "audit log: calls by name" logged "vimado: mcp: call list_windows"
# 8 sessions finish the handshake (7 + the deaf one); the stalled, capped and
# over-long connections never do, so they aren't agents (no wibar cell for a health check)
eq "agents: only handshaken sessions" "$(grep -c 'vimado: mcp: agent connected' "$log")" 8
check "audit log: never argument values" quiet pink
check "awesome still alive" alive

finish
