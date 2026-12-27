#!/usr/bin/env bash
# spec/somewm/run.sh — boot vimado headless under somewm (make test-somewm, #216).
# somewm-client's headless test host, a private D-Bus and XDG_RUNTIME_DIR, no
# host display. Fails when vimado.setup errors or somewm falls back to another
# config, or when vimado's manage / unmanage handlers miss a real client (a
# GTK3 window, python-gobject; #388) or freeze / thaw it raises (#400), or the
# digit-row fold and modal.key miss a de / fr layout (#401); then opens the lazily built chrome and
# lists every widget Clay
# refuses (somewm draws no self-drawn widget), for the widget-port epic;
# reboots under a nahui theme to check both skins' wibars (#391), a real
# client's titlebars (#392), the power dialog, the titlebar foot and the
# sysmon cells (#394), the sidebar's minimap cells and player (#393); the
# palette, its pick list and the desk menu (#395), the mark bubble and the
# keyhint panel (#412); the manga tasklist's overflow (+n) with 25 clients
# (#414); with vimado AI on a mock Ollama, its chat and bar pill (#396) and the
# simple prompt's toasts and questions (#434); vimado's
# toasts and a D-Bus one, in the MCP notification log (#398); the MCP tools
# ported to somewm's APIs (#399, spec/somewm/mcp.sh); GTK theming through
# gsettings, without xsettingsd (#406, spec/somewm/gtk.sh); awesome.restart()
# by ZR and vimado_restart, somewm's in-place reload (#426); the lock button runs
# a stub swaylock (#404, spec/somewm/lock.sh); idle and DPMS by swayidle,
# paused by a ScreenSaver inhibit (#403, spec/somewm/idle.sh); screens through
# somewm's outputs and wlr-randr (#402, spec/somewm/screens.sh); the Print keys
# save real PNGs and pipe them to a stub wl-copy (#405, spec/somewm/screenshot.sh);
# the user's autostart apps start once, not again on a reload, and not at all
# with VIMADO_SESSION=0 (#458, spec/somewm/autostart.sh).
# SOMEWM_PREFIX: a somewm install prefix (bin/somewm, bin/somewm-client);
# without it both come from PATH.
set -euo pipefail

# shellcheck source=spec/private_session.sh
source "$(dirname "$0")/../private_session.sh"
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
for b in socat jq; do # the MCP checks (spec/somewm/mcp.sh)
  command -v "$b" >/dev/null || {
    echo "ERROR: $b not found" >&2
    exit 2
  }
done
export SOMEWM_BINARY
SOMEWM_BINARY=$(command -v somewm)

root=$(pwd)
tmp=$(mktemp -d)
chmod 700 "$tmp"
export XDG_RUNTIME_DIR=$tmp VIMADO_CONFIG=$tmp/config.lua VIMADO_SESSION=0
# vimado AI against the integration tests' mock Ollama, on a free port
port=$(python3 -c 'import socket; s = socket.socket(); s.bind(("127.0.0.1", 0)); print(s.getsockname()[1])')
ai="ai = { ollama = { host = \"127.0.0.1\", port = $port, model = \"mock\" } }"
python3 "$root/spec/ai/integration/mock_ollama.py" "$port" >/dev/null &
mock=$!
# the manga tasklist shows from one task on, for the wibar check below; the
# keyhint panel opens on its key, for the chrome checks (#412)
# the MCP notification log needs list_notifications' private tier (#398); the
# ported tools act and screen (#399)
mcp='mcp = { allow = { "read", "act", "private", "screen" } }'
# Clay warns once per class and property, so one textbox markup warning hides
# the others: log every distinct one, and a multi-run label's markup (#397)
runs_hook='local clay = require("wibox.clay")
local ignore, seen = clay.ignore, {}
function clay.ignore(w, p, what)
  if what:find("more than one run", 1, true) and type(w) == "table" then
    local m = tostring(w._private and w._private.markup)
    if not seen[m] then seen[m] = true; print("vimado.runs: more than one run: " .. m) end
  end
  return ignore(w, p, what)
end'
# a user bar cell (#650): an api.draw canvas at the right's end, which notes its paint;
# a config cell (#655), "hello", in the bar and the gutter, which counts its polls
wibar='wibar = { tasklist_min = 0,
  right = { "sys", "tray", "palette", "osk", "kbd", "agent", "ai", "clock", function(ctx)
    return require("vimado.api").draw.canvas{ size = function() return 12, ctx.size end,
      paint = function(_, cr, w, h) vimado_user_cell = ctx.skin .. ":" .. ctx.side; cr:rectangle(0, 0, w, h); cr:fill() end }
  end, "hello" } },
  cells = { { name = "hello", interval = 1,
    fn = function(ctx) vimado_cell_runs = (vimado_cell_runs or 0) + 1; ctx.report(tostring(vimado_cell_runs)) end,
    parse = function(ctx) return { text = ctx.output, level = 40 } end } },
  gutter_sections = { "taglist", "sys", "player", "hello" }'
printf '%s\n' "$runs_hook" "return { gutter = true, $wibar, keyhint = { show = \"key\" }, $mcp, $ai }" >"$VIMADO_CONFIG"
name=vimado-$$
log=$tmp/somewm-test/$name/log
cleanup() {
  somewm-client test stop --name "$name" >/dev/null 2>&1 || true
  kill "$mock" 2>/dev/null || true
  rm -rf "$tmp"
}
trap cleanup EXIT

# eval's reply is "OK" then the value
ev() { somewm-client test eval --name "$name" "$1" | sed -n 2p; }
# shellcheck source=spec/somewm/mcp.sh
source "$root/spec/somewm/mcp.sh"
# shellcheck source=spec/somewm/gtk.sh
source "$root/spec/somewm/gtk.sh"
# shellcheck source=spec/somewm/lock.sh
source "$root/spec/somewm/lock.sh"
# shellcheck source=spec/somewm/idle.sh
source "$root/spec/somewm/idle.sh"
# shellcheck source=spec/somewm/screens.sh
source "$root/spec/somewm/screens.sh"
# shellcheck source=spec/somewm/screenshot.sh
source "$root/spec/somewm/screenshot.sh"
# shellcheck source=spec/somewm/autostart.sh
source "$root/spec/somewm/autostart.sh"
printf '%s\n' "$runs_hook" "return { gutter = true, $wibar, keyhint = { show = \"key\" }, $mcp, $ai, $autostart_knob }" >"$VIMADO_CONFIG"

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

