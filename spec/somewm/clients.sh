#!/usr/bin/env bash
# spec/somewm/clients.sh — vimado's MCP tools and modal keys under somewm with real
# Wayland clients (make test-somewm runs it after run.sh, #389). The headless
# test host as in run.sh; kitty and gtk3-demo (GDK_BACKEND=wayland) are the
# clients; keys go by wtype (zwp_virtual_keyboard_v1): root.fake_input does
# nothing on somewm's headless host. The X-only checks of
# spec/mcp/integration (xdotool, xrandr, Xephyr heads, dmenu) stay there.
set -euo pipefail

[[ -z ${VIMADO_TEST_BUS:-} ]] && VIMADO_TEST_BUS=1 exec dbus-run-session -- "$0" "$@"
unset DISPLAY WAYLAND_DISPLAY VIMADO_NESTED

if [[ -n ${SOMEWM_PREFIX:-} ]]; then
  export PATH=$SOMEWM_PREFIX/bin:$PATH
fi
for b in somewm somewm-client socat jq kitty gtk3-demo wtype; do
  command -v "$b" >/dev/null || {
    echo "ERROR: $b not found"
    exit 2
  }
done
export SOMEWM_BINARY
SOMEWM_BINARY=$(command -v somewm)

root=$(pwd)
tmp=$(mktemp -d)
chmod 700 "$tmp"
export XDG_RUNTIME_DIR=$tmp VIMADO_CONFIG=$tmp/config.lua VIMADO_SESSION=0
echo 'return { mcp = true, modal = true }' >"$VIMADO_CONFIG"
name=vimado-mcp-$$
log=$tmp/somewm-test/$name/log
cleanup() {
  somewm-client test stop --name "$name" >/dev/null 2>&1 || true
  rm -rf "$tmp"
}
trap cleanup EXIT

# shellcheck source=spec/mcp/integration/proto.sh
source "$root/spec/mcp/integration/proto.sh"

# eval's reply is "OK" then the value; eval runs only a chunk's first line,
# so the lines are joined (no -- comments in chunks)
ev() { somewm-client test eval --name "$name" "${1//$'\n'/ }" | sed -n 2p; }
spawn() { somewm-client test run --name "$name" -- "$@" >/dev/null; }

somewm-client test start --host headless --name "$name" --config "$root/rc.lua" >/dev/null || {
  echo "FAIL somewm-client test start"
  tail -n 40 "$log"
  exit 1
}

# vimado's own runtime dir and display (Xwayland's), for bin/vimado-mcp only:
# somewm-client keeps its test state under this shell's XDG_RUNTIME_DIR
krun=$(ev 'return os.getenv("XDG_RUNTIME_DIR")')
kdisplay=$(ev 'return os.getenv("DISPLAY")')
msession() { XDG_RUNTIME_DIR=$krun DISPLAY=$kdisplay session "$@"; }
sock=$(ev 'return (require("vimado.mcp.transport").socket_path(os.getenv))')
for _ in $(seq 50); do
  [[ -S $sock ]] && break
  sleep 0.1
done
check "MCP socket at \$XDG_RUNTIME_DIR/vimado (display $kdisplay)" test -S "$sock"

spawn env GDK_BACKEND=wayland gtk3-demo
spawn kitty -e sleep 120
for _ in $(seq 50); do
  [[ $(ev 'return #client.get()') == 2 ]] && break
  sleep 0.2
done
check "two Wayland clients map (kitty, gtk3-demo)" test "$(ev 'return #client.get()')" = 2

read_session() {
  req 2 tools/list
  call 3 list_windows
  call 4 list_tags
  call 5 vimado_state
  call 9 list_screens
  call 43 list_keys
  call 44 list_rules
}
msession read_session "$tmp/read.jsonl"
eq "initialize: server is vimado" "$(r 1 | jq -r .result.serverInfo.name)" vimado
eq "tools/list: read and act tiers" "$(r 2 | jq '.result.tools | length')" 24
eq "list_windows: both clients, distinct ids" \
  "$(text 3 | jq -c '[([.windows[].class] | sort), ([.windows[].id] | unique | length), all(.windows[]; .id >= 1)]')" \
  '[["gtk3-demo","kitty"],2,true]'
eq "list_tags: one line, red" "$(text 4 | jq -c '[(.tags | length), .tags[0].ink, .tags[0].clients]')" '[1,"red",2]'
eq "vimado_state: theme, no mode" "$(text 5 | jq -c '[.theme, .modal]')" '["manga-kami",null]'
eq "list_screens: one screen with the gutter" "$(text 9 | jq -c '[(.screens | length), .screens[0].gutter]')" '[1,true]'
eq "list_keys: mod + the normal key" \
  "$(text 43 | jq -c '[.keys[] | select(.description == "terminal") | .combo]')" '["Mod4+Return"]'
eq "list_rules: vimado's rules" "$(text 44 | jq '.rules | length > 0')" true

