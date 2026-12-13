#!/usr/bin/env bash
# spec/somewm/run.sh — boot vimado headless under somewm (make test-somewm, #216).
# somewm-client's headless test host, a private D-Bus and XDG_RUNTIME_DIR, no
# host display. Fails when vimado.setup errors or somewm falls back to another
# config; then opens the lazily built chrome and lists every widget Clay
# refuses (somewm draws no self-drawn widget), for the widget-port epic.
# SOMEWM_PREFIX: a somewm install prefix (bin/somewm, bin/somewm-client);
# without it both come from PATH.
set -euo pipefail

[[ -z ${VIMADO_TEST_BUS:-} ]] && VIMADO_TEST_BUS=1 exec dbus-run-session -- "$0" "$@"
# never reach the host's X or Wayland display
unset DISPLAY WAYLAND_DISPLAY VIMADO_NESTED

if [[ -n ${SOMEWM_PREFIX:-} ]]; then
  export PATH=$SOMEWM_PREFIX/bin:$PATH
fi
for b in somewm somewm-client; do
  command -v "$b" >/dev/null || {
    echo "ERROR: $b not found; build somewm v2.1.0 and set SOMEWM_PREFIX (CONTRIBUTING.md)" >&2
    exit 2
  }
done
export SOMEWM_BINARY
SOMEWM_BINARY=$(command -v somewm)

root=$(pwd)
tmp=$(mktemp -d)
chmod 700 "$tmp"
export XDG_RUNTIME_DIR=$tmp VIMADO_CONFIG=$tmp/config.lua VIMADO_SESSION=0
echo 'return {}' >"$VIMADO_CONFIG"
name=vimado-$$
log=$tmp/somewm-test/$name/log
cleanup() {
  somewm-client test stop --name "$name" >/dev/null 2>&1 || true
  rm -rf "$tmp"
}
trap cleanup EXIT

# eval's reply is "OK" then the value
ev() { somewm-client test eval --name "$name" "$1" | sed -n 2p; }

# $1: what failed; the log's Lua errors and its tail
die() {
  echo "FAIL $1"
  grep -E -A6 'error executing|luaA_dofunction|FATAL' "$log" 2>/dev/null | head -n 40 || tail -n 40 "$log"
  exit 1
}

# test start scans the log for FATAL itself (exit 5); a failing rc.lua is
# FATAL once somewm has no other config to fall back to
somewm-client test start --host headless --name "$name" --config "$root/rc.lua" ||
  die "somewm-client test start"
echo "ok   somewm $(ev 'return awesome.version') started"

# setup runs to the end: vimado loaded, a screen, no startup or runtime error
state=$(ev 'return tostring(package.loaded["vimado"] ~= nil) .. " " .. screen.count()')
[[ $state == "true "* && ${state#* } -ge 1 ]] || die "vimado not loaded (state: $state)"
grep -qE 'error executing|luaA_dofunction|stack traceback' "$log" && die "Lua error during setup"
echo "ok   vimado.setup ran on ${state#* } screen(s), empty desktop"

# the chrome vimado builds on demand; an error here is port work, not a boot failure
opened=0
for call in 'require("vimado.cmdpalette").open()' 'require("vimado.deskmenu").show()' \
  'require("vimado.layoutswitcher").open()' 'require("vimado.power").open()' \
  'require("vimado.osd").show("volume", 40, false)'; do
  r=$(ev "local ok, err = pcall(function() $call end) return ok and 'ok' or tostring(err)")
  if [[ $r == ok ]]; then
    opened=$((opened + 1))
  else
    echo "note $call: $r"
  fi
done
echo "ok   opened $opened on-demand chrome pieces"

# vimado/draw's primitives (#387) build and Clay keeps every one of them
# (eval takes one line)
probe='local ok, err = pcall(function() local wibox, d = require("wibox"), require("vimado.draw")
  _G.vimado_draw_probe = wibox{ width = 300, height = 40, visible = true, widget = wibox.widget{
    d.box(wibox.widget.textbox("box"), 4, "#000000"), d.dot{ size = 6, line = 1, color = "#000000" },
    d.rule{ color = "#000000", line = 1, height = 7, dash = { 3, 3 }, span = 40 },
    d.pictogram{ size = 14, unit = 28, paint = function(_, cr) cr:rectangle(2, 2, 24, 24); cr:stroke() end },
    d.spark{ n = 15, bar = 2, gap = 1, height = 12, color = "#000000", heights = function() return { 3, 12 } end },
    layout = wibox.layout.fixed.horizontal } } end) return ok and "ok" or tostring(err)'
r=$(ev "${probe//$'\n'/ }")
[[ $r == ok ]] || die "vimado.draw primitives: $r"
sleep 1
grep -q 'wibox\.clay: vimado\.draw' "$log" && die "Clay left a vimado.draw primitive out"
echo "ok   vimado.draw primitives pass Clay"

# Clay warns once per widget class; strip somewm's install path from the names
echo "-- Clay: refused widgets (left out of the tree)"
grep -o 'wibox\.clay: .* left out of the tree' "$log" | sed -E 's/^wibox\.clay: //; s/[^ ]*\.share\.somewm\.//; s/[^ ]*\.vimado\./vimado./' |
  sort -u || echo "(none)"
echo "-- Clay: other warnings"
grep -o 'wibox\.clay: .*' "$log" | grep -v 'left out of the tree' |
  sed -E 's/^wibox\.clay: //; s/[^ ]*\.share\.somewm\.//; s/[^ ]*\.vimado\./vimado./' | sort -u || echo "(none)"
