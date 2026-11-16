# shellcheck shell=bash
# spec/mcp/integration/lib.sh — shared harness for vimado's MCP integration
# scripts (sourced, after `set -euo pipefail`): a private XDG_RUNTIME_DIR,
# awesome on the checkout's rc.lua, assertions, and MCP sessions through
# bin/vimado-mcp. Callers re-exec under dbus-run-session first.

for b in socat jq xterm xdotool; do
  command -v "$b" >/dev/null || {
    echo "ERROR: $b not found"
    exit 1
  }
done

root=$(pwd)
tmp=$(mktemp -d)
chmod 700 "$tmp"
export XDG_RUNTIME_DIR=$tmp VIMADO_CONFIG=$tmp/config.lua VIMADO_SESSION=0
log=$tmp/awesome.log
sock=$tmp/vimado/mcp-${DISPLAY##*:}.sock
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

# start_vimado CONFIG_LUA: awesome with that user config, plus one xterm
start_vimado() {
  printf '%s\n' "$1" >"$VIMADO_CONFIG"
  awesome -c "$root/rc.lua" >"$log" 2>&1 &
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
  out=$2
}
r() { jq -c "select(.id == $1)" "$out"; }
text() { r "$1" | jq -r '.result.content[0].text'; }

finish() {
  echo "$fails failed"
  [[ $fails -eq 0 ]] || {
    echo "--- last session (truncated)"
    cut -c1-240 "$out"
    echo "--- awesome log"
    grep -v '^$' "$log" | tail -n 20
    exit 1
  }
}
