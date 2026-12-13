# shellcheck shell=bash disable=SC2154
# spec/mcp/integration/proto.sh — assertions and MCP sessions through
# bin/vimado-mcp (sourced): lib.sh's awesome runs and spec/somewm/mcp.sh's somewm
# run share them. The caller sets root (the checkout) and log (finish tails it).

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
