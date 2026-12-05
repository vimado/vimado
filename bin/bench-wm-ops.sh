#!/usr/bin/env bash
# bin/bench-wm-ops.sh — window-management latency: vimado vs stock awesome 4.3.
#
# Each WM runs in its own nested Xephyr with a private D-Bus (awesome-client
# then reaches that awesome only), a scratch XDG + vimado config (terminal xterm,
# no user overrides) and the same desktop: L lines of C xterms. Two layers:
#   api  the same awful calls in both WMs, timed in-process to the end of the
#        Lua refresh pass (bin/bench-wm-ops.lua): what each WM's handlers cost
#   key  each WM's own binding, injected with XTEST; time to the X event the
#        pass ends with (bin/bench-xprobe.c): what the user waits for
# Phases (-p, comma list): cold (first run of each op in a fresh WM, -R
# starts), warm (-n api runs after 10 discarded), keys (-k key runs), tail (CPU
# 350 ms after the op: debounced work), profile (debug.sethook sampler per op),
# idle (-i s of idle CPU, then -i s of the sampler: the polling cells; opt-in).
# RSS guard: a watcher kills the nested awesome past -M MiB resident and fails
# the run, before the host's OOM killer picks a victim; summary.md notes the peak.
#
# Usage: bin/bench-wm-ops.sh [-H :host] [-d :N] [-r WxH] [-D DPI] [-l lines]
#          [-c per_line] [-n iters] [-k key_rounds] [-R cold_starts]
#          [-w vimado|vanilla|both] [-o outdir] [-p phases] [-x hold_ms] [-i idle_s]
#          [-M rss_mib]
#   defaults: -H $DISPLAY -d :31 -r 1280x800 -D 96 -l 4 -c 3 -n 200 -k 100 -R 5
#             -w both -p cold,warm,keys,tail,profile -x 40 (key hold, bench-xprobe -H) -i 30
#             -M 1024
#   outdir defaults to a new mktemp dir; summary.md and *.tsv land there.
#   AWESOME (env): the awesome binary for both WMs (default: awesome on PATH),
#   e.g. AWESOME=/opt/awesome-git/bin/awesome to compare builds.
# Requires: a host X display, Xephyr, awesome 4.3, awesome-client, xterm,
# dbus-daemon, cc + libX11 + libXtst headers, python3.
set -euo pipefail

SRC="$(cd "$(dirname "$0")/.." && pwd)"
HOST="${DISPLAY:-}" DISP=":31" RES="1280x800" DPI=96
LINES_=4 PER=3 N=200 NKEY=100 RUNS=5 WMS="both" OUT="" PHASES="cold,warm,keys,tail,profile" HOLD=40 IDLE=30 RSS_MAX=1024
AWESOME="${AWESOME:-awesome}"
VANILLA_RC="${VANILLA_RC:-/etc/xdg/awesome/rc.lua}"

usage() {
  sed -n '2,26p' "$0" | sed 's/^# \{0,1\}//'
  exit 2
}
while getopts "H:d:r:D:l:c:n:k:R:w:o:p:x:i:M:h" opt; do
  case "$opt" in
    H) HOST="$OPTARG" ;;
    d) DISP="$OPTARG" ;;
    r) RES="$OPTARG" ;;
    D) DPI="$OPTARG" ;;
    l) LINES_="$OPTARG" ;;
    c) PER="$OPTARG" ;;
    n) N="$OPTARG" ;;
    k) NKEY="$OPTARG" ;;
    R) RUNS="$OPTARG" ;;
    w) WMS="$OPTARG" ;;
    o) OUT="$OPTARG" ;;
    p) PHASES="$OPTARG" ;;
    x) HOLD="$OPTARG" ;;
    i) IDLE="$OPTARG" ;;
    M) RSS_MAX="$OPTARG" ;;
    *) usage ;;
  esac
done

die() {
  printf 'bench-wm-ops: %s\n' "$*" >&2
  exit 1
}
for cmd in Xephyr "$AWESOME" awesome-client xterm dbus-daemon cc python3; do
  command -v "$cmd" >/dev/null || die "missing dependency: $cmd"
