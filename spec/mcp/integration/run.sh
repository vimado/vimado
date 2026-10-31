#!/usr/bin/env bash
# spec/mcp/integration/run.sh — vimado's MCP socket in a real awesome (make
# test-integration-mcp runs it under xvfb-run). Private D-Bus and
# XDG_RUNTIME_DIR: never touches a live session's socket.
set -euo pipefail

[[ -z ${VIMADO_TEST_BUS:-} ]] && VIMADO_TEST_BUS=1 exec dbus-run-session -- "$0" "$@"

for b in socat jq xterm; do
  command -v "$b" >/dev/null || {
    echo "ERROR: $b not found"
    exit 1
  }
done

root=$(pwd)
tmp=$(mktemp -d)
chmod 700 "$tmp"
export XDG_RUNTIME_DIR=$tmp VIMADO_CONFIG=$tmp/config.lua VIMADO_SESSION=0
echo 'return { mcp = true }' >"$VIMADO_CONFIG"
log=$tmp/awesome.log
pids=()
cleanup() {
  for p in "${pids[@]}"; do kill "$p" 2>/dev/null || true; done
  rm -rf "$tmp"
}
trap cleanup EXIT

fails=0
ok() { echo "ok   $1"; }
fail() {
  echo "FAIL $1"
  fails=$((fails + 1))
}
check() {
  local name=$1
  shift
  if "$@"; then ok "$name"; else fail "$name"; fi
}
eq() { if [[ $2 == "$3" ]]; then ok "$1"; else fail "$1: got '$2', want '$3'"; fi; }
alive() { kill -0 "$awesome_pid" 2>/dev/null; }
logged() { grep -q "$1" "$log"; }
quiet() { ! grep -q "$1" "$log"; }