kid=$(text 3 | jq '.windows[] | select(.class == "kitty") | .id')
act_session() {
  call 10 add_tag '{"name":"two"}'
  call 11 move_to_tag "{\"id\":$kid,\"tag\":2}"
  call 12 view_tag '{"tag":2}'
  call 13 focus_window "{\"id\":$kid}"
  call 14 set_layout '{"layout":"max","tag":1}'
  call 15 move_window "{\"id\":$kid,\"x\":100,\"y\":120}"
  call 16 resize_window "{\"id\":$kid,\"width\":400,\"height\":300}"
}
msession act_session "$tmp/act.jsonl"
eq "add_tag: line 2" "$(text 10 | jq -c '[.index, .label]')" '[2,"2 two"]'
eq "move_to_tag: kitty on line 2" "$(text 11 | jq -c .tags)" '["two"]'
eq "view_tag: line 2" "$(text 12 | jq .tag)" 2
eq "focus_window: kitty focused" "$(text 13 | jq .focused)/$(ev 'return client.focus and client.focus.class')" true/kitty
eq "set_layout: line 1 is max" "$(text 14 | jq -r .layout)/$(ev 'return screen[1].tags[1].layout.name')" max/max
eq "move_window: floating at 100,120" "$(text 15 | jq -c '[.floating, .geometry.x, .geometry.y]')" '[true,100,120]'
eq "resize_window: 400x300" "$(text 16 | jq -c '[.geometry.width, .geometry.height]')" '[400,300]'

# ── modal keys (#389): typed by wtype into vimado's own Wayland display ──────
kwayland=$(ev 'return os.getenv("WAYLAND_DISPLAY")')
key() {
  XDG_RUNTIME_DIR=$krun WAYLAND_DISPLAY=$kwayland wtype "$@"
  sleep 0.4
}
mode() { ev 'local i = require("vimado.modes").info() return i and i.mode or "insert"'; }
# a terminal that appends every line it reads to a file: what reached a client
typed=$tmp/typed
: >"$typed"
# a script file: test run's argv does not keep a quoted sh -c program whole
cat >"$tmp/reader" <<EOF
#!/bin/sh
while read -r l; do printf '%s\n' "\$l" >>"$typed"; done
EOF
chmod +x "$tmp/reader"
spawn kitty --class reader "$tmp/reader"
focus_reader() {
  ev 'for _, c in ipairs(client.get()) do if c.class == "reader" then c:jump_to() end end return client.focus and client.focus.class'
}
for _ in $(seq 50); do
  [[ $(focus_reader) == reader ]] && break
  sleep 0.2
done
key ab -k Return
eq "insert: keys reach the focused Wayland client" "$(cat "$typed")" ab

# root key presses of mod+j (the capi keys behind root.keys) and the paths
# vimado's grabber and run_once report (vimado::keys)
ev '_G.vimado_rk, _G.vimado_kk = 0, 0
for _, k in ipairs(root._keys()) do
  if k.key == "j" and table.concat(k.modifiers, "+") == "Mod4" then
    k:connect_signal("press", function() _G.vimado_rk = _G.vimado_rk + 1 end)
  end
end
awesome.connect_signal("vimado::keys", function() _G.vimado_kk = _G.vimado_kk + 1 end)' >/dev/null
counts() { ev 'return _G.vimado_rk .. " " .. _G.vimado_kk'; }
key -M logo -k semicolon -m logo
eq "mod+semicolon: normal mode" "$(mode)" normal
modal_session() { call 50 vimado_state; }
msession modal_session "$tmp/modal.jsonl"
eq "vimado_state: the mode" "$(text 50 | jq -r .modal.mode)" normal
key -M logo -k j -m logo
eq "normal: mod+j goes to the grabber, not the root key (passthrough)" "$(counts)/$(mode)" "0 1/normal"
key -k Escape
# Escape is the grabber's too: vimado::keys again
eq "Escape: back to insert" "$(counts)/$(mode)" "0 2/insert"
key -M logo -k j -m logo
eq "insert: mod+j is the root key" "$(counts)" "1 3"
focus_reader >/dev/null
key c -k Return
eq "nothing typed in normal mode reached the client" "$(tail -n 1 "$typed")" c

# the on-screen keyboard (#464) types through root.fake_input: on this host it
# reaches no client, so vimado's keyboard is off on somewm (#467 tracks a real output)
focus_reader >/dev/null
ev 'for _, c in ipairs({ 39, 36 }) do root.fake_input("key_press", c); root.fake_input("key_release", c) end' >/dev/null
sleep 0.5
printf 'note: root.fake_input reached the client: %s\n' "$([[ $(tail -n 1 "$typed") == s ]] && echo yes || echo no)"
eq "osk: vimado's keyboard is off on somewm" "$(ev 'local o = require("vimado.oskbar") return tostring(o.available()) .. "/" .. tostring(o.toggle())')" false/false

finish