# a real client (#388): vimado's manage / unmanage handlers run on somewm's
# request::manage / request::unmanage, counted through wrappers on what only
# those handlers call: manage, liner routes the client to its line;
# unmanage, operate drops it from the registers
# eval takes one line
probe=$(ev "$(
  tr '\n' ' ' <<'LUA'
local liner, reg = require("vimado.liner"), require("vimado.modes.operate").registers
vimado_probe = { manage = 0, unmanage = 0 }
local route = liner.route
liner.route = function(c) vimado_probe.manage = vimado_probe.manage + 1; return route(c) end
local forget = reg.forget
reg.forget = function(self, id) vimado_probe.unmanage = vimado_probe.unmanage + 1; return forget(self, id) end
return "ok"
LUA
)")
[[ $probe == ok ]] || die "probe setup: $probe"
cat >"$tmp/probe.py" <<'EOF'
import gi
gi.require_version("Gtk", "3.0")
from gi.repository import Gtk
w = Gtk.Window(title="vimado-probe")
w.connect("destroy", Gtk.main_quit)
w.show_all()
Gtk.main()
EOF
# $1: Lua condition; polls up to 5 s
wait_for() {
  local _
  for _ in $(seq 50); do
    [[ $(ev "return tostring($1)") == true ]] && return 0
    sleep 0.1
  done
  return 1
}
# vimado AI toasts the mock's models at setup through compat.notify (#431):
# somewm has no naughty.notify
wait_for '(function() for _, n in ipairs(require("naughty").active) do if n.title == "vimado AI" then return true end end end)()' ||
  die "no vimado AI models toast"
grep -q 'vimado/ai/init\.lua' "$log" && die "vimado AI's toast raised"
echo "ok   vimado AI toasts on naughty.notification"
NO_AT_BRIDGE=1 somewm-client test run --name "$name" -- python3 "$tmp/probe.py" >/dev/null 2>&1 ||
  die "somewm-client test run"
wait_for '#client.get() == 1' || die "probe client never mapped"
wait_for 'vimado_probe.manage > 0' || die "vimado's manage handlers did not run"
echo "ok   a real client: vimado's manage handlers ran"
# freeze and thaw it (#400): SIGSTOP parks the GTK process and SIGCONT resumes
# it, without a Lua error (somewm has no awful.client.shape for the dashes)
pid=$(ev 'return client.get()[1].pid')
# $1: expected vimado_frozen; $2: state letters /proc/<pid>/status may show
toggle_kept() {
  local from r
  from=$(($(wc -l <"$log") + 1))
  r=$(ev 'local ok, err = pcall(require("vimado.freezer").toggle, client.get()[1]) return ok and tostring(client.get()[1].vimado_frozen) or tostring(err)')
  [[ $r == "$1" ]] || die "freezer toggle: $r"
  sleep 0.5
  grep -qE "^State:[[:space:]]+[$2]" "/proc/$pid/status" || die "probe pid $pid: $(grep ^State "/proc/$pid/status")"
  grep -qE 'error executing|stack traceback' < <(tail -n "+$from" "$log") && die "freezer toggle logged a Lua error"
  return 0
}
toggle_kept true T
toggle_kept nil RS
echo "ok   a real client: freeze and thaw"
screenshot_kept window || die "shift+Print"
screenshot_kept full || die "mod+Print"
screenshot_kept region || die "Print"
grep -qE 'error executing|stack traceback' "$log" && die "a screenshot logged a Lua error"
echo "ok   the Print keys save, copy (stub wl-copy) and toast; Escape cancels"
ev 'client.get()[1]:kill() return "ok"' >/dev/null
wait_for '#client.get() == 0' || die "probe client never closed"
wait_for 'vimado_probe.unmanage > 0' || die "vimado's unmanage handlers did not run"
echo "ok   a real client: vimado's unmanage handlers ran"

# the digit-row fold and modal.key's level (#401) read the keymap somewm
# compiles: on de mod+Shift+3 types section and mod+; is bound as
# mod+Shift+comma, on fr mod+1 types ampersand and mod+; stays
# $1: layout; $2: a keysym on the digit-row key of $3; $4: modal.key's key.
# xkb::map_changed (which drops the fold) runs after the eval: poll.
fold_follows() {
  ev "require('awful.input').xkb_layout = '$1' return 'ok'" >/dev/null
  wait_for "(function() local f = require('vimado.digitrow').fold() or {} return f['$2'] ~= nil and f['$2'] == f['$3'] end)()" || {
    echo "no $1 fold"
    return 1
  }
  wait_for "(function() for _, k in ipairs(root._keys()) do local m = table.concat(k.modifiers, '+') if k.key == '$4' and m:find('Mod4') and (m:find('Shift') ~= nil) == ('$4' == 'comma') then return true end end end)()" || {
    echo "modal.key not on $4 under $1"
    return 1
  }
}
fold_follows de section 3 comma || die "the de digit row or modal.key"
fold_follows fr ampersand 1 semicolon || die "the fr digit row or modal.key"
ev 'require("awful.input").xkb_layout = "us" return "ok"' >/dev/null
echo "ok   the digit-row fold and modal.key follow de and fr"

# the chrome vimado builds on demand; an error here is port work, not a boot failure
opened=0
for call in 'require("vimado.cmdpalette").open()' 'require("vimado.deskmenu").show()' \
  'require("vimado.layoutswitcher").open()' 'require("vimado.power").open() require("vimado.power").hide()' \
  'require("vimado.osd").show("volume", 40, false)' \
  'require("vimado.modes").enter("normal") awesome.emit_signal("vimado::keyhint", "key")' \
  'awesome.emit_signal("vimado::modal", "state", { mode = "normal", pending = "'"\\'"'" })'; do
  r=$(ev "local ok, err = pcall(function() $call end) return ok and 'ok' or tostring(err)")
  if [[ $r == ok ]]; then
    opened=$((opened + 1))
  else
    echo "note $call: $r"
  fi
