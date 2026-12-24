#!/usr/bin/env bash
# bin/bench-wm-ops.sh — window-management latency: vimado vs stock awesome 4.3
# and vivid (the user's previous setup, #514).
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
# idle (-i s of idle CPU, then -i s of the sampler: the polling cells; opt-in),
# felt (vimado only, #505: what a person feels, in a fresh vimado per -R start with
# the keyhint on, -a fake apps and lines 2-3 folded: launcher open / type /
# close, palette open / close, client mode enter / exit, j / k onto the fold,
# each timed from the key to the last repaint it set off (bench-xprobe -S);
# cold = a start's first press, warm = -f rounds, then -T awesome.restart()s
# to the last repaint of the new start; with profile, the sampler per scenario).
# RSS guard: a watcher kills the nested awesome past -M MiB resident and fails
# the run, before the host's OOM killer picks a victim; summary.md notes the peak.
# felt also times line switches (#749): line (mod+3 / mod+1) and line-next
# (mod+j / mod+k), with the fold scenario's folds open. -s desk: a desk-like
# scene instead of plain xterms: per line kittys (terminal = kitty, if
# installed) whose long program titles are set after they start, an xterm and
# two GUI-class clients (BenchGui: no terminal, so vimado's inset mat), the last
# floating and each line's last focus; minimap.cols 4 and labels where the
# checkout knows them; defaults -l 6 -c 7 -r 1920x1200. -F: the felt
# scenarios to run (comma list). The desk's mat also runs as felt focus
# (super+Tab off the mat and back) and resize (alt+hjkl), and BENCH_INSETS=0
# turns vimado's `insets` knob off, so the mat's cost reads against the same scene.
# -b somewm (#772): each WM under a headless somewm (somewm-client test start,
# as make test-somewm boots it) instead of Xephyr; Lua by somewm-client test
# eval, keys by bin/bench-wlprobe.c (a virtual keyboard), timed to the end of
# the last Lua pass and to the next frame somewm presented after it
# (ext-image-copy-capture-v1 presentation times): the felt tables' "pass" and
# the plain columns. The output is resized to -r with wlr-randr after start;
# -D is not applied (somewm's dpi, 96 at scale 1); vanilla is somewm's stock rc.
# Ink switches (#787): -I gives every line its own ink, so each line switch
# changes it. -X (desk): the apps that follow the ink run for real: kitty
# includes vimado.conf and vimado's SIGUSR1 reaches the nested awesome's kittys
# (only them), each line's tiled GUI client is a GTK3 window
# (bin/bench-gtk.py) and a nested xsettingsd is HUPed when vimado flips the
# slot; clients-vimado.tsv and summary.md add the CPU those clients (and
# xsettingsd) spend per felt scenario. -P: per-part in-process timing of an
# ink change (every ink subscriber, ink.set, wallpaper.set) into inkprobe.tsv.
#
# Usage: bin/bench-wm-ops.sh [-H :host] [-d :N] [-r WxH] [-D DPI] [-l lines]
#          [-c per_line] [-n iters] [-k key_rounds] [-R cold_starts]
#          [-w vimado|vanilla|vivid|both|all|LIST] [-o outdir] [-p phases] [-x hold_ms]
#          [-i idle_s] [-M rss_mib] [-f felt_rounds] [-T restarts] [-a apps]
#          [-s plain|desk] [-F felt_names] [-b x|somewm] [-I] [-X] [-P]
#   defaults: -H $DISPLAY -d :31 -r 1280x800 -D 96 -l 4 -c 3 -n 200 -k 100 -R 5
#             -w both -p cold,warm,keys,tail,profile,felt -x 40 (key hold, bench-xprobe -H)
#             -i 30 -M 1024 -f 30 -T 10 -a 2000 -s plain -F all -b x
#   -w takes one WM, the aliases both (vanilla vimado) and all (vanilla vimado
#   vivid), or a space/comma list; vivid is never in the aliases.
#   outdir defaults to a new mktemp dir; summary.md and *.tsv land there.
#   AWESOME (env): the awesome binary for every WM (default: awesome on PATH),
#   e.g. AWESOME=/opt/awesome-git/bin/awesome to compare builds.
#   BENCH_INSETS (env, desk): 0 turns vimado's `insets` knob off (no mat), so the
#   mat's cost reads against the same scene (default: vimado's own).
#   BENCH_KITTY (env, desk): 0 swaps the desk's kitty terminals for xterms (a
#   loaded host can drop a kitty before it maps, #749; default: kitty if on PATH).
#   VIMADO_SRC (env): the vimado checkout to bench (default: this one), e.g. a
#   worktree of an older commit; the bench files always come from this one.
#   VIVID_PATH (env): the vivid checkout, put on package.path/moonpath
#   (default: $HOME/dev/vivid). VIVID_RC (env): the vivid rc to load
#   (default: $VIVID_PATH/rc.vivid.lua).
#   SOMEWM_PREFIX (env): with -b somewm, a somewm install prefix (bin/somewm,
#   bin/somewm-client), as make test-somewm; empty uses PATH.
# Requires: a host X display, Xephyr, awesome 4.3, awesome-client, xterm,
# dbus-daemon, cc + libX11 + libXtst headers, python3. -b somewm: somewm,
# somewm-client, Xwayland (the xterms), wlr-randr, wayland-scanner,
# wayland-protocols, libwayland-client + libxkbcommon headers, no host display.
set -euo pipefail

