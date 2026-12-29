#!/usr/bin/env bash
# spec/mcp/integration/run_firststart.sh — what a first start shows: the empty desktop's card holds its
# whole text at a DPI where 2 * dpx(14) is not dpx(28) (100), in both skins and every density, and toasts
# opened before the bars exist end up below them.
# make test-integration-mcp runs it, on a 100-dpi screen.
set -euo pipefail

# shellcheck source=spec/private_session.sh
source "$(dirname "$0")/../../private_session.sh"
unset VIMADO_NESTED

# shellcheck source=spec/mcp/integration/lib.sh
source "$(dirname "$0")/lib.sh"

out=$log # what finish prints after a failure
lua() { awesome-client "$1" 2>&1 | sed -n 's/^ *string "\(.*\)"$/\1/p'; }

# the card's textboxes as last drawn; "hidden" when the card isn't up
card='local w = screen[1]._decor.wiboxes; w = w[#w]
  if not w.visible then return "hidden" end
  local n, cut = 0, 0
  for _, c in ipairs(w.widget.widget.children) do
    local l = c._private.layout
    if l then n = n + 1; if l:is_ellipsized() then cut = cut + 1 end end
  end
  return n .. " lines, " .. cut .. " cut"'
# each top-right toast, oldest first: its distance to where the workarea says it goes
toasts='local n, s, out = require("naughty"), screen[1], {}
  local wa, pad = s.workarea, n.config.padding
  local y = wa.y + pad
  for i, t in ipairs(n.notifications[s].top_right) do
    local g = t.box:geometry()
    out[i] = (g.x + g.width - (wa.x + wa.width - pad)) .. "," .. (g.y - y)
    y = y + g.height + n.config.spacing
  end
  return (wa.y > 0 and "bar " or "no bar ") .. table.concat(out, " ")'

# first_start NAME CONFIG_LUA TOASTS: TOASTS is what startup leaves on screen
first_start() {
  echo "$2" >"$VIMADO_CONFIG"
  "$AWESOME" -c "$root/rc.lua" >"$log" 2>&1 &
  awesome_pid=$!
  pids=("$awesome_pid")
  for _ in $(seq 100); do
    [[ "$(lua 'return "up"')" == up ]] && break
    sleep 0.1
  done
  sleep 0.5
  eq "$1: runs" "$(lua 'local c = require("vimado.config") return c.theme .. " " .. c.density')" "$1"
  eq "$1: the card shows its whole text" "$(lua "$card")" "2 lines, 0 cut"
  eq "$1: the startup toasts are below the bar" "$(lua "$toasts")" "bar $3"
  lua 'require("naughty").notify{ title = "later", text = "later" } return ""' >/dev/null
  eq "$1: a later toast stacks under them" "$(lua "$toasts")" "bar $3 0,0"
  kill "$awesome_pid"
  wait "$awesome_pid" 2>/dev/null || true
}
for theme in manga-kami nahui-midnight; do
  for density in normal touch tv; do
    first_start "$theme $density" "return { theme = '$theme', density = '$density' }" "0,0"
  done
done
# a refused config runs the defaults, and its warning is a toast that stays until it is clicked
first_start "manga-kami normal" "return { no_such_knob = 1 }" "0,0 0,0"

finish
