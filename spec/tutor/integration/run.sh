#!/usr/bin/env bash
# spec/tutor/integration/run.sh — replays every vimado tutor lesson's solution
# in a real awesome (#374, ADR 0018): operators need modes/operate.lua, so a
# renamed key fails here instead of the tutor teaching a stale one. Keys go
# by xdotool (the modal grabber), the steps' goals are the runner's own
# checks ("vimado: tutor: <id> step N done" in its log). Also: lesson 1 without
# figlet, and on two Xinerama heads in Xephyr. Private D-Bus and
# XDG_RUNTIME_DIR. make test-integration-tutor runs it under xvfb-run.
# Usage: run.sh [lesson]   (default: every lesson, then the extra runs)
set -euo pipefail

[[ -z ${VIMADO_TEST_BUS:-} ]] && VIMADO_TEST_BUS=1 exec dbus-run-session -- "$0" "$@"
unset VIMADO_NESTED

AWESOME=${AWESOME:-awesome} # the build under test, e.g. one on LuaJIT
for b in "$AWESOME" xterm xdotool lua5.3 Xephyr; do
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
printf 'return { modal = true }\n' >"$VIMADO_CONFIG"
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

# stop_vimado PID: the lesson's windows first (awful.spawn detaches the
# xterms, so they aren't awesome's children; every client on this private
# display is ours), then awesome
stop_vimado() {
  awesome-client 'for _, c in ipairs(client.get()) do awesome.kill(c.pid, 15) end' >/dev/null 2>&1 || true
  sleep 0.3
  kill "$1" 2>/dev/null || true
  wait "$1" 2>/dev/null || true
}

# the lesson's document as the runner sees it: "one two | three @ cursor"
dump() {
  awesome-client 'local d, c = require("vimado.modes.cmd").snapshot(screen.primary)
    local v, o = require("vimado.tutor").view(d, c), {}
    for _, l in ipairs(v.lines) do o[#o + 1] = table.concat(l, " ") end
    return table.concat(o, " | ") .. " @ " .. tostring(v.cursor)' 2>&1 | sed 's/^/     /'
}

# lesson ID NAME [VAR=value ...]: replay lesson ID's solution in a fresh vimado
lesson() {
  local id=$1 name=$2 log=$tmp/$2.log mode="" pid line n=0
  shift 2
  env "$@" VIMADO_TUTOR="$id" "$AWESOME" -c "$root/rc.lua" >"$log" 2>&1 &
  pid=$!
  pids+=("$pid")
  if ! wait_log "$log" "^vimado: tutor: [a-z]+ ready" 20; then
    fail "$name: the lesson never set up"
    tail -n 20 "$log"
    stop_vimado "$pid"
    return
  fi
  # under xvfb a key sent right after startup is sometimes lost: retry
  # mod+; until normal mode is logged; a lesson in insert mode then leaves it
  local try entered=0
  for try in 1 2 3 4 5; do
    xdotool key super+semicolon
    if wait_log "$log" "^vimado: modal: enter normal" 1; then
      entered=1
      break
    fi
  done
  ((entered)) || fail "$name: mod+; never reached vimado (${try} tries)"
  # heads=1: two screens, every lesson window on the primary one
  if [[ -n ${heads:-} ]]; then
    local where
    where=$(awesome-client 'local off = 0
      for _, c in ipairs(client.get()) do if c.screen ~= screen.primary then off = off + 1 end end
      return screen.count() .. " screens, " .. off .. " off the primary"')
    if [[ $where == *'"2 screens, 0 off the primary"'* ]]; then ok "$name: words on the primary"; else fail "$name: $where"; fi
  fi
  local steps
  steps=$(lua5.3 "$root/spec/tutor/integration/keys.lua" "$id")
  local lid=${steps#lesson }
  lid=${lid%% *}
  while read -r kind arg; do
    case "$kind" in
      lesson)
        mode=${arg#* }
        if [[ $mode == insert ]]; then
          xdotool key Escape
          wait_log "$log" "^vimado: modal: exit normal" 3 || fail "$name: Escape left no mode"
        fi
        ;;
      step)
        # the previous step's keys must have met its goal
        if ((n > 0)) && ! wait_log "$log" "^vimado: tutor: $lid step $n done" 6; then
          fail "$name: step $n not met"
          dump
          grep -E '^vimado: (tutor|modal)|^W: |^E: |warning|error' "$log" | tail -n 12
          stop_vimado "$pid"
          return
        fi
        n=$arg
        if [[ $mode == normal ]] && ! in_normal "$log"; then
          xdotool key super+semicolon
          wait_log "$log" "enter normal" 3 || true
          sleep 0.2
        fi
        ;;
      key)
        xdotool key "$arg"
        sleep 0.15
        ;;
      type)
        # the palette or the pick list takes a moment to show
        sleep 0.6
        xdotool type --delay 40 "$arg"
        sleep 0.3
        xdotool key Return
        ;;
    esac
  done <<<"$steps"
  if wait_log "$log" "^vimado: tutor: $lid done" 8; then
    ok "$name: $n steps"
  else
    fail "$name: step $n not met"
    dump
    grep -E '^vimado: (tutor|modal)|^W: |^E: |warning|error' "$log" | tail -n 12
  fi
  line=$(grep -cE '^(E: |.*error)' "$log" || true)
  [[ $line -eq 0 ]] || {
    fail "$name: errors in the log"
    grep -E '^(E: |.*error)' "$log" | head -n 5
  }
  stop_vimado "$pid"
}

if [[ $# -gt 0 ]]; then
  lesson "$1" "$1"
else
  count=$(lua5.3 -e 'package.path = "./?.lua;" .. package.path
    print(#require("vimado.tutor").LESSONS)')
  for ((i = 1; i <= count; i++)); do lesson "$i" "lesson $i"; done
  lesson 1 "lesson 1 without figlet" VIMADO_TUTOR_FIGLET=0

  # two heads (run_multihead.sh's Xephyr: RandR off, so awesome sees both):
  # the words open on the primary screen, wherever the pointer is
  dfile=$tmp/display
  Xephyr -ac -dpi 96 -extension RANDR -screen 960x600 -screen 960x600 +xinerama \
    -displayfd 3 3>"$dfile" >/dev/null 2>&1 &
  pids+=($!)
  wait_log "$dfile" . 5 || {
    echo "FAIL Xephyr never started"
    exit 1
  }
  DISPLAY=:$(tr -d '\n' <"$dfile")
  export DISPLAY
  xdotool mousemove 1400 300
  heads=1 lesson 1 "lesson 1 on two heads"
fi

echo "$fails failed"
[[ $fails -eq 0 ]]