done
[[ -n "$HOST" ]] || die "no host display: set DISPLAY or pass -H"
[[ "$LINES_" -ge 3 ]] || die "-l must be 3 or more (tag_index views line 3)"
[[ "$PER" -ge 2 ]] || die "-c must be 2 or more (focus and swap need a neighbour)"
case "$WMS" in both) WMS="vanilla vimado" ;; vimado | vanilla) ;; *) die "bad -w '$WMS'" ;; esac
[[ -e "/tmp/.X11-unix/X${DISP#:}" ]] && die "display $DISP is in use; pick another with -d"
[[ "$RSS_MAX" =~ ^[0-9]+$ && "$RSS_MAX" -gt 0 ]] || die "-M must be a positive MiB count"
[[ -r "$VANILLA_RC" ]] || die "no stock rc.lua at $VANILLA_RC"

[[ -n "$OUT" ]] || OUT="$(mktemp -d -t vimado-bench.XXXX)"
mkdir -p "$OUT"
OUT="$(cd "$OUT" && pwd)"
rm -f "$OUT/rss-killed"
echo "output: $OUT ($("$AWESOME" --version | head -n 1))"

# ── one-time scratch: probe binary, env dirs, configs ───────────────────────
cc -O2 -Wall -o "$OUT/bench-xprobe" "$SRC/bin/bench-xprobe.c" -lX11 -lXtst
ENVD="$OUT/env"
mkdir -p "$ENVD"/{config,data,cache,bin}
# vimado's runtime files (docstate) and the bus socket: never the real
# $XDG_RUNTIME_DIR; short, since a socket path must fit sun_path (108 bytes)
RUND="$(mktemp -d "${TMPDIR:-/tmp}/kbench.XXXX")"
# vimado's kitty sync would SIGUSR1 every kitty the user runs: no-op pkill
printf '#!/bin/sh\nexit 0\n' >"$ENVD/bin/pkill"
chmod +x "$ENVD/bin/pkill"
# defaults only, same terminal as the stock rc
printf 'return { terminal = "xterm" }\n' >"$ENVD/vimado-config.lua"

for wm in vanilla vimado; do
  if [[ "$wm" == vimado ]]; then rc="$SRC/rc.lua"; else rc="$VANILLA_RC"; fi
  # a failing rc would make awesome fall back to the stock one silently:
  # the bench must not load then, so the start check catches it
  cat >"$OUT/rc-$wm.lua" <<EOF
require("awful.remote")
dofile("$rc")
if "$wm" == "vimado" then assert(package.loaded["vimado"], "vimado did not load") end
dofile("$SRC/bin/bench-wm-ops.lua")
EOF
done

# ── per-WM lifecycle (our PIDs only: other sessions run the same rc.lua) ─────
XPID="" BPID="" APID="" WPID=""
BUS=""
stop_wm() {
  if [[ -n "$WPID" ]]; then
    kill "$WPID" 2>/dev/null || true
    wait "$WPID" 2>/dev/null || true
  fi
  if [[ -n "$APID" ]]; then
    kill "$APID" 2>/dev/null || true
    wait "$APID" 2>/dev/null || true
  fi
  if [[ -n "$XPID" ]]; then
    kill "$XPID" 2>/dev/null || true
    wait "$XPID" 2>/dev/null || true
  fi
  if [[ -n "$BPID" ]]; then
    kill "$BPID" 2>/dev/null || true
    wait "$BPID" 2>/dev/null || true
  fi
  APID="" XPID="" BPID="" WPID=""
  local _
  for _ in $(seq 40); do
    [[ -e "/tmp/.X11-unix/X${DISP#:}" ]] || return 0
    sleep 0.25
  done
  die "display $DISP did not go away"
}
trap 'stop_wm; rm -rf "$RUND"' EXIT
trap 'exit 130' INT TERM