awesome -c "$root/rc.lua" >"$log" 2>&1 &
pids+=($!)
awesome_pid=$!
sock=$tmp/vimado/mcp-${DISPLAY##*:}.sock
for _ in $(seq 100); do
  [[ -S $sock ]] && break
  sleep 0.1
done
[[ -S $sock ]] || {
  echo "FAIL socket never appeared"
  tail -n 20 "$log"
  exit 1
}
xterm -e sleep 60 &
pids+=($!)
sleep 1

eq "socket is 0600" "$(stat -c %a "$sock")" 600
eq "socket dir is 0700" "$(stat -c %a "$tmp/vimado")" 700

# a client that sends half a line and stalls must not block the others
{
  printf '{"jsonrpc":"2.0",'
  sleep 8
} | socat - UNIX-CONNECT:"$sock" >/dev/null &
pids+=($!)
sleep 0.3

req() { printf '{"jsonrpc":"2.0","id":%s,"method":"%s","params":%s}\n' "$1" "$2" "${3:-{\}}"; }
call() { req "$1" tools/call "{\"name\":\"$2\",\"arguments\":${3:-{\}}}"; }
# session REQUESTS_FN OUT: initialize, then the requests, through the bridge
session() {
  {
    req 1 initialize '{"protocolVersion":"2025-06-18","capabilities":{},"clientInfo":{"name":"it"}}'
    echo '{"jsonrpc":"2.0","method":"notifications/initialized"}'
    sleep 0.3
    "$1"
    sleep 1
  } | "$root/bin/vimado-mcp" >"$2"
}

read_session() {
  req 2 tools/list
  call 3 list_windows
  call 4 list_tags
  call 5 vimado_state
  call 6 vimado_config_validate '{"overlay":{"global_ink":"pink"}}'
  call 7 spawn '{"argv":["xterm"]}'
  call 8 list_windows '{"x":1}'
  call 9 list_screens
}
out=$tmp/read.jsonl
session read_session "$out"

r() { jq -c "select(.id == $1)" "$out"; }
text() { r "$1" | jq -r '.result.content[0].text'; }
eq "initialize: server is vimado" "$(r 1 | jq -r .result.serverInfo.name)" vimado
eq "tools/list: the read and act tiers" "$(r 2 | jq -c '[.result.tools[].name] | sort')" \
  '["focus_window","list_screens","list_tags","list_windows","move_to_tag","move_window","resize_window","set_layout","view_tag","vimado_config_apply","vimado_config_validate","vimado_notify","vimado_state","vimado_ui"]'
eq "list_windows: sees the xterm" "$(text 3 | jq '[.windows[] | select(.class == "XTerm")] | length')" 1
eq "list_tags: 9 tags, dev first" "$(text 4 | jq -c '[(.tags | length), .tags[0].name, .tags[0].ink]')" '[9,"dev","blue"]'
eq "vimado_state: theme and allowance" "$(text 5 | jq -c '[.theme, .skin, .mcp_allow]')" '["manga-kami","manga",["read","act"]]'
eq "vimado_config_validate: rejects a bad ink" "$(text 6 | jq .valid)" false
eq "spawn: not offered" "$(r 7 | jq .error.code)" -32602
eq "schema: stray argument refused" "$(r 8 | jq -r .error.message)" "invalid arguments: unknown key 'x'"
eq "list_screens: one screen with the aux bar" "$(text 9 | jq -c '[(.screens | length), .screens[0].aux_bar]')" '[1,true]'

xid=$(text 3 | jq '.windows[] | select(.class == "XTerm") | .id')
act_session() {
  call 10 view_tag '{"tag":4}'
  sleep 0.3
  call 11 vimado_state
  call 12 set_layout '{"layout":"max","tag":1}'
  call 13 list_tags
  call 14 move_window "{\"id\":$xid,\"x\":100,\"y\":120}"
  call 15 resize_window "{\"id\":$xid,\"width\":400,\"height\":300}"
  call 16 move_to_tag "{\"id\":$xid,\"tag\":5}"
  call 17 focus_window "{\"id\":$xid}"
  call 18 vimado_config_apply '{"overlay":{"global_ink":"cyan","tag_inks":false,"wallpaper_mode":"panel"}}'
  sleep 0.3
  call 19 vimado_state
  call 20 vimado_config_apply '{"overlay":{"theme":"manga-yoru"}}'
  call 21 vimado_ui '{"what":"aux_bar","action":"toggle"}'
  call 22 list_screens
  call 23 vimado_ui '{"what":"launcher","action":"hide"}'
  call 24 vimado_notify '{"title":"<b>it</b>","text":"from the integration test"}'
}
out=$tmp/act.jsonl
session act_session "$out"
eq "view_tag: vimado re-inks to tag 4's ink" "$(text 11 | jq -r .ink)" green
eq "set_layout: tag 1 is max" "$(text 13 | jq -r '.tags[0].layout')" max
eq "move_window: floating at 100,120" "$(text 14 | jq -c '[.floating, .geometry.x, .geometry.y]')" '[true,100,120]'
# xterm rounds to its character cell (size hints): at most 300, within a cell
eq "resize_window: about 400x300" "$(text 15 | jq -c '[.geometry.width <= 400 and .geometry.width > 380, .geometry.height <= 300 and .geometry.height > 280]')" '[true,true]'
eq "move_to_tag: on tag 5" "$(text 16 | jq -c .tags)" '["web"]'
eq "focus_window: focused" "$(text 17 | jq .focused)" true
eq "vimado_config_apply: applied keys" "$(text 18 | jq -c .applied)" '["global_ink","tag_inks","wallpaper_mode"]'
eq "vimado_config_apply: live ink and wallpaper" "$(text 19 | jq -c '[.ink, .tags[0].wallpaper.mode]')" '["cyan","panel"]'
eq "vimado_config_apply: theme needs a restart" "$(text 20)" "'theme' needs a restart: set it in config.lua"
eq "vimado_ui: aux bar hidden" "$(text 22 | jq .screens[0].aux_bar)" false
eq "vimado_ui: launcher can't hide" "$(text 23)" "launcher can: open"
eq "vimado_notify: shown" "$(r 24 | jq .result.isError)" false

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

check "audit log: calls by name" logged "vimado: mcp: call list_windows"
check "audit log: never argument values" quiet pink
check "awesome still alive" alive

echo "$fails failed"
[[ $fails -eq 0 ]] || {
  echo "--- awesome log"
  grep -v '^$' "$log" | tail -n 20
  exit 1
}