SRC="$(cd "$(dirname "$0")/.." && pwd)"
VIMADO="${VIMADO_SRC:-$SRC}"
HOST="${DISPLAY:-}" DISP=":31" RES="" DPI=96
LINES_="" PER="" SCENE=plain FELT_ONLY=all N=200 NKEY=100 RUNS=5 WMS="both" OUT="" PHASES="cold,warm,keys,tail,profile,felt" HOLD=40 IDLE=30 RSS_MAX=1024
NFELT=30 NRESTART=10 NAPPS=2000 BACKEND=x INKS=0 EXTERNAL=0 INKPROBE=0
AWESOME="${AWESOME:-awesome}"
VANILLA_RC="${VANILLA_RC:-}"
VIVID_PATH="${VIVID_PATH:-$HOME/dev/vivid}"
VIVID_RC="${VIVID_RC:-$VIVID_PATH/rc.vivid.lua}"

usage() {
  sed -n '2,77p' "$0" | sed 's/^# \{0,1\}//'
  exit 2
}
while getopts "H:d:r:D:l:c:n:k:R:w:o:p:x:i:M:f:T:a:s:F:b:IXPh" opt; do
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
    f) NFELT="$OPTARG" ;;
    T) NRESTART="$OPTARG" ;;
    a) NAPPS="$OPTARG" ;;
    s) SCENE="$OPTARG" ;;
    F) FELT_ONLY="$OPTARG" ;;
    b) BACKEND="$OPTARG" ;;
    I) INKS=1 ;;
    X) EXTERNAL=1 ;;
    P) INKPROBE=1 ;;
    *) usage ;;
  esac
done

die() {
  printf 'bench-wm-ops: %s\n' "$*" >&2
  exit 1
}
case "$SCENE" in
  plain) : "${LINES_:=4}" "${PER:=3}" "${RES:=1280x800}" ;;
  desk) : "${LINES_:=6}" "${PER:=7}" "${RES:=1920x1200}" ;;
  *) die "bad -s '$SCENE' (plain|desk)" ;;
esac
[[ -r "$VIMADO/rc.lua" ]] || die "no rc.lua in VIMADO_SRC '$VIMADO'"
if [[ "$EXTERNAL" == 1 ]]; then
  [[ "$SCENE" == desk ]] || die "-X needs -s desk"
  [[ "$BACKEND" == x ]] || die "-X needs -b x (xsettingsd and the kittys run on X)"
  for cmd in kitty xsettingsd inotifywait pkill; do
    command -v "$cmd" >/dev/null || die "-X: missing dependency: $cmd"
  done
  python3 -c 'import gi; gi.require_version("Gtk", "3.0")' 2>/dev/null || die "-X: no GTK3 for python3 (python-gobject)"
fi
VIMADO="$(cd "$VIMADO" && pwd)"
# the desk's terminal: kitty, vimado's default, when there is one (BENCH_KITTY=0
# keeps xterms: a loaded host can drop a kitty before it maps, #749)
KITTY=0
if [[ "$SCENE" == desk ]] && command -v kitty >/dev/null && [[ "${BENCH_KITTY:-1}" != 0 ]]; then KITTY=1; fi
case "$BACKEND" in
  x)
    deps=(Xephyr "$AWESOME" awesome-client)
    : "${VANILLA_RC:=/etc/xdg/awesome/rc.lua}"
    ;;
  somewm)
    [[ -n "${SOMEWM_PREFIX:-}" ]] && PATH="$SOMEWM_PREFIX/bin:$PATH"
    deps=(somewm somewm-client Xwayland wlr-randr wayland-scanner)
    : "${VANILLA_RC:=/etc/xdg/somewm/rc.lua}"
    # every WM gets the one somewm; never the host's X or Wayland display
    export SOMEWM_BINARY
    SOMEWM_BINARY="$(command -v somewm || true)"
    unset WAYLAND_DISPLAY
    ;;
  *) die "bad -b '$BACKEND' (x|somewm)" ;;