# RSS guard: poll the nested awesome's VmRSS, keep the WM's peak in
# rss-<wm>.kib, SIGKILL it past RSS_MAX MiB and leave the reason in rss-killed
watch_rss() { # pid wm
  local pid="$1" wm="$2" max=$((RSS_MAX * 1024)) peak=0 rss
  [[ -e "$OUT/rss-$wm.kib" ]] && peak=$(<"$OUT/rss-$wm.kib")
  while rss=$(awk '/^VmRSS:/ { print $2 }' "/proc/$pid/status" 2>/dev/null) && [[ -n "$rss" ]]; do
    if ((rss > peak)); then
      peak=$rss
      printf '%s\n' "$peak" >"$OUT/rss-$wm.kib"
    fi
    if ((rss > max)); then
      kill -KILL "$pid" 2>/dev/null || true
      printf 'awesome (%s) passed the RSS guard: %d MiB > -M %d MiB; killed it\n' \
        "$wm" $((rss / 1024)) "$RSS_MAX" >"$OUT/rss-killed"
      return 0
    fi
    sleep 0.5
  done
}
check_rss() { [[ ! -e "$OUT/rss-killed" ]] || die "$(<"$OUT/rss-killed")"; }

# awesome-client into the nested WM; a failure after the guard fired names it
ac() {
  DBUS_SESSION_BUS_ADDRESS="$BUS" awesome-client "$1" >/dev/null || {
    check_rss
    die "awesome-client failed: $1"
  }
}

wait_for() { # file timeout_s
  local i
  for ((i = 0; i < $2 * 10; i++)); do
    [[ -e "$1" ]] && return 0
    check_rss
    sleep 0.1
  done
  die "timed out waiting for $1 (see $OUT/*.log)"
}

