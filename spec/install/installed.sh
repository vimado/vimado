#!/usr/bin/env bash
# spec/install/installed.sh — runs inside spec/install/system.sh's sandbox, or a package's container
# (package-lib.sh): vimado is installed in a read-only /usr, HOME is empty, and there is no checkout and
# no git repository. SHOT=path takes a screenshot of the first session (maim).
set -euo pipefail

root=/usr/share/vimado
log=/tmp/awesome.log
sock=/run/user/vimado/mcp-1.sock
# shellcheck source=spec/mcp/integration/proto.sh
source /run/t/proto.sh
export DISPLAY=:1 VIMADO_SESSION=0
unset VIMADO_CONFIG

Xvfb :1 -ac -screen 0 1400x900x24 >/tmp/xvfb.log 2>&1 &
until xdotool getmouselocation >/dev/null 2>&1; do sleep 0.1; done

# wait_for SECONDS COMMAND...
wait_for() {
  local i n=$1
  shift
  for ((i = 0; i < n * 10; i++)); do
    "$@" >/dev/null 2>&1 && return 0
    sleep 0.1
  done
  return 1
}
lua() { awesome-client "$1" 2>&1 | sed -n 's/^ *string "\(.*\)"$/\1/p'; }
answers() { [[ "$(lua 'return "up"')" == up ]]; }
# start and stop as a display manager does: by the session entry's Exec
start() {
  local exec
  exec=$(sed -n 's/^Exec=//p' /usr/share/xsessions/vimado.desktop)
  "$exec" >"$log" 2>&1 &
  wm=$!
  wait_for 15 answers || {
    echo "FAIL vimado never answered"
    tail -n 20 "$log"
    exit 1
  }
  sleep 1
}
stop() {
  kill "$wm" 2>/dev/null || true
  wait "$wm" 2>/dev/null || true
}
# awesome's own errors and warnings, minus the sandbox's: Xvfb has no DPMS, and there is no system bus
clean_log() {
  local out
  out=$(grep -iE 'error|traceback|warning|^[0-9: -]+[EW]: |read-only' "$log" | grep -vE 'no DPMS|D-Bus system bus') || return 0
  echo "$out"
  return 1
}
hashes() { (cd "$HOME/.config/awesome" && find . -type f -exec sha256sum {} + | sort); }

check "/usr is read-only" bash -c '! touch /usr/share/vimado/x 2>/dev/null'
check "vimado --version" test "$(vimado --version)" = "vimado $(sed -n 's/^return "\(.*\)"$/\1/p' "$root/vimado/version.lua")"
units_ok() { # a program that isn't installed here is no fault of the unit's
  local out
  out=$(systemd-analyze --user verify /usr/lib/systemd/user/vimado-*.{service,target} 2>&1 | grep -v 'is not executable: No such file') || return 0
  echo "$out"
  return 1
}
check "systemd takes the units" units_ok
twin="/usr/lib/systemd/user/app-$(systemd-escape nm-applet)@autostart.service.d/vimado.conf"
check "the autostart drop-in has systemd's name for the app" test -f "$twin"
check "fontconfig finds the bundled fonts" test "$(fc-match -f '%{file}' 'Caveat Brush')" = /usr/share/fonts/vimado/CaveatBrush-Regular.ttf

echo "-- an empty home"
start
eq "it runs from the installed tree" "$(lua 'return require("vimado.config").root')" "$root/"
eq "the bar is up" "$(lua 'return tostring(#drawin.get() > 0)')" true
eq "the desktop is named" "$(tr '\0' '\n' <"/proc/$wm/environ" | sed -n 's/^XDG_CURRENT_DESKTOP=//p')" awesome:vimado
check "no errors in the log" clean_log
[[ -z ${SHOT:-} ]] || maim "$SHOT"
stop
check "no config was written" test ! -e "$HOME/.config/vimado" -a ! -e "$HOME/.config/awesome"

echo "-- with an awesome config and the per-user files"
mkdir -p "$HOME/.config/awesome/vimado"
echo 'error("the awesome config must not load")' | tee "$HOME/.config/awesome/rc.lua" "$HOME/.config/awesome/theme.lua" \
  "$HOME/.config/awesome/vimado/init.lua" >/dev/null
before=$(hashes)
vimado setup >/tmp/setup.log
check "kitty's themes link into /usr" test "$(readlink "$HOME/.config/kitty/themes/vimado-manga-kami.conf")" = "$root/kitty/vimado-manga-kami.conf"
echo 'return { mcp = true, modal = true, terminal = "xterm" }' >"$HOME/.config/vimado/config.lua"
start
wait_for 5 test -S "$sock" || fail "the MCP socket never appeared"
docs() {
  local uri
  req 2 resources/read '{"uri":"vimado://tokens"}'
  call 3 session_state
  call 4 vimado_state
  local n=10
  for uri in mcp CONFIG CUSTOMIZING API; do
    req "$n" resources/read "{\"uri\":\"vimado://docs/$uri.md\"}"
    n=$((n + 1))
  done
}
session docs /tmp/mcp.jsonl
check "MCP serves the tokens" jq -e '.result.contents[0].text | fromjson | length > 0' <<<"$(r 2)" >/dev/null
for n in 10 11 12 13; do
  check "MCP serves $(r $n | jq -r '.result.contents[0].uri')" jq -e '.result.contents[0].text | length > 1000' <<<"$(r $n)" >/dev/null
done
# no user manager in here: asking it for the units it found is what fails ("to connect", or "to get properties"
# where D-Bus tries to start one); none found gives an empty list
eq "session_state finds the units" "$(text 3 | jq -r '.systemd.error // .systemd.units | tostring | .[:9]')" "Failed to"
eq "vimado_state has the version" "vimado $(text 4 | jq -r .version)" "$(vimado --version)"
eq "help finds every doc" "$(lua 'local h, c = require("vimado.help"), require("vimado.config")
  local found = h.list(c.root, function(p) local f = io.open(p); if f then f:close() end; return f ~= nil end)
  return #found == #h.DOCS and "all" or "only " .. #found')" all
lua 'local h, c = require("vimado.help"), require("vimado.config")
  require("vimado.modes.cmd").open_doc(h.list(c.root, function() return true end)[1].path); return ""' >/dev/null
readme_open() { [[ "$(pgrep -af less)" == *"$root/README.md"* ]]; }
check "help opens the README" wait_for 5 readme_open
check "no errors in the log" clean_log
stop

echo "-- the tutor"
vimado tutor >/tmp/tutor.log 2>&1 &
check "a lesson sets up" wait_for 20 grep -qE '^vimado: tutor: [a-z]+ ready' /tmp/tutor.log
log=/tmp/tutor.log
check "no errors in its log" clean_log

vimado setup --undo >/dev/null
check "undo keeps the edited config.lua" test -f "$HOME/.config/vimado/config.lua"
check "undo removes the rest" test ! -e "$HOME/.config/kitty" -a ! -e "$HOME/.config/environment.d"
check "the awesome config is as it was" test "$(hashes)" = "$before"

finish
