#!/usr/bin/env bash
# spec/tutor/integration/nested.sh — bin/vimado-tutor as a user runs it: its
# Xephyr window inside a host vimado, which grabs the very keys the lesson
# teaches. Checks that the runner follows Xephyr's Ctrl+Shift grab, that no key
# of lesson 1 reaches the host while it holds, that closing the window gives the
# keyboard back and thaws what it froze, that the bundled fonts load, and that the run leaves its home
# as it was and signals no kitty. make test-integration-tutor runs it under
# xvfb-run, after run.sh.
set -euo pipefail

# shellcheck source=spec/private_session.sh
source "$(dirname "$0")/../../private_session.sh"
unset VIMADO_NESTED

for b in awesome xterm xdotool xprop lua5.3 Xephyr fc-list; do
  command -v "$b" >/dev/null || {
    echo "ERROR: $b not found"
    exit 1
  }
done

root=$(pwd)
tmp=$(mktemp -d)
chmod 700 "$tmp"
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
# wait_log LOG PATTERN SECONDS: until a line matches (grep -E)
wait_log() {
  local i
  for ((i = 0; i < $3 * 10; i++)); do
    grep -qE "$2" "$1" && return 0
    sleep 0.1
  done
  return 1
}
# in_normal LOG: is normal mode the last mode entered and not left?
in_normal() {
  [[ "$(grep -E '^vimado: modal: (enter|exit) ' "$1" | tail -n 1)" == "vimado: modal: enter normal" ]]
}
# enters LOG: does mod+; put that vimado in normal mode? Under xvfb the host
# sometimes misses a key sent right after startup (run.sh), so up to five tries;
# such a key goes to the lesson, which then is in normal mode already
enters() {
  local try i
  for try in 1 2 3 4 5; do
    xdotool key super+semicolon
    for ((i = 0; i < 10; i++)); do
      in_normal "$1" && return 0
      sleep 0.1
    done
  done
  echo "     mod+; sent $try times"
  return 1
}
# modes LOG: how often a mode was entered
modes() { grep -cE '^vimado: modal: enter ' "$1" || true; }
# the home's paths, types, sizes, times and link targets
state() { find "$1" -printf '%P %y %s %T@ %l\n' | sort; }

# every pkill is noted, none runs
mkdir -p "$tmp/bin" "$tmp/run" "$tmp/tmp" "$tmp/home/.config/vimado" "$tmp/home/.config/kitty" "$tmp/home/.local/share"
chmod 700 "$tmp/run"
# shellcheck disable=SC2016 # $* expands in the stub
printf '#!/bin/sh\necho "$*" >>"%s/pkill.log"\n' "$tmp" >"$tmp/bin/pkill"
chmod +x "$tmp/bin/pkill"
: >"$tmp/pkill.log"
export PATH="$tmp/bin:$PATH" XDG_RUNTIME_DIR="$tmp/run" USER="${USER:-$(id -un)}"
printf 'return { modal = true, terminal = "kitty", kitty = true }\n' >"$tmp/home/.config/vimado/config.lua"
echo '# mine' >"$tmp/home/.config/kitty/vimado.conf"

# the host: vimado with one window of the user's
printf 'return { modal = true, terminal = "xterm" }\n' >"$tmp/host.lua"
VIMADO_SESSION=0 VIMADO_CONFIG="$tmp/host.lua" awesome -c "$root/rc.lua" >"$tmp/host.log" 2>&1 &
pids+=($!)
sleep 3
xterm -T real &
real=$!
pids+=("$real")
sleep 1

# what a real session on this runtime dir has frozen (vimado/freezer.lua)
mkdir -p "$tmp/run/vimado"
echo "1999999999 1" >"$tmp/run/vimado/frozen"

before=$(state "$tmp/home")
HOME="$tmp/home" XDG_CONFIG_HOME="$tmp/home/.config" XDG_DATA_HOME="$tmp/home/.local/share" \
  XDG_STATE_HOME="$tmp/home/.local/state" XDG_CACHE_HOME="$tmp/home/.cache" TMPDIR="$tmp/tmp" \
  bin/vimado-tutor -r 1000x700 1 >"$tmp/tutor.log" 2>&1 &
tutor=$!
pids+=("$tutor")
log=$tmp/tutor.log
wait_log "$log" '^vimado: tutor: [a-z]+ ready' 30 || {
  echo "FAIL the lesson never set up"
  tail -n 20 "$log"
  exit 1
}
disp=$(sed -nE 's/^starting Xephyr on :([0-9]+) .*/\1/p' "$log")
xephyr=$(tr -d ' ' <"/tmp/.X$disp-lock")
if wait_log "$log" '^vimado: tutor: [a-z]+ grab free' 5; then ok "the free grab is seen"; else fail "no grab state in the log"; fi
if grep -q 'smoke checklist' "$log"; then fail "the tutor prints the smoke checklist"; else ok "no smoke checklist"; fi