done
echo "ok   opened $opened on-demand chrome pieces"
# a modal mode raises the bars over a fullscreen client only (#432): somewm
# lays an ontop wibar outside the bars' flow, and the workarea loses its room
bars_kept() {
  local s='screen[1]'
  wait_for "require('vimado.modes').info() ~= nil and not $s.mywibar.ontop and not $s.mygutter.ontop and $s.workarea.y == $s.mywibar.height and $s.workarea.x == $s.mygutter.width"
}
bars_kept || die "a mode raised the bars: $(ev 'local w = screen[1].workarea return tostring(screen[1].mywibar.ontop) .. " " .. w.x .. "," .. w.y')"
echo "ok   the bars keep their room while a mode holds"

# vimado/draw's primitives (#387) build and Clay keeps every one of them
# (eval takes one line)
probe='local ok, err = pcall(function() local wibox, d = require("wibox"), require("vimado.draw")
  _G.vimado_draw_probe = wibox{ width = 300, height = 40, visible = true, widget = wibox.widget{
    d.box(wibox.widget.textbox("box"), 4, "#000000"), d.dot{ size = 6, line = 1, color = "#000000" },
    d.rule{ color = "#000000", line = 1, height = 7, dash = { 3, 3 }, span = 40 },
    d.pictogram{ size = 14, unit = 28, paint = function(_, cr) cr:rectangle(2, 2, 24, 24); cr:stroke() end },
    d.spark{ n = 15, bar = 2, gap = 1, height = 12, color = "#000000", heights = function() return { 3, 12 } end },
    d.runs{ markup = "<b>runs</b> <i>mixed</i>" },
    layout = wibox.layout.fixed.horizontal } } end) return ok and "ok" or tostring(err)'
r=$(ev "${probe//$'\n'/ }")
[[ $r == ok ]] || die "vimado.draw primitives: $r"
sleep 1
grep -q 'wibox\.clay: vimado\.draw' "$log" && die "Clay left a vimado.draw primitive out"
# it sits over the gutter's top corner, where Clay's hit test finds it first
ev 'vimado_draw_probe.visible = false return "ok"' >/dev/null
echo "ok   vimado.draw primitives pass Clay"
# vimado.draw.runs (#397): `span` x `forced_height` with a span, else as wide as
# the text, re-rastered on a new markup; nothing for an empty one
r='local d = require("vimado.draw") local function wh(w) local p = w._private.default
  return p and ("%dx%d"):format(p.width, p.height) or "none" end
  local cut = d.runs{ markup = "<b>an artist</b> — a long title", span = 60, forced_height = 12 }
  local nat = d.runs{ markup = "<b>a</b> b" } local w1 = nat._private.default.width
  nat.markup = "<b>a</b> b c d e f" local w2 = nat._private.default.width
  local empty = d.runs{} return wh(cut) .. " " .. tostring(w1 > 0 and w2 > w1) .. " " .. wh(empty)'
r=$(ev "${r//$'\n'/ }")
[[ $r == "60x12 true none" ]] || die "vimado.draw.runs sizes: $r"
echo "ok   vimado.draw.runs sizes by span or text, re-rastered on a new markup"

