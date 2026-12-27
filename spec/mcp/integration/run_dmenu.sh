#!/usr/bin/env bash
# spec/mcp/integration/run_dmenu.sh — bin/vimado-dmenu against a real awesome
# (#249): picks, Escape, the typed text, a second request replacing the
# first, and the dmenu / rofi fallback. make test-integration-mcp runs it.
set -euo pipefail

# shellcheck source=spec/private_session.sh
source "$(dirname "$0")/../../private_session.sh"
unset VIMADO_NESTED VIMADO_DMENU_ACTIVE

# shellcheck source=spec/mcp/integration/lib.sh
source "$(dirname "$0")/lib.sh"
start_vimado 'return { mcp = true }'
out=$tmp/dmenu.out
dsock=$tmp/vimado/dmenu-${DISPLAY##*:}.sock
kd=$root/bin/vimado-dmenu

eq "dmenu socket is 0600" "$(stat -c %a "$dsock")" 600

typed() { xdotool type --delay 50 "$1" && xdotool key "$2"; }

# dm ROWS CMD... : vimado-dmenu in the background, the keys by xdotool,
# then "<exit code>:<stdout>"
dm() {
  local rows=$1 code=0
  shift
  printf '%b' "$rows" | timeout 20 "$kd" -p pick >"$out" 2>"$tmp/dmenu.err" &
  local pid=$!
  sleep 1
  "$@"
  wait "$pid" || code=$?
  echo "$code:$(cat "$out")"
}

eq "Enter prints the selected row" "$(dm 'apple\nbanana\n' typed ban Return)" "0:banana"
eq "Escape exits 1" "$(dm 'apple\nbanana\n' xdotool key Escape)" "1:"
eq "no match: Enter prints the text" "$(dm 'apple\nbanana\n' typed kiwi Return)" "0:kiwi"
eq "Shift+Enter prints the text" "$(dm 'apple\nbanana\n' typed app shift+Return)" "0:app"
eq "a row prints as it came" "$(dm '  two  spaces\n' xdotool key Return)" "0:  two  spaces"

big() {
  seq 1 30000 | sed 's/^/row /' >"$tmp/big"
  printf '' >"$tmp/big.out"
  local code=0
  timeout 30 "$kd" <"$tmp/big" >"$tmp/big.out" &
  local pid=$!
  sleep 2
  xdotool type --delay 50 'row 29999' && xdotool key Return
  wait "$pid" || code=$?
  echo "$code:$(cat "$tmp/big.out")"
}
eq "30k rows: picks one" "$(big)" "0:row 29999"

# a second request replaces the first, which exits 1
second() {
  local c1=0 c2=0
  printf 'a\n' | "$kd" >/dev/null 2>&1 &
  local p1=$!
  sleep 1
  printf 'b\n' | "$kd" >"$out" 2>/dev/null &
  local p2=$!
  sleep 1
  xdotool key Return
  wait "$p1" || c1=$?
  wait "$p2" || c2=$?
  echo "$c1 $c2:$(cat "$out")"
}
eq "a second request cancels the first" "$(second)" "1 0:b"

eq "a bad request is refused, awesome lives" \
  "$(printf 'nope\n\n' | socat -t 5 - UNIX-CONNECT:"$dsock")" "$(printf 'error\tnot a vimado-dmenu 1 request')"
check "awesome still alive" alive

# the fallback: no socket here. A stub dmenu stands in; a dmenu that is
# vimado-dmenu itself must not loop (rofi hidden by a PATH without it)
stub=$tmp/stub
mkdir -p "$stub"
printf '#!/usr/bin/env bash\necho "stub dmenu $*"; cat\n' >"$stub/dmenu"
chmod +x "$stub/dmenu"
for b in bash socat cat sed env; do ln -sf "$(command -v "$b")" "$stub/$b"; done
eq "fallback: dmenu with the original flags" \
  "$(printf 'x\n' | XDG_RUNTIME_DIR=$tmp/none PATH=$stub "$kd" -p go -fn mono 2>/dev/null)" "$(printf 'stub dmenu -p go -fn mono\nx')"
ln -sf "$kd" "$stub/dmenu"
code=0
printf 'x\n' | XDG_RUNTIME_DIR=$tmp/none PATH=$stub "$kd" >/dev/null 2>"$tmp/loop.err" || code=$?
eq "fallback: a dmenu that is vimado-dmenu doesn't loop" "$code:$(tail -n 1 "$tmp/loop.err")" \
  "1:vimado-dmenu: neither dmenu nor rofi is installed"

finish