# the control: without the grab the host does take the lesson's first key
if enters "$tmp/host.log"; then ok "ungrabbed, mod+; is the host's"; else fail "the host never took mod+;: this test proves nothing"; fi

# still in the host's normal mode, whose grab would keep the keyboard from Xephyr
xdotool key ctrl+shift
if wait_log "$log" '^vimado: tutor: [a-z]+ grab held' 5; then ok "Ctrl+Shift: the grab is seen"; else fail "the grab was not seen"; fi
if in_normal "$tmp/host.log"; then fail "the host kept its normal mode"; else ok "the host left its normal mode"; fi
n=$(modes "$tmp/host.log")
if enters "$log"; then ok "grabbed, mod+; is the lesson's"; else fail "mod+; never reached the lesson"; fi
while read -r kind arg; do
  [[ $kind == key ]] || continue
  xdotool key "$arg"
  sleep 0.2
done < <(lua5.3 spec/tutor/integration/keys.lua 1)
if wait_log "$log" '^vimado: tutor: [a-z]+ done' 8; then ok "lesson 1 solved"; else fail "lesson 1 not solved"; fi
# mod+j is a host root key under stock awesome and vimado alike
xdotool key super+j
sleep 0.5
if (($(modes "$tmp/host.log") == n)) && kill -0 "$real" 2>/dev/null; then ok "no key reached the host"; else fail "the lesson's keys reached the host"; fi

# the nested awesome's fonts
fonts=$(find "$tmp/tmp" -name fonts.conf)
# a list first: grep -q would close the pipe on fc-list (pipefail)
faces=$(FONTCONFIG_FILE="$fonts" XDG_CACHE_HOME="$tmp/fc" fc-list)
if [[ -n "$fonts" && "$faces" == *"$root/fonts/IosevkaCharon-Bold.ttf"* ]]; then ok "the bundled fonts load"; else fail "fonts/ not in the nested fontconfig"; fi

# two programs vimado froze in the window, as vimado/freezer.lua notes them; the
# second line's start time is not its own: that pid was reused since
start_of() { sed 's/.*) //' "/proc/$1/stat" | cut -d' ' -f20; }
stopped() { [[ "$(sed 's/.*) //' "/proc/$1/stat" | cut -d' ' -f1)" == T ]]; }
sleep 300 &
froze=$!
sleep 300 &
reused=$!
pids+=("$froze" "$reused")
kill -STOP "$froze" "$reused"
printf '%d %d\n' "$froze" "$(start_of "$froze")" "$reused" 1 >"$tmp/run/vimado/frozen-$disp"

# the window dies while it holds the keyboard
kill -9 "$xephyr"
wait "$tutor" 2>/dev/null || true
sleep 0.5
if ! stopped "$froze"; then ok "closing the window thaws what was frozen in it"; else fail "a frozen program stays stopped after the window closed"; fi
if stopped "$reused"; then ok "a reused pid is left alone"; else fail "the thaw woke a pid that isn't its own"; fi
if [[ ! -e "$tmp/run/vimado/frozen-$disp" && -e "$tmp/run/vimado/frozen" ]]; then ok "only the window's own note is gone"; else fail "the notes of frozen pids are wrong"; fi
kill -CONT "$reused"
if enters "$tmp/host.log"; then ok "the keyboard is the host's again"; else fail "the host didn't get the keyboard back"; fi

after=$(state "$tmp/home")
if [[ "$after" == "$before" ]]; then ok "the home is unchanged"; else
  fail "the nested run changed its home"
  diff <(echo "$before") <(echo "$after") || true
fi
if [[ ! -s "$tmp/pkill.log" ]]; then ok "no kitty signalled"; else fail "pkill ran: $(cat "$tmp/pkill.log")"; fi
if [[ -s "$tmp/run/vimado/frozen" ]]; then ok "the real session's frozen apps are left alone"; else fail "the nested run dropped the real session's frozen list"; fi
if [[ -z "$(ls -A "$tmp/tmp")" ]]; then ok "no scratch left"; else fail "scratch left: $(ls -A "$tmp/tmp")"; fi
# but for the killed X server, which awesome and the xterms report
if grep -E '^(E: |.*error)' "$log" | grep -v 'X server'; then fail "errors in the log"; fi

echo "$fails failed"
[[ $fails -eq 0 ]]
