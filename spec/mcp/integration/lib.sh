# shellcheck shell=bash
# spec/mcp/integration/lib.sh — shared harness for vimado's MCP integration
# scripts (sourced, after `set -euo pipefail`): a private XDG_RUNTIME_DIR,
# awesome on the checkout's rc.lua, assertions, and MCP sessions through
# bin/vimado-mcp. Callers re-exec under dbus-run-session first.

AWESOME=${AWESOME:-awesome} # the build under test, e.g. one on LuaJIT

for b in "$AWESOME" socat jq xterm xdotool; do
  command -v "$b" >/dev/null || {
    echo "ERROR: $b not found"
    exit 1
  }
done

root=$(pwd)
tmp=$(mktemp -d)
chmod 700 "$tmp"
# the config dir is not the runtime dir: its vimado/ (sockets) would be refused (#648)
mkdir -p "$tmp/cfg"
export XDG_RUNTIME_DIR=$tmp VIMADO_CONFIG=$tmp/cfg/config.lua VIMADO_SESSION=0
log=$tmp/awesome.log
sock=$tmp/vimado/mcp-${DISPLAY##*:}.sock
pids=()
cleanup() {
  for p in "${pids[@]}"; do kill "$p" 2>/dev/null || true; done
  rm -rf "$tmp"
}
trap cleanup EXIT

# shellcheck source=spec/mcp/integration/proto.sh
source "$root/spec/mcp/integration/proto.sh"

alive() { kill -0 "$awesome_pid" 2>/dev/null; }
logged() { grep -q "$1" "$log"; }
quiet() { ! grep -q "$1" "$log"; }

# start_vimado CONFIG_LUA: awesome with that user config, plus one xterm
start_vimado() {
  printf '%s\n' "$1" >"$VIMADO_CONFIG"
  "$AWESOME" -c "$root/rc.lua" >"$log" 2>&1 &
  pids+=($!)
  awesome_pid=$!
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
}