esac
for cmd in "${deps[@]}" xterm dbus-daemon cc python3; do
  command -v "$cmd" >/dev/null || die "missing dependency: $cmd"
done
[[ "$BACKEND" == somewm || -n "$HOST" ]] || die "no host display: set DISPLAY or pass -H"
[[ "$LINES_" -ge 3 ]] || die "-l must be 3 or more (tag_index views line 3)"
[[ "$PER" -ge 2 ]] || die "-c must be 2 or more (focus and swap need a neighbour)"
# -w: one WM, both / all, or a space/comma list
case "$WMS" in
  both) WMS="vanilla vimado" ;;
  all) WMS="vanilla vimado vivid" ;;
  *) WMS="${WMS//,/ }" ;;
esac
for wm in $WMS; do
  case "$wm" in vimado | vanilla | vivid) ;; *) die "bad -w '$wm' (vimado|vanilla|vivid|both|all)" ;; esac
done
if [[ "$BACKEND" == x ]]; then
  [[ -e "/tmp/.X11-unix/X${DISP#:}" ]] && die "display $DISP is in use; pick another with -d"
fi
[[ "$RSS_MAX" =~ ^[0-9]+$ && "$RSS_MAX" -gt 0 ]] || die "-M must be a positive MiB count"
[[ -r "$VANILLA_RC" ]] || die "no stock rc.lua at $VANILLA_RC"
if [[ " $WMS " == *" vivid "* ]]; then
  [[ -r "$VIVID_RC" ]] || die "no vivid rc at $VIVID_RC (set VIVID_RC)"
  [[ -d "$VIVID_PATH" ]] || die "no vivid checkout at $VIVID_PATH (set VIVID_PATH)"
fi

[[ -n "$OUT" ]] || OUT="$(mktemp -d -t vimado-bench.XXXX)"
mkdir -p "$OUT"
OUT="$(cd "$OUT" && pwd)"
rm -f "$OUT/rss-killed"
if [[ "$BACKEND" == somewm ]]; then
  echo "output: $OUT (somewm $(pacman -Q somewm-git 2>/dev/null | cut -d' ' -f2 || echo '?'))"
else
  echo "output: $OUT ($("$AWESOME" --version | head -n 1))"
fi
# a shared host's load moves every number: summary.md notes it at both ends
LOAD0="$(cut -d' ' -f1-3 /proc/loadavg)"