start_wm() { # wm run
  local wm="$1" run="$2" cwd
  rm -f "$OUT"/*.done
  DISPLAY="$HOST" Xephyr "$DISP" -ac -nolisten tcp -dpi "$DPI" -screen "$RES" \
    >"$OUT/xephyr-$wm.log" 2>&1 &
  XPID=$!
  wait_for "/tmp/.X11-unix/X${DISP#:}" 10
  BUS="unix:path=$RUND/bus-$wm"
  rm -f "$RUND/bus-$wm"
  dbus-daemon --session --nofork --nopidfile --address="$BUS" >/dev/null 2>&1 &
  BPID=$!
  wait_for "$RUND/bus-$wm" 10
  # vimado resolves vimado.* from ./ (bin/test-xephyr.sh); vanilla must not see it
  if [[ "$wm" == vimado ]]; then cwd="$SRC"; else cwd="$OUT"; fi
  local before=0
  [[ -e "$OUT/$wm.log" ]] && before=$(wc -l <"$OUT/$wm.log")
  (cd "$cwd" && exec env DISPLAY="$DISP" DBUS_SESSION_BUS_ADDRESS="$BUS" \
    BENCH_DIR="$OUT" BENCH_WM="$wm" VIMADO_SESSION=0 VIMADO_NESTED=1 \
    VIMADO_CONFIG="$ENVD/vimado-config.lua" SHELL=/bin/sh PATH="$ENVD/bin:$PATH" \
    XDG_CONFIG_HOME="$ENVD/config" XDG_DATA_HOME="$ENVD/data" \
    XDG_CACHE_HOME="$ENVD/cache" XDG_RUNTIME_DIR="$RUND" \
    "$AWESOME" -c "$OUT/rc-$wm.lua") >>"$OUT/awesome-$wm.log" 2>&1 &
  APID=$!
  watch_rss "$APID" "$wm" &
  WPID=$!
  local i
  for ((i = 0; i < 150; i++)); do
    [[ -e "$OUT/$wm.log" ]] && (($(wc -l <"$OUT/$wm.log") > before)) && break
    kill -0 "$APID" 2>/dev/null || check_rss
    kill -0 "$APID" 2>/dev/null || die "awesome ($wm) exited; see $OUT/awesome-$wm.log"
    sleep 0.1
  done
  ((i < 150)) || die "bench did not load in $wm (rc error? see $OUT/awesome-$wm.log)"
  echo "[$wm run $run] up (awesome $APID on $DISP)"
}

lua() { # code; tag to wait for; timeout
  rm -f "$OUT/$2.done"
  ac "$1"
  wait_for "$OUT/$2.done" "$3"
}

# key ops: name kinds seq... ; each WM's own bindings (stock rc / docs/KEYBINDINGS.md).
# layout_cycle last: a missed vimado switcher release leaves its grab up until
# the next key, which it swallows
key_ops() {
  if [[ "$1" == vimado ]]; then
    printf '%s\n' \
      'tag_nextprev tag super+j super+k' \
      'tag_index tag super+3 super+1' \
      'move_client move super+shift+2' \
      'focus focus super+l super+h' \
      'swap swap super+w,x super+w,shift+x' \
      'spawn_close manage,unmanage super+Return super+w,c' \
      'layout_cycle layout super+space'
  else
    printf '%s\n' \
      'tag_nextprev tag super+Right super+Left' \
      'tag_index tag super+3 super+1' \
      'move_client move super+shift+2' \
      'focus focus super+j super+k' \
      'swap swap super+shift+j super+shift+k' \
      'spawn_close manage,unmanage super+Return super+shift+c' \
      'layout_cycle layout super+space'
  fi
}

run_keys() { # wm phase rounds (one round presses each of an op's sequences once)
  local wm="$1" phase="$2" n="$3" name kinds seqs kl
  while read -r name kinds seqs; do
    # shellcheck disable=SC2206 # word-split the key sequences on purpose
    local seq=($seqs)
    kl="{\"${kinds//,/\",\"}\"}"
    ac "bench.arm($kl)"
    sleep 0.3
    DISPLAY="$DISP" "$OUT/bench-xprobe" -n "$((n * ${#seq[@]}))" -g 120 -t 3000 -H "$HOLD" "${seq[@]}" |
      while IFS=$'\t' read -r i s us; do
        printf 'key\t%s\t%s#%s:%s\t%s\t%s\t\t\n' "$phase" "$name" "$s" "${seq[$s]}" "$i" "$us"
      done >>"$OUT/$wm.tsv" || true
    ac 'bench.disarm()'
  done < <(key_ops "$wm")
}

has() { [[ ",$PHASES," == *",$1,"* ]]; }

bench_wm() {
  local wm="$1" run
  rm -f "$OUT/$wm.tsv" "$OUT/$wm.log" "$OUT/$wm"-prof-*.txt "$OUT/rss-$wm.kib"
  for ((run = 1; run <= RUNS; run++)); do
    start_wm "$wm" "$run"
    lua "bench.setup('setup', $LINES_, $PER)" setup 60
    # cold: keys first (the user's first press), then the API ops
    if has cold; then
      has keys && run_keys "$wm" cold 1
      lua "bench.run('cold', 'cold', 1, 0, 0.05)" cold 120
    fi
    ((run == 1)) || {
      stop_wm
      continue
    }
    if has warm; then
      echo "[$wm] warm api x$N"
      lua "bench.run('warm', 'warm', $N, 10, 0.05)" warm 1800
    fi
    if has keys; then
      echo "[$wm] warm keys x$NKEY"
      run_keys "$wm" warm "$NKEY"
    fi
    if has tail; then
      echo "[$wm] tail cpu"
      lua "bench.idle('idle', 5)" idle 30
      lua "bench.run('tail', 'tail', 20, 2, 0.02, nil, 0.35)" tail 600
    fi
    if has profile; then
      echo "[$wm] profile"
      lua "bench.profile('prof', 40, 0.35)" prof 1800
    fi
    if has idle; then
      echo "[$wm] idle cpu + sampler, ${IDLE}s each (after 60s to settle)"
      # startup's async work (app scan, first polls, font caches) would land
      # in the window
      sleep 60
      lua "bench.idle('idle', $IDLE)" idle "$((IDLE + 30))"
      lua "bench.idle_profile('iprof', $IDLE)" iprof "$((IDLE + 30))"
    fi
    stop_wm
  done
}

for wm in $WMS; do bench_wm "$wm"; done
{
  python3 "$SRC/bin/bench-wm-ops-summary.py" "$OUT"
  printf '\n## Peak RSS (guard -M %d MiB)\n\n' "$RSS_MAX"
  for wm in $WMS; do
    if [[ -e "$OUT/rss-$wm.kib" ]]; then
      printf -- '- %s: %d MiB\n' "$wm" $(($(<"$OUT/rss-$wm.kib") / 1024))
    fi
  done
} | tee "$OUT/summary.md"
echo "summary: $OUT/summary.md"