# the wibar draws through vimado/draw (#391): Clay keeps the whole bar, the manga
# one with tasks in its row, then the nahui one (launcher mark, tag marks, spark,
# agent dot) after a reboot under that theme
wibar_kept() {
  [[ -s $log ]] || die "no log at $log"
  ! grep -E 'wibox\.clay: [^ ]*(vimado\.wibar|wibox\.layout\.fixed) (draws itself|defines )' "$log"
}
# bar tabs (#701) leave tiled clients bare: titlebars_on_tiled flips live (the
# tasks cell swaps to the old look and back, as vimado_config_apply does)
tiled_titlebars() {
  ev "require('vimado.config').titlebars_on_tiled = $1 awesome.emit_signal('vimado::config_changed') return 'ok'" >/dev/null
  sleep 0.5
}
# the titlebars draw through vimado/draw (#392): no refused centred title or
# dot, and the top bar's solved node holds at least $1 images (nahui's dot)
titlebars_kept() {
  ! grep -E 'wibox\.clay: [^ ]*vimado\.(centred|draw)' "$log" || return 1
  SOMEWM_SOCKET=${log%/log}/ipc.sock somewm-client clay tree |
    awk -v min="$1" '/ TITLEBAR .* converted:/ { n++; if (match($0, /[0-9]+ images/) && substr($0, RSTART) + 0 >= min) ok++ }
      END { exit !(n && ok == n) }'
}
# the sidebar draws through vimado/draw (#393): no refused cells or player
# stack; the probe client's minimap cell is an image in the solved tree, and a
# middle-click on it (Clay's hit test, then minimap.hit) opens that client's
# action list, recorded here, while one past the row opens none; the player
# stack's bar is as tall as its track
sidebar_kept() {
  local tree box x y w r
  ! grep -E 'wibox\.clay: [^ ]*vimado\.(sidebar|player)' "$log" || return 1
  tree=$(SOMEWM_SOCKET=${log%/log}/ipc.sock somewm-client clay tree)
  box=$(awk 'c && / image image / { match($0, /box [0-9]+,[0-9]+ [0-9]+x/); print substr($0, RSTART + 4, RLENGTH - 5); exit }
    { c = $0 ~ /^ *[0-9a-f]+ +cells / }' <<<"$tree")
  [[ -n $box ]] || return 1
  x=${box%%,*} y=${box#*,} w=${box##* }
  y=${y%% *}
  # (eval takes one line)
  r="local m = require('vimado.clientmenu') local open, hit = m.open, {}
    m.open = function(c) hit[#hit + 1] = c.name end
    local g = screen[1].mygutter local d = g._drawable.drawable
    for _, px in ipairs({ $((x + 5)), $((x + w + 2)) }) do d:emit_signal('button::press', px - g.x, $((y + 5)) - g.y, 2, {}) end
    m.open = open return table.concat(hit, ',')"
  r=$(ev "${r//$'\n'/ }")
  if [[ $r != vimado-probe ]]; then
    echo "a press on the cell and one past it opened: '$r'"
    return 1
  fi
  awk '/wibox\.container\.constraint / { t = $0 } /wibox\.widget\.progressbar transform 90 / { b = $0; exit }
    function h(l) { match(l, /box [0-9]+,[0-9]+ [0-9]+x[0-9]+/); l = substr(l, RSTART, RLENGTH); sub(/.*x/, "", l); return l + 0 }
    END { exit !(b && t && h(b) > 0 && h(b) == h(t)) }' <<<"$tree"
}
# vimado AI draws through vimado/draw (#396): the chat open with every message
# role, auto-tags and thinking; no refused vimado.ai widget, the chat wibox holds
# its status dot, three avatars and a tag dot as images, and the bar pill's
# 5 px dot is an image centred in the top bar
ai_kept() {
  local r
  # (eval takes one line)
  r='local ok, err = pcall(function() local c = package.loaded["vimado.ai"]._chat
    c:show() c:add_message("user", "hi") c:add_message("assistant", "hello")
    c:add_message("error", "refused") c:add_message("code", "x = 1")
    c:set_tags({ { n = 1, name = "web", color = 2, ai_managed = true } }) c:set_thinking(true) end)
    return ok and "ok" or tostring(err)'
  r=$(ev "${r//$'\n'/ }")
  [[ $r == ok ]] || { echo "chat: $r"; return 1; }
  sleep 1
  ! grep -E 'wibox\.clay: [^ ]*vimado\.(ai|draw)' "$log" || return 1
  SOMEWM_SOCKET=${log%/log}/ipc.sock somewm-client clay tree | awk '
    / WIBOX .* converted:/ && match($0, /[0-9]+ images/) && substr($0, RSTART) + 0 >= 5 { chat = 1 }
    / WIBAR screen [0-9]+ [0-9]+x[0-9]+\+0\+0 / { match($0, /x[0-9]+\+/); bar = substr($0, RSTART + 1, RLENGTH - 2) + 0; next }
    / WIBAR / { bar = 0 }
    bar && / image image 5x5 / { match($0, /box [0-9]+,[0-9]+/); y = substr($0, RSTART + 4, RLENGTH - 4); sub(/.*,/, "", y)
      d = y - (bar - 5) / 2; if (d * d <= 1) pill = 1 }
    END { exit !(chat && pill) }' || return 1
  ev 'package.loaded["vimado.ai"]._chat:set_thinking(false) package.loaded["vimado.ai"]._chat:hide() return "ok"' >/dev/null
}
# vimado's toasts on naughty.notification (#398): a vimado AI toast with an
# action and a critical D-Bus one (notify-send) raise no Lua error, Clay
# refuses none of vimado's widgets, the vimado one sits below the top wibar with
# its accent star and title, and list_notifications holds both, active,
# then closed once dismissed
# the vimado toast, its accent star (manga) and title, sits below the top wibar in the
# solved tree; $1 = nahui: the card has no star, its title is its own text (#479)
toast_below() {
  local need_star=1; [[ ${1:-} == nahui ]] && need_star=0
  SOMEWM_SOCKET=${log%/log}/ipc.sock somewm-client clay tree | awk -v need_star="$need_star" '
    !bar && / WIBAR screen [0-9]+ [0-9]+x[0-9]+\+0\+0 / { match($0, /x[0-9]+\+/); bar = substr($0, RSTART + 1, RLENGTH - 2) + 0 }
    / NOTIFICATION screen / { match($0, /\+[0-9]+ converted/); y = substr($0, RSTART + 1) + 0; star = 0 }
    /text "✦"/ { star = 1 }
    /text " ?probe toast"/ && (star || !need_star) && bar && y >= bar { ok = 1 }
    END { exit !ok }'
}
toast_kept() {
  local r from skin=${1:-manga}
  from=$(($(wc -l <"$log") + 1))
  # (eval takes one line)
  r='local ok, n = pcall(require("vimado.compat").notify, { appname = "vimado AI", title = "probe toast",
    text = "moved 3 windows", timeout = 0, actions = { open = function() end } })
    if not ok then return tostring(n) end vimado_toast_id = n.id return "ok"'
  r=$(ev "${r//$'\n'/ }")
  [[ $r == ok ]] || { echo "notify: $r"; return 1; }
  notify-send -u critical "dbus probe" "from notify-send" || { echo "notify-send failed"; return 1; }
  # Clay solves the toast after the eval: poll its tree (#432), then the log
  for _ in $(seq 50); do
    toast_below "$skin" && break
    sleep 0.1
  done
  toast_below "$skin" || { echo "no toast with its star below the wibar"; return 1; }
  ! grep -qE 'error executing|stack traceback' < <(tail -n "+$from" "$log") || { echo "a Lua error"; return 1; }
  ! grep -E 'wibox\.clay: [^ ]*vimado\.(notifications|draw|ui)' "$log" || return 1
  # (eval takes one line)
  r='local t = require("vimado.mcp.tools.session")[1].handler({}).result.notifications local out = {}
    for _, e in ipairs(t) do if e.title == "probe toast" or e.title == "dbus probe" then
    out[#out + 1] = table.concat({ e.app, e.preset, tostring(e.active), table.concat(e.actions or {}, "+") }, ":") end end
    return table.concat(out, ",")'
  r=$(ev "${r//$'\n'/ }")
  [[ $r == "notify-send:critical:true:,vimado AI:normal:true:open" ]] || { echo "list_notifications: $r"; return 1; }
  r='require("naughty").destroy_all_notifications(nil, 2) local t = require("vimado.mcp.tools.session")[1].handler({}).result.notifications
    for _, e in ipairs(t) do if e.id == vimado_toast_id then return tostring(e.active) .. ":" .. tostring(e.closed) end end return "missing"'
  r=$(ev "${r//$'\n'/ }")
  [[ $r == "false:dismissed_by_user" ]] || { echo "after dismissing: $r"; return 1; }
}
# the simple prompt widget toasts and drops its question through vimado.compat
# (#434): a real awful.prompt, answered by injected keys; a question replaced,
# answered and escaped leaves no toast of it behind
prompt_kept() {
  local r
  # vimado_asked: the questions on screen; vimado_key: one key to the keygrabber
  r='vimado_asked = function() local t = {} for _, n in ipairs(require("naughty").active) do
      if n.message:match("^probe%?") then t[#t + 1] = n.message end end return table.concat(t, ",") end
    vimado_key = function(k) _keygrabber.inject(k, true) _keygrabber.inject(k, false) end
    vimado_answers = {}
    local ok, err = pcall(function()
      vimado_prompt = require("vimado.ai.prompt_widget").create(require("vimado.ai.config").merge({}))
      vimado_prompt:add_message("assistant", "hello") vimado_prompt:set_loading(true)
      vimado_prompt:prompt_confirm("probe? 1") vimado_prompt:prompt_confirm("probe? 2",
        function() table.insert(vimado_answers, "yes") end, function() table.insert(vimado_answers, "no") end)
    end)
    return ok and vimado_asked() or tostring(err)'
  r=$(ev "${r//$'\n'/ }")
  [[ $r == "probe? 2" ]] || { echo "asked twice: $r"; return 1; }
  ev 'vimado_key("y") vimado_key("Return") return "ok"' >/dev/null
  wait_for 'vimado_asked() == "" and vimado_answers[#vimado_answers] == "yes"' ||
    { echo "submitted: $(ev 'return vimado_asked() .. " / " .. table.concat(vimado_answers, ",")')"; return 1; }
  # answering restarts the input prompt; Escape ends it before the next question
  ev 'vimado_key("Escape") return "ok"' >/dev/null
  wait_for 'not vimado_prompt._prompting' || { echo "Escape left the input prompt"; return 1; }
  r=$(ev 'vimado_answers = {} vimado_prompt:prompt_confirm("probe? 3", nil, function() table.insert(vimado_answers, "no") end) return vimado_asked()')
  [[ $r == "probe? 3" ]] || { echo "asked again: $r"; return 1; }
  ev 'vimado_key("Escape") return "ok"' >/dev/null
  wait_for 'vimado_asked() == "" and vimado_answers[1] == "no"' || { echo "escaped: $(ev 'return vimado_asked()')"; return 1; }
  ev 'vimado_key("Escape") require("naughty").destroy_all_notifications(nil, 2) return "ok"' >/dev/null
  wait_for 'not vimado_prompt._prompting' || { echo "the prompt still holds the keyboard"; return 1; }
}
toast_kept || die "the manga toasts or their MCP log"
echo "ok   the manga toasts pass Clay and fill the MCP notification log"
ai_kept || die "Clay left part of the manga vimado AI chat or bar pill out"
echo "ok   the manga vimado AI chat and bar pill pass Clay"
NO_AT_BRIDGE=1 somewm-client test run --name "$name" -- python3 "$tmp/probe.py" >/dev/null 2>&1 ||
  die "somewm-client test run"
wait_for "#screen[1].mytasklist._private.base_layout.children == 1" || die "the probe client has no task"
# over a fullscreen client they rise, and sink back with it (#328, #432)
ev 'client.get()[1].fullscreen = true return "ok"' >/dev/null
wait_for 'screen[1].mywibar.ontop and screen[1].mygutter.ontop' || die "a mode left the bars under a fullscreen client"
ev 'client.get()[1].fullscreen = false return "ok"' >/dev/null
bars_kept || die "the bars stayed raised after fullscreen"
echo "ok   a mode raises the bars over a fullscreen client only"
sleep 1
wibar_kept || die "Clay left part of the manga wibar out"
# Clay warns about a refused row only once it describes it: read the solved
# tree instead, where the tasklist node must have a child (the task row)
# (a node's depth is the indent after its id)
SOMEWM_SOCKET=${log%/log}/ipc.sock somewm-client clay tree | awk '
  { match($0, /^ *[0-9a-f]+ +/); d = RLENGTH }
  t { exit !(d > t) }
  /awful\.widget\.tasklist/ { t = d }
  END { if (!t) exit 1 }' || die "Clay drew no task row in the manga wibar"
echo "ok   the manga wibar passes Clay"
wait_for 'vimado_user_cell == "manga:right"' || die "Clay drew no user cell in the manga wibar"
echo "ok   a user bar cell (wibar.right) draws under Clay"
wait_for 'vimado_cell_runs and vimado_cell_runs > 2' || die "the config cell never polled"
! grep -E 'wibox\.clay: [^ ]*vimado\.(usercell|sysmon)' "$log" || die "Clay left part of the config cell out"
echo "ok   a config cell (cells) polls in the bar and the gutter under Clay"
tiled_titlebars true
titlebars_kept 0 || die "Clay left part of the manga titlebars out"
wibar_kept || die "Clay left part of the manga wibar's old look out"
tiled_titlebars false
wait_for "screen[1].mytasklist.vimado_tabs and #screen[1].mytasklist._private.base_layout.children == 1" ||
  die "the bar tabs never came back"
echo "ok   the manga titlebars and the old look pass Clay, the tabs come back"
sidebar_kept || die "Clay left part of the manga sidebar out"
echo "ok   the manga sidebar passes Clay"
# the pin board (#734): a pinned client's row heads the minimap under Clay
# (its dog-ear header found by Clay's hit test), and goes when it is unpinned
# (eval takes one line)
board_shown='(function() local g = screen[1].mygutter for y = 1, 80, 3 do for _, e in ipairs(g:find_widgets(12, y)) do if rawget(e.widget, "vimado_text") == "pin" then return true end end end return false end)()'
ev 'client.get()[1].sticky = true return "ok"' >/dev/null
wait_for "$board_shown" || die "Clay drew no pin board for a sticky client"
! grep -E 'wibox\.clay: [^ ]*vimado\.sidebar' "$log" || die "Clay left part of the pin board out"
ev 'client.get()[1].sticky = false return "ok"' >/dev/null
wait_for "not $board_shown" || die "the pin board stayed with nothing pinned"
echo "ok   the pin board draws under Clay, gone when empty"
mcp_kept || die "vimado's MCP tools on somewm"
screens_kept || die "screens through somewm's outputs"
echo "ok   screens through somewm's outputs and wlr-randr"
echo "ok   vimado's MCP tools answer on somewm's APIs"
# after the bar checks: its last Escape can leave the mode they rely on
prompt_kept || die "the simple prompt widget on somewm"
echo "ok   the simple prompt widget toasts, asks and drops its question"
# clay tree heads a wibox "drawin" on v2.1.0, "WIBOX" since (#455).
# the power dialog (#394): the manga scrim's screentone a screen-sized image
# under the dialog (a vimado.draw canvas; somewm draws no bgimage function)
r=$(ev 'require("vimado.power").open() local g = screen[1].geometry return g.width .. "x" .. g.height')
sleep 1
grep -q 'bgimage functions are not drawn' "$log" && die "the power dialog set a bgimage function"
SOMEWM_SOCKET=${log%/log}/ipc.sock somewm-client clay tree |
  awk -v g="$r" '/^  [^ ]/ { p = $0 ~ "^  (drawin|WIBOX) screen 1 " g "\\+0\\+0 converted:" } p && $0 ~ "image image " g { ok = 1 }
    END { exit !ok }' || die "Clay drew no screentone under the power dialog"
# stacked over the clients (#498): a "splash" drawin sits in band -4, under
# the probe's surface (band 20), whatever its ontop says
SOMEWM_SOCKET=${log%/log}/ipc.sock somewm-client clay tree |
  awk -v g="$r" 'function band(l) { match(l, /band -?[0-9]+/); return substr(l, RSTART + 5, RLENGTH - 5) + 0 }
    $0 ~ "^ *(drawin|WIBOX) screen 1 " g "\\+0\\+0 converted:" { d = band($0) }
    /^ *SURFACE / { c = band($0) }
    END { exit !(d != "" && c != "" && d > c) }' || die "the power dialog's scrim is not stacked over the windows"
ev 'require("vimado.power").hide() return "ok"' >/dev/null
echo "ok   the power dialog passes Clay"
lock_kept || die "the lock button on somewm"
echo "ok   the lock button runs swaylock in vimado's colours"
# the palette and the desk menu draw through vimado/draw (#395), the mark
# bubble and the keyhint panel measure through compat.fit (#412): each opens
# without a Lua error (a signal handler's is only logged) and Clay refuses
# none of them
# $1: what to open (Lua); $2: what it is; $3: its module (vimado.$3); errors
# count from the call on, refusals over the whole log (Clay warns once)
chrome_kept() {
  local r from
  from=$(($(wc -l <"$log") + 1))
  r=$(ev "local ok, err = pcall(function() $1 end) return ok and 'ok' or tostring(err)")
  [[ $r == ok ]] || die "$2 raised: $r"
  sleep 1
  grep -qE 'error executing|stack traceback' < <(tail -n "+$from" "$log") && die "$2 logged a Lua error"
  ! grep -E "wibox\\.clay: [^ ]*vimado\\.($3|draw)" "$log" || die "Clay left part of $2 out"
}
# $1: a text in the drawin; prints its images in the solved tree and how
# many of them fit its width: "images inside"
drawin_images() {
  SOMEWM_SOCKET=${log%/log}/ipc.sock somewm-client clay tree |
    awk -v t="text \"$1\"" '
      function flush() { if (hit) print n + 0, k + 0; hit = n = k = 0 }
      /^  [^ ]/ { flush(); p = match($0, /^  (drawin|WIBOX) screen [0-9]+ [0-9]+x/)
        if (p) { w = substr($0, 1, RLENGTH - 1); sub(/.* /, "", w); w += 0 }; next }
      p && index($0, t) { hit = 1 }
      p && match($0, / image image [0-9]+x/) { n++; if (substr($0, RSTART + 13) + 0 <= w) k++ }
      END { flush() }'
}
chrome_kept 'require("vimado.cmdpalette").open{ query = "o" }' "the palette" cmdpalette
# its two frame rules, as wide as the frame
read -r n k < <(drawin_images 'o▌')
[[ ${n:-0} -ge 2 && $n == "$k" ]] || die "the palette's rules: $n images, $k inside its drawin"
chrome_kept 'require("vimado.cmdpalette").open{ rows = { { label = "alpha" }, { label = "beta" } }, title = "pick", on_pick = function() end }' \
  "the pick list" cmdpalette
ev 'require("vimado.cmdpalette").hide() return "ok"' >/dev/null
echo "ok   the palette and its pick list pass Clay"
chrome_kept 'require("vimado.deskmenu").show()' "the desk menu" deskmenu
# the notch and the dashed seps, none wider than the menu
read -r n k < <(drawin_images 'open launcher')
[[ ${n:-0} -ge 2 && $n == "$k" ]] || die "the desk menu's notch and seps: $n images, $k inside its drawin"
# the last row inside the drawin (#499): its text ends above the drawin's bottom
SOMEWM_SOCKET=${log%/log}/ipc.sock somewm-client clay tree |
  awk '/^  [^ ]/ { p = 0 }
    /^  (drawin|WIBOX) screen [0-9]+ [0-9]+x/ { p = 1; match($0, /[0-9]+x[0-9]+\+[0-9]+\+[0-9]+/); split(substr($0, RSTART, RLENGTH), a, /[x+]/); bottom = a[2] + a[4] }
    p && /text "logout \/ shutdown"/ { match($0, /box [0-9]+,[0-9]+ [0-9]+x[0-9]+/); split(substr($0, RSTART + 4, RLENGTH - 4), b, /[, x]/); seen = 1; ok = b[2] + b[4] <= bottom }
    END { exit !(seen && ok) }' || die "the desk menu is cut off above its last row"
ev 'require("vimado.deskmenu").hide() return "ok"' >/dev/null
echo "ok   the desk menu passes Clay"
chrome_kept 'awesome.emit_signal("vimado::modal", "state", { mode = "normal", pending = "'"\\'"'" })' "the mark bubble" markbubble
echo "ok   the mark bubble passes Clay"
chrome_kept 'require("vimado.modes").enter("normal") awesome.emit_signal("vimado::keyhint", "key")' "the keyhint panel" keyhint
ev 'require("vimado.modes").exit() return "ok"' >/dev/null
echo "ok   the keyhint panel passes Clay"
# the manga tasklist's overflow plan (#414): with more tasks than the bar holds,
# the row ends in the `+n` task and every task's solved box lies inside the
# tasklist's (Clay solves the row without vimado's :layout; vimado plans on the box)
cat >"$tmp/many.py" <<'EOF'
import gi
gi.require_version("Gtk", "3.0")
from gi.repository import Gtk
for i in range(24):
    Gtk.Window(title="vimado-overflow-%d-a-long-window-title" % i).show_all()
Gtk.main()
EOF
NO_AT_BRIDGE=1 somewm-client test run --name "$name" -- python3 "$tmp/many.py" >/dev/null 2>&1 ||
  die "somewm-client test run (overflow)"
wait_for '#client.get() == 25' || die "the overflow clients never mapped"
sleep 1
# (eval takes one line)
r='local s = screen[1] local tl = s.mytasklist local kids = tl._private.base_layout.children
  local wired = s.mywibar._drawable._clay_wired
  local function box(w) local o = wired[w] return o and o[1].element and o[1].element.box end
  local t, last = box(tl), kids[#kids]
  if not t then return "no tasklist box" end
  if last.vimado_client then return "no +n task after " .. #kids .. " tasks" end
  for i, w in ipairs(kids) do local b = box(w)
    if not b or b.x < t.x or b.x + b.width > t.x + t.width then return "task " .. i .. " outside the tasklist" end end
  return "ok " .. (#kids - 1) .. " " .. #last.folded'
r=$(ev "${r//$'\n'/ }")
read -r ok shown folded <<<"$r"
[[ $ok == ok && $((shown + folded)) == 25 ]] || die "the manga tasklist overflow: $r"
echo "ok   the manga bar tabs fold into +$folded past $shown tabs"
# the gutter fits the screen with those 25 clients (#435): somewm's frame grows
# the workarea past the screen for a tile column of them, and a stretched side
# bar grew along; the minimap's +n caps the line's cells
r='local s = screen[1] local g, geo = s.mygutter, s.geometry
  if g.y + g.height > geo.y + geo.height then return "gutter " .. g.y .. "+" .. g.height .. " past the screen " .. geo.height end
  for w in pairs(g._drawable._clay_wired) do
    if rawget(w, "widget_name") == "vimado.sidebar.cells" and (w.vimado_text or ""):match("%+%d+%*?$") then return "ok " .. w.vimado_text end end
  return "no +n cell in the gutter"'
r=$(ev "${r//$'\n'/ }")
[[ $r == ok* ]] || die "the gutter with 25 clients: $r"
echo "ok   the gutter fits the screen, its minimap ends in ${r##* }"
# last on this boot: the toast checks above go by how long the boot has run
gtk_kept || die "GTK theming on somewm"
echo "ok   GTK: gsettings and settings.ini, no xsettingsd"
idle_kept || die "idle and DPMS on somewm"
echo "ok   idle: one swayidle, no xset, a ScreenSaver inhibit pauses it"
autostart_is ", 0" "VIMADO_SESSION=0" || die "autostart in a nested session"
echo "ok   autostart: nothing with VIMADO_SESSION=0"

# test stop removes the log: keep it for the listing below
cp "$log" "$tmp/manga.log"
somewm-client test stop --name "$name" >/dev/null
# reload_on_save: the restart check below reloads with its monitors up (#426)
printf '%s\n' "$runs_hook" "return { gutter = true, theme = \"nahui-vivid\", titlebar = { foot = true }, reload_on_save = true, $mcp, $ai }" >"$VIMADO_CONFIG"
name=$name-nahui
gtk_user_ini
log=$tmp/somewm-test/$name/log
somewm-client test start --host headless --name "$name" --config "$root/rc.lua" >/dev/null ||
  die "somewm-client test start (nahui)"
sleep 1
gtk_user_kept || die "GTK theming with the user's settings.ini: $(cat "$tmp/gsettings.log")"
echo "ok   GTK: the user's settings.ini goes to gsettings"
wibar_kept || die "Clay left part of the nahui wibar out"
echo "ok   the nahui wibar passes Clay"
NO_AT_BRIDGE=1 somewm-client test run --name "$name" -- python3 "$tmp/probe.py" >/dev/null 2>&1 ||
  die "somewm-client test run (nahui)"
wait_for '#client.get() == 1' || die "probe client never mapped (nahui)"
sleep 1
wait_for "#screen[1].mytasklist._private.base_layout.children == 1" || die "the probe client has no tab (nahui)"
tiled_titlebars true
titlebars_kept 1 || die "Clay left part of the nahui titlebars out"
tiled_titlebars false
echo "ok   the nahui bar tab and titlebars pass Clay"
sidebar_kept || die "Clay left part of the nahui sidebar out"
echo "ok   the nahui sidebar passes Clay"
# nahui's palette (#483): its own head, prompt, count box, rows and keycaps
chrome_kept 'require("vimado.cmdpalette").open{ query = "o" }' "the nahui palette" cmdpalette
read -r n k < <(drawin_images 'o▌')
[[ ${n:-0} -ge 2 && $n == "$k" ]] || die "the nahui palette's rules: $n images, $k inside its drawin"
chrome_kept 'require("vimado.cmdpalette").open{ rows = { { label = "alpha" }, { label = "beta" } }, title = "pick", on_pick = function() end }' \
  "the nahui pick list" cmdpalette
ev 'require("vimado.cmdpalette").hide() return "ok"' >/dev/null
echo "ok   the nahui palette and its pick list pass Clay"
# the nahui titlebar foot (#394): a floating client's foot holds the layout
# pictogram (vimado.ui) and the floating glyph (vimado.lineicon) as images
ev 'client.get()[1].floating = true return "ok"' >/dev/null
sleep 1
SOMEWM_SOCKET=${log%/log}/ipc.sock somewm-client clay tree |
  awk '/ TITLEBAR_BOTTOM .* converted:/ { n++; if (match($0, /[0-9]+ images/) && substr($0, RSTART) + 0 >= 2) ok++ }
    END { exit !(n && ok == n) }' || die "Clay left part of the nahui titlebar foot out"
echo "ok   the nahui titlebar foot passes Clay"
# the gutter's folded sysmon cells (#394) draw as their textboxes
grep -E 'wibox\.clay: [^ ]*vimado\.(ui|lineicon|sysmon|power)' "$tmp/manga.log" "$log" &&
  die "Clay left a ported widget out"
grep -q 'text "c[-0-9]' < <(SOMEWM_SOCKET=${log%/log}/ipc.sock somewm-client clay tree) ||
  die "Clay drew no folded cpu cell"
echo "ok   the sysmon cells pass Clay"

ai_kept || die "Clay left part of the nahui vimado AI chat or bar pill out"
echo "ok   the nahui vimado AI chat and bar pill pass Clay"
toast_kept nahui || die "the nahui toasts or their MCP log"
echo "ok   the nahui toasts pass Clay and fill the MCP notification log"

# client ids (#409): c.window is 0 on somewm, compat.client_id is somewm's
# c.id; two clients get distinct ids, the second goes to line 2, and the
# restart below keeps both ids and puts it back there (docstate by id)
NO_AT_BRIDGE=1 somewm-client test run --name "$name" -- python3 "$tmp/probe.py" >/dev/null 2>&1 ||
  die "somewm-client test run (client ids)"
wait_for '#client.get() == 2' || die "the second probe client never mapped"
r='local id = require("vimado.compat").client_id local a, b = client.get()[1], client.get()[2]
  b:move_to_tag(require("vimado.liner").insert(b.screen, 2)) return id(a) .. " " .. id(b)'
ids=$(ev "${r//$'\n'/ }")
read -r id1 id2 <<<"$ids"
[[ $id1 =~ ^[1-9][0-9]*$ && $id2 =~ ^[1-9][0-9]*$ && $id1 != "$id2" ]] || die "client ids not distinct: '$ids'"
echo "ok   two clients get distinct ids ($id1, $id2)"
# $1 $2: the ids; each client's id and first line, after a reload
lines_of='local id = require("vimado.compat").client_id local o = {}
  for _, c in ipairs(client.get()) do local t = c.first_tag o[id(c)] = t and t.index end
  return o[%s] .. " " .. o[%s]'

# awesome.restart() is somewm's in-place reload (#426): by ZR, then by
# vimado_restart, with an MCP agent and a dmenu client connected, vimado comes
# back with its MCP socket, dmenu socket and ScreenSaver name, and the reload
# finds nothing vimado left registered (no outlived GLib source or lgi callback)
# $1: what restarts (Lua); $2: what it is
restart_kept() {
  local from n sock dm s held=() r _
  from=$(($(wc -l <"$log") + 1))
  n=$(grep -c 'hot-reload: complete' "$log" || true)
  sock=$(compgen -G "${log%/log}/runtime/vimado/mcp-*.sock") || { echo "no MCP socket"; return 1; }
  dm=$(compgen -G "${log%/log}/runtime/vimado/dmenu-*.sock") || { echo "no dmenu socket"; return 1; }
  # each read pending in vimado until the reload: socat ends its sleep on exit
  for s in "$sock" "$dm"; do
    socat UNIX-CONNECT:"$s" EXEC:"sleep 30" >/dev/null 2>&1 &
    held+=($!)
  done
  sleep 0.5
  r=$(ev "local ok, err = pcall(function() $1 end) return ok and 'ok' or tostring(err)")
  [[ $r == ok ]] || { echo "$2: $r"; kill "${held[@]}"; return 1; }
  for _ in $(seq 100); do
    (($(grep -c 'hot-reload: complete' "$log" || true) > n)) && break
    sleep 0.1
  done
  kill "${held[@]}" 2>/dev/null || true
  (($(grep -c 'hot-reload: complete' "$log" || true) > n)) || { echo "$2: no reload completed"; return 1; }
  wait_for 'package.loaded["vimado"] ~= nil and screen.count() >= 1' || { echo "$2: vimado not back"; return 1; }
  # an error in an "exit" release names its module
  ! grep -E 'outlived|blocked a callback|FATAL|error executing|vimado/(screensaver|reloader|dmenusrv|mediamode|mcp/server)\.lua' \
    < <(tail -n "+$from" "$log") || return 1
  r=$(mcp_session "$(mcp_req 1 list_windows)" | jq -r 'select(.id == 1) | .result.isError') || return 1
  [[ $r == false ]] || { echo "$2: list_windows after the reload: '$r'"; return 1; }
  socat -u /dev/null UNIX-CONNECT:"$dm" || { echo "$2: the dmenu socket refuses"; return 1; }
  r=$(gdbus call --session --dest org.freedesktop.DBus --object-path /org/freedesktop/DBus \
    --method org.freedesktop.DBus.NameHasOwner org.freedesktop.ScreenSaver)
  [[ $r == "(true,)" ]] || { echo "$2: org.freedesktop.ScreenSaver unowned: $r"; return 1; }
}
restart_kept 'require("vimado.modes").enter("normal") require("vimado.modes").feed({ "Z", "R" }, "normal")' ZR ||
  die "awesome.restart() by ZR"
echo "ok   ZR reloads vimado in place: MCP, dmenu and ScreenSaver back, nothing outlived"
# shellcheck disable=SC2059 # lines_of is the format
r=$(ev "$(printf "${lines_of//$'\n'/ }" "$id1" "$id2")")
[[ $r == "1 2" ]] || die "client ids or lines lost on restart: lines '$r' for ids $id1 $id2"
echo "ok   the restart keeps both client ids and their lines"
# (eval takes one line)
restart_kept 'for _, x in ipairs(require("vimado.mcp.tools.dev")) do if x.name == "vimado_restart" then local r = x.handler({}) assert(r.ok, r.error) end end' \
  vimado_restart || die "awesome.restart() by vimado_restart"
echo "ok   vimado_restart reloads vimado in place, nothing outlived"
idle_reloaded || die "swayidle across the reloads"
echo "ok   idle: the reloads leave one swayidle"

# a textbox's markup in two fonts draws in the first under Clay (#397)
grep -h 'vimado\.runs: ' "$tmp/manga.log" "$log" &&
  die "a textbox's markup has more than one run: build it with vimado.draw.runs"
echo "ok   no textbox markup with more than one run"

# Clay warns once per widget class; strip somewm's install path from the names
echo "-- Clay: refused widgets (left out of the tree)"
grep -ho 'wibox\.clay: .* left out of the tree' "$tmp/manga.log" "$log" | sed -E 's/^wibox\.clay: //; s/[^ ]*\.share\.somewm\.//; s/[^ ]*\.vimado\./vimado./' |
  sort -u || echo "(none)"
echo "-- Clay: other warnings"
grep -ho 'wibox\.clay: .*' "$tmp/manga.log" "$log" | grep -v 'left out of the tree' |
  sed -E 's/^wibox\.clay: //; s/[^ ]*\.share\.somewm\.//; s/[^ ]*\.vimado\./vimado./' | sort -u || echo "(none)"

# a session of its own (VIMADO_SESSION=1, systemctl still the stub): the user's
# autostart apps (#458). VIMADO_NESTED keeps it off the host's logind session
somewm-client test stop --name "$name" >/dev/null
name=$name-autostart
log=$tmp/somewm-test/$name/log
printf 'return { kitty = false, gtk = false, %s }\n' "$autostart_knob" >"$VIMADO_CONFIG"
: >"$tmp/systemctl.log"
VIMADO_SESSION=1 VIMADO_NESTED=1 somewm-client test start --host headless --name "$name" --config "$root/rc.lua" >/dev/null ||
  die "somewm-client test start (autostart)"
autostart_is "argv string, 1" "at start" || die "autostart on the first start"
autostart_reloaded "argv string, 1" || die "autostart across a reload"
echo "ok   autostart: each app once, none again on a reload"