# ── one-time scratch: probe binary, env dirs, configs ───────────────────────
if [[ "$BACKEND" == somewm ]]; then
  # the probe's protocols: the virtual keyboard (wlroots', vendored) and the
  # capture ones from wayland-protocols' staging
  proto="$OUT/proto"
  stg="$(pkg-config --variable=pkgdatadir wayland-protocols)/staging"
  mkdir -p "$proto"
  for x in "$SRC/bin/protocol/virtual-keyboard-unstable-v1.xml" \
    "$stg/ext-image-capture-source/ext-image-capture-source-v1.xml" \
    "$stg/ext-image-copy-capture/ext-image-copy-capture-v1.xml" \
    "$stg/ext-foreign-toplevel-list/ext-foreign-toplevel-list-v1.xml"; do
    [[ -r "$x" ]] || die "missing protocol $x (wayland-protocols)"
    n="$(basename "$x" .xml)"
    wayland-scanner client-header "$x" "$proto/$n-client-protocol.h"
    wayland-scanner private-code "$x" "$proto/$n-protocol.c"
  done
  cc -O2 -Wall -I"$proto" -o "$OUT/bench-wlprobe" "$SRC/bin/bench-wlprobe.c" "$proto"/*-protocol.c \
    -lwayland-client -lxkbcommon
else
  cc -O2 -Wall -o "$OUT/bench-xprobe" "$SRC/bin/bench-xprobe.c" -lX11 -lXtst
fi
ENVD="$OUT/env"
mkdir -p "$ENVD"/{config,data,cache,bin}
# vimado's runtime files (docstate) and the bus socket: never the real
# $XDG_RUNTIME_DIR; short, since a socket path must fit sun_path (108 bytes)
RUND="$(mktemp -d "${TMPDIR:-/tmp}/kbench.XXXX")"
# somewm-client keeps its test instances under the caller's XDG_RUNTIME_DIR
[[ "$BACKEND" == somewm ]] && export XDG_RUNTIME_DIR="$RUND"
# vimado's kitty sync would SIGUSR1 every kitty the user runs: no-op pkill;
# -X: only the kittys this bench started, told by BENCH_DIR in their
# environment (awesome's children are reparented, so no -P)
if [[ "$EXTERNAL" == 1 ]]; then
  cat >"$ENVD/bin/pkill" <<'SHIM'
#!/usr/bin/env bash
# vimado's `pkill -USR1 -u user -x kitty`, for this bench's kittys only
set -euo pipefail
for p in $(pgrep -u "$(id -u)" -x kitty); do
  if tr '\0' '\n' <"/proc/$p/environ" 2>/dev/null | grep -qxF "BENCH_DIR=$BENCH_DIR"; then
    kill -USR1 "$p" 2>/dev/null || true
  fi
done
SHIM
  mkdir -p "$ENVD/config/kitty"
  printf 'include vimado.conf\n' >"$ENVD/config/kitty/kitty.conf"
else
  printf '#!/bin/sh\nexit 0\n' >"$ENVD/bin/pkill"
fi
chmod +x "$ENVD/bin/pkill"
# defaults only, same terminal as the stock rc; the felt starts show the keyhint
if [[ "$SCENE" == plain ]]; then
  printf 'return { terminal = "xterm", keyhint = os.getenv("BENCH_FELT") == "1" }\n' >"$ENVD/vimado-config.lua"
else
  # the desk: kitty as the terminal, wider minimap rows and labels, each knob
  # only where the checkout has it (an unknown key fails the config, and
  # older commits are benched with this same file)
  term=xterm
  [[ "$KITTY" == 1 ]] && term=kitty
  cat >"$ENVD/vimado-config.lua" <<EOF
local d = require("vimado.defaults")
local mm = { labels = { { class = "BenchGui", label = "Gu" } } }
if d.minimap.cols ~= nil then mm.cols = 4 end
if pcall(require, "vimado.termname") then table.insert(mm.labels, { program = "nvim", label = "nv" }) end
-- BENCH_INSETS=0 (desk only): the mat's cost without the mat (#796). Set only
-- where the checkout has the knob: an unknown key would fail an older config.
local insets
if d.insets ~= nil and os.getenv("BENCH_INSETS") == "0" then insets = false end
return { terminal = "$term", keyhint = os.getenv("BENCH_FELT") == "1", minimap = mm, insets = insets }
EOF
fi
# the felt starts' long app list: their own XDG_DATA_HOME, so the other phases'
# startup scan stays as it was
mkdir -p "$ENVD/felt-data/applications"
for ((i = 1; i <= NAPPS; i++)); do
  printf '[Desktop Entry]\nType=Application\nName=Bench App %04d\nExec=true\n' "$i" \
    >"$ENVD/felt-data/applications/bench-$i.desktop"
done

for wm in $WMS; do
  # a failing rc would make awesome fall back to the stock one silently:
  # the bench must not load then, so the start check catches it
  if [[ "$wm" == vivid ]]; then
    cat >"$OUT/rc-$wm.lua" <<EOF
require("awful.remote")
require("moonscript")
local vp = os.getenv("VIVID_PATH")
if vp and vp ~= "" then
  package.moonpath = vp .. "/?.moon;" .. vp .. "/?/init.moon;" .. (package.moonpath or "")
  package.path = vp .. "/?.lua;" .. vp .. "/?/init.lua;" .. package.path
end
dofile("$VIVID_RC")
assert(package.loaded["vivid"], "vivid did not load")
dofile("$SRC/bin/bench-wm-ops.lua")
EOF
    continue
  fi
  if [[ "$wm" == vimado ]]; then rc="$VIMADO/rc.lua"; else rc="$VANILLA_RC"; fi
  cat >"$OUT/rc-$wm.lua" <<EOF
require("awful.remote")
dofile("$rc")
if "$wm" == "vimado" then assert(package.loaded["vimado"], "vimado did not load") end
dofile("$SRC/bin/bench-wm-ops.lua")
EOF
done

# ── per-WM lifecycle (our PIDs only: other sessions run the same rc.lua) ─────
XPID="" BPID="" APID="" WPID="" SPID="" IPID="" RPID=""
BUS="" NAME="" KRUN="" KWAYLAND=""
stop_wm() {
  stop_xsettings
  if [[ -n "$NAME" ]]; then
    # the test host's log goes with its runtime dir: keep it
    cp "$RUND/somewm-test/$NAME/log" "$OUT/somewm-$NAME.log" 2>/dev/null || true
    somewm-client test stop --name "$NAME" >/dev/null 2>&1 || true
    local _
    for _ in $(seq 40); do
      kill -0 "$APID" 2>/dev/null || break
      sleep 0.25
    done
    NAME="" APID=""
  fi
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
  [[ "$BACKEND" == x ]] || return 0
  local _
  for _ in $(seq 40); do
    [[ -e "/tmp/.X11-unix/X${DISP#:}" ]] || return 0
    sleep 0.25
  done
  die "display $DISP did not go away"
}
# -X: the nested session's xsettingsd on vimado's conf, HUPed when vimado
# writes it (vimado's own push goes through the user manager, which a nested
# vimado leaves alone)
start_xsettings() {
  local conf="$RUND/vimado/xsettingsd.conf"
  wait_for "$conf" 30
  DISPLAY="$DISP" xsettingsd -c "$conf" >>"$OUT/xsettingsd.log" 2>&1 &
  SPID=$!
  rm -f "$RUND/xs.fifo"
  mkfifo "$RUND/xs.fifo"
  inotifywait -q -m -e close_write,moved_to --format '%f' "$RUND/vimado" >"$RUND/xs.fifo" 2>/dev/null &
  IPID=$!
  while read -r f; do
    if [[ "$f" == xsettingsd.conf ]]; then kill -HUP "$SPID" 2>/dev/null || true; fi
  done <"$RUND/xs.fifo" &
  RPID=$!
}
stop_xsettings() {
  local p
  for p in "$IPID" "$RPID" "$SPID"; do
    [[ -n "$p" ]] || continue
    kill "$p" 2>/dev/null || true
    wait "$p" 2>/dev/null || true
  done
  IPID="" RPID="" SPID=""
}
# CPU ms the nested awesome's clients and xsettingsd used: every process
# but awesome with this bench's BENCH_DIR in its environment (awesome's
# children are reparented, so no tree walk). Live ones only: a client that
# exits takes its ticks along. Prints: all kitty gtk xsettingsd (ms)
clients_ms() {
  python3 - "$OUT" "$APID" "${SPID:-0}" <<'PY'
import os, sys
want = b"BENCH_DIR=" + sys.argv[1].encode()
skip, extra = int(sys.argv[2]), int(sys.argv[3])
tot = {"kitty": 0, "gtk": 0, "xsettingsd": 0, "all": 0}
for d in os.listdir("/proc"):
    if not d.isdigit() or int(d) == skip:
        continue
    try:
        if int(d) != extra and want not in open(f"/proc/{d}/environ", "rb").read().split(b"\0"):
            continue
        st = open(f"/proc/{d}/stat").read()
    except OSError:
        continue
    comm = st[st.index("(") + 1 : st.rindex(")")]
    f = st[st.rindex(")") + 2 :].split()
    t = int(f[11]) + int(f[12])
    tot["all"] += t
    if comm == "kitty":
        tot["kitty"] += t
    elif comm == "xsettingsd":
        tot["xsettingsd"] += t
    elif b"bench-gtk.py" in open(f"/proc/{d}/cmdline", "rb").read():
        tot["gtk"] += t
ms = 1000 / os.sysconf("SC_CLK_TCK")
print(*(round(tot[k] * ms) for k in ("all", "kitty", "gtk", "xsettingsd")))
PY
}
# env/ (scratch XDG dirs, kitty's and GTK's caches) is ~11 MB a run and no use
# after it; on a tmpfs /tmp a series of runs fills it
trap 'stop_wm; rm -rf "$RUND" "$ENVD"' EXIT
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

# awesome-client into the nested WM (somewm: test eval); a failure after the
# guard fired names it
ac() {
  if [[ "$BACKEND" == somewm ]]; then
    somewm-client test eval --name "$NAME" "$1" >/dev/null || {
      check_rss
      die "somewm-client test eval failed: $1"
    }
    return 0
  fi
  DBUS_SESSION_BUS_ADDRESS="$BUS" awesome-client "$1" >/dev/null || {
    check_rss
    die "awesome-client failed: $1"
  }
}
# a value from the nested somewm (eval's reply is "OK", then it)
ev() { somewm-client test eval --name "$NAME" "$1" | sed -n 2p; }

wait_for() { # file timeout_s
  local i
  for ((i = 0; i < $2 * 10; i++)); do
    [[ -e "$1" ]] && return 0
    check_rss
    sleep 0.1
  done
  die "timed out waiting for $1 (see $OUT/*.log)"
}

# the WM under a headless somewm: its own bus as under Xephyr, the test host's
# own runtime dir and Wayland display (KRUN, KWAYLAND: the probe's)
start_somewm() { # wm run data felt
  local wm="$1" run="$2" data="$3" felt="$4" cwd
  BUS="unix:path=$RUND/bus-$wm"
  rm -f "$RUND/bus-$wm"
  dbus-daemon --session --nofork --nopidfile --address="$BUS" >/dev/null 2>&1 &
  BPID=$!
  wait_for "$RUND/bus-$wm" 10
  if [[ "$wm" == vimado ]]; then cwd="$VIMADO"; else cwd="$OUT"; fi
  local before=0
  [[ -e "$OUT/$wm.log" ]] && before=$(wc -l <"$OUT/$wm.log")
  NAME="kbench-$wm-$$"
  (cd "$cwd" && exec env DBUS_SESSION_BUS_ADDRESS="$BUS" \
    BENCH_DIR="$OUT" BENCH_WM="$wm" BENCH_FELT="$felt" BENCH_LINES="$LINES_" BENCH_SCENE="$SCENE" BENCH_KITTY="$KITTY" \
    BENCH_BACKEND=somewm VIMADO_SESSION=0 \
    VIMADO_CONFIG="$ENVD/vimado-config.lua" SHELL=/bin/sh PATH="$ENVD/bin:$PATH" \
    XDG_CONFIG_HOME="$ENVD/config" XDG_DATA_HOME="$data" \
    XDG_CACHE_HOME="$ENVD/cache" XDG_RUNTIME_DIR="$RUND" \
    somewm-client test start --host headless --name "$NAME" --config "$OUT/rc-$wm.lua") \
    >>"$OUT/somewm-$wm.log" 2>&1 || die "somewm-client test start ($wm); see $OUT/somewm-$wm.log"
  APID="$(ev 'return io.open("/proc/self/stat"):read("*l"):match("^%d+")')"
  [[ "$APID" =~ ^[0-9]+$ ]] || die "no somewm pid ($wm): '$APID'"
  watch_rss "$APID" "$wm" &
  WPID=$!
  KRUN="$(ev 'return os.getenv("XDG_RUNTIME_DIR")')"
  KWAYLAND="$(ev 'return os.getenv("WAYLAND_DISPLAY")')"
  local i
  for ((i = 0; i < 150; i++)); do
    [[ -e "$OUT/$wm.log" ]] && (($(wc -l <"$OUT/$wm.log") > before)) && break
    kill -0 "$APID" 2>/dev/null || check_rss
    kill -0 "$APID" 2>/dev/null || die "somewm ($wm) exited; see $RUND/somewm-test/$NAME/log"
    sleep 0.1
  done
  ((i < 150)) || die "bench did not load in $wm (rc error? see $RUND/somewm-test/$NAME/log)"
  # the headless output starts at 1280x720: -r, at 60 Hz like a desk monitor
  XDG_RUNTIME_DIR="$KRUN" WAYLAND_DISPLAY="$KWAYLAND" wlr-randr --output HEADLESS-1 \
    --custom-mode "${RES}@60Hz" || die "wlr-randr could not set $RES"
  sleep 1
  echo "[$wm run $run] up (somewm $APID, $(ev 'local g = screen.primary.geometry return g.width .. "x" .. g.height'))"
}

# the key probe: XTEST on the Xephyr display, or the virtual keyboard into
# the somewm test host (its marks file, and frames: 5 columns)
probe() {
  if [[ "$BACKEND" == somewm ]]; then
    XDG_RUNTIME_DIR="$KRUN" WAYLAND_DISPLAY="$KWAYLAND" "$OUT/bench-wlprobe" -m "$OUT/marks" "$@"
  else
    DISPLAY="$DISP" "$OUT/bench-xprobe" "$@"
  fi
}

start_wm() { # wm run [felt]
  local wm="$1" run="$2" felt="${3:-0}" cwd data="$ENVD/data"
  [[ "$felt" == 1 ]] && data="$ENVD/felt-data"
  rm -f "$OUT"/*.done
  if [[ "$BACKEND" == somewm ]]; then
    start_somewm "$wm" "$run" "$data" "$felt"
    return 0
  fi
  DISPLAY="$HOST" Xephyr "$DISP" -ac -nolisten tcp -dpi "$DPI" -screen "$RES" \
    >"$OUT/xephyr-$wm.log" 2>&1 &
  XPID=$!
  wait_for "/tmp/.X11-unix/X${DISP#:}" 10
  BUS="unix:path=$RUND/bus-$wm"
  rm -f "$RUND/bus-$wm"
  dbus-daemon --session --nofork --nopidfile --address="$BUS" >/dev/null 2>&1 &
  BPID=$!
  wait_for "$RUND/bus-$wm" 10
  # vimado resolves vimado.* from ./ (bin/test-xephyr.sh); the others must not see it
  if [[ "$wm" == vimado ]]; then cwd="$VIMADO"; else cwd="$OUT"; fi
  local before=0
  [[ -e "$OUT/$wm.log" ]] && before=$(wc -l <"$OUT/$wm.log")
  (cd "$cwd" && exec env DISPLAY="$DISP" DBUS_SESSION_BUS_ADDRESS="$BUS" \
    BENCH_DIR="$OUT" BENCH_WM="$wm" BENCH_FELT="$felt" BENCH_LINES="$LINES_" BENCH_SCENE="$SCENE" BENCH_KITTY="$KITTY" BENCH_INSETS="${BENCH_INSETS:-1}" VIMADO_SESSION=0 VIMADO_NESTED=1 \
    BENCH_SRC="$SRC" BENCH_INKS="$INKS" BENCH_EXTERNAL="$EXTERNAL" BENCH_INKPROBE="$INKPROBE" \
    VIVID_PATH="$VIVID_PATH" VIVID_RC="$VIVID_RC" \
    VIMADO_CONFIG="$ENVD/vimado-config.lua" SHELL=/bin/sh PATH="$ENVD/bin:$PATH" \
    XDG_CONFIG_HOME="$ENVD/config" XDG_DATA_HOME="$data" \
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
  [[ "$EXTERNAL" == 1 && "$wm" == vimado ]] && start_xsettings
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
  elif [[ "$1" == vivid ]]; then
    # vivid's own bindings (rc.custom.lua); layout_cycle has none (mod+space
    # is commented out), so it is left to the api layer
    printf '%s\n' \
      'tag_nextprev tag super+Right super+Left' \
      'tag_index tag super+3 super+1' \
      'move_client move super+shift+2' \
      'focus focus alt+Tab super+shift+Tab' \
      'swap swap super+shift+k super+shift+j' \
      'spawn_close manage,unmanage super+Return super+shift+c'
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
    probe -n "$((n * ${#seq[@]}))" -g 120 -t 3000 -H "$HOLD" "${seq[@]}" |
      while IFS=$'\t' read -r i s us first pass; do
        printf 'key\t%s\t%s#%s:%s\t%s\t%s\t\t\t%s\t%s\n' "$phase" "$name" "$s" "${seq[$s]}" "$i" "$us" "${first:-}" "${pass:-}"
      done >>"$OUT/$wm.tsv" || true
    ac 'bench.disarm()'
  done < <(key_ops "$wm")
}

# felt scenarios (vimado's keys): name seq... ; each round presses every seq
# once, in order, so a scenario ends where it began. launcher first: a start's
# first press of it is the cold one
felt_ops() {
  {
    printf '%s\n' \
      'launcher super+r b BackSpace Escape' \
      'palette super+shift+semicolon Escape' \
      'launcher-type super+r b r o w Escape' \
      'palette-type super+shift+semicolon b r o w Escape' \
      'mode super+z Escape' \
      'fold super+j super+k' \
      'line super+3 super+1' \
      'line-next super+j super+k'
    # the desk's inset mat (#796): `super+Tab` to the last tiled client and
    # back (focus_back), and alt+hjkl the floating GUI client's resize, each
    # timed; only the desk has a mat to focus, and neither key opens a mode
    if [[ "$SCENE" == desk ]]; then
      printf '%s\n' \
        'focus super+Tab' \
        'resize super+alt+l super+alt+h'
    fi
  } |
    if [[ "$FELT_ONLY" == all ]]; then cat; else grep -E "^(${FELT_ONLY//,/|}) "; fi
}

run_felt() { # wm phase rounds [profile]
  local wm="$1" phase="$2" n="$3" prof="${4:-false}" name seqs
  while read -r name seqs; do
    # shellcheck disable=SC2206 # word-split the key sequences on purpose
    local seq=($seqs)
    ac "bench.felt_arm('$name', $prof, '$phase')"
    sleep 0.3
    local c0 c1 a0 i
    read -r -a c0 <<<"$(clients_ms)"
    a0=$(awk '{ print $14 + $15 }' "/proc/$APID/stat")
    # -S 150: a pass more than 150 ms after the last one is not the key's
    # (vimado's polling cells repaint every second or more); -g leaves them room
    probe -n "$((n * ${#seq[@]}))" -g 250 -t 3000 -H "$HOLD" -S 150 "${seq[@]}" |
      while IFS=$'\t' read -r i s us first pass; do
        printf 'felt\t%s\t%s#%s:%s\t%s\t%s\t\t\t%s\t%s\n' "$phase" "$name" "$s" "${seq[$s]}" "$i" "$us" "${first:-}" "${pass:-}"
      done >>"$OUT/$wm.tsv" || true
    # the debounced syncs (150 ms) and the apps' repaints after the last key
    sleep 0.5
    read -r -a c1 <<<"$(clients_ms)"
    # phase, scenario, presses, awesome ms, clients ms: all, kitty, gtk, xsettingsd
    {
      printf '%s\t%s\t%s\t%s' "$phase" "$name" "$((n * ${#seq[@]}))" \
        "$((($(awk '{ print $14 + $15 }' "/proc/$APID/stat") - a0) * 1000 / $(getconf CLK_TCK)))"
      for i in 0 1 2 3; do printf '\t%s' "$((c1[i] - c0[i]))"; done
      printf '\n'
    } >>"$OUT/clients-$wm.tsv"
    ac 'bench.felt_disarm()'
  done < <(felt_ops)
}

has() { [[ ",$PHASES," == *",$1,"* ]]; }

# a fresh vimado per start, the keyhint on and the long app list: cold felt
# keys every start; the first also runs the warm rounds, the restarts and the
# sampler
bench_felt() {
  local wm=vimado run i
  for ((run = 1; run <= RUNS; run++)); do
    start_wm "$wm" "felt $run" 1
    lua "bench.setup('setup', $LINES_, $PER)" setup 120
    lua "bench.felt_setup('fsetup')" fsetup 30
    run_felt "$wm" cold 1
    if ((run == 1)); then
      echo "[$wm] felt keys x$NFELT"
      run_felt "$wm" warm "$NFELT"
      echo "[$wm] restart x$NRESTART"
      for ((i = 1; i <= NRESTART; i++)); do
        rm -f "$OUT/restart.done"
        ac "bench.restart($i)"
        wait_for "$OUT/restart.done" 60
        sleep 0.5
      done
      if has profile; then
        echo "[$wm] felt profile"
        run_felt "$wm" profile 15 true
      fi
    fi
    stop_wm
  done
}

bench_wm() {
  local wm="$1" run
  rm -f "$OUT/$wm.tsv" "$OUT/$wm.log" "$OUT/$wm"-prof-*.txt "$OUT/rss-$wm.kib" "$OUT/clients-$wm.tsv" "$OUT/inkprobe.tsv"
  [[ "$wm" == vimado ]] && has felt && bench_felt
  # felt alone: no other phase needs the plain starts
  [[ ",$PHASES," =~ ,(cold|warm|keys|tail|profile|idle|scroll), ]] || return 0
  for ((run = 1; run <= RUNS; run++)); do
    start_wm "$wm" "$run"
    lua "bench.setup('setup', $LINES_, $PER)" setup 120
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
    if has scroll && [[ "$wm" == vimado ]]; then
      echo "[$wm] scroll vs tile x$N"
      lua "bench.scroll_bench('scroll', 'scroll', $N, 10, 0.05)" scroll 1800
      echo "[$wm] idle: tile visible vs scroll parked, ${IDLE}s each"
      lua "bench.tile_idle('tile_idle', $IDLE)" tile_idle "$((IDLE + 30))"
      lua "bench.scroll_idle('scroll_idle', $IDLE)" scroll_idle "$((IDLE + 30))"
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
  if [[ -s "$OUT/clients-vimado.tsv" ]]; then
    printf '\n## felt: CPU per press, ms (warm; clients: the processes this bench started, but awesome)\n\n'
    printf '| scenario | presses | awesome | clients | kitty | gtk | xsettingsd |\n|---|---|---|---|---|---|---|\n'
    awk -F'\t' '$1 == "warm" && $3 > 0 {
      printf "| %s | %d | %.1f | %.1f | %.1f | %.1f | %.1f |\n", $2, $3, $4 / $3, $5 / $3, $6 / $3, $7 / $3, $8 / $3
    }' "$OUT/clients-vimado.tsv"
  fi
  if [[ -s "$OUT/inkprobe.tsv" ]]; then
    printf '\n## ink probe: in-process CPU ms (os.clock), warm rounds, summed over the presses\n\n'
    printf '| scenario | part | calls | ms |\n|---|---|---|---|\n'
    awk -F'\t' '$1 == "warm"' "$OUT/inkprobe.tsv" | sort -t$'\t' -k2,2 -k5,5gr |
      awk -F'\t' '{ printf "| %s | %s | %d | %.2f |\n", $2, $3, $4, $5 }'
  fi
  printf '\n## Scene\n\n- %s on %s: %s lines x %s, %s @ %s dpi, kitty %s, inks %s, external %s, vimado %s (%s)\n' \
    "$SCENE" "$BACKEND" "$LINES_" "$PER" "$RES" "$DPI" "$KITTY" "$INKS" "$EXTERNAL" "$VIMADO" "$(git -C "$VIMADO" rev-parse --short HEAD 2>/dev/null || echo '?')"
  printf -- '- load average (1 5 15 min, %d cores): start %s, end %s\n' "$(nproc)" "$LOAD0" "$(cut -d' ' -f1-3 /proc/loadavg)"
  printf '\n## Peak RSS (guard -M %d MiB)\n\n' "$RSS_MAX"
  for wm in $WMS; do
    if [[ -e "$OUT/rss-$wm.kib" ]]; then
      printf -- '- %s: %d MiB\n' "$wm" $(($(<"$OUT/rss-$wm.kib") / 1024))
    fi
  done
} | tee "$OUT/summary.md"
echo "summary: $OUT/summary.md"
