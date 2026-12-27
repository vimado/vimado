#!/usr/bin/env bash
# spec/somewm/clients.sh — vimado's MCP tools and modal keys under somewm with real
# Wayland clients (make test-somewm runs it after run.sh, #389). The headless
# test host as in run.sh; kitty and gtk3-demo (GDK_BACKEND=wayland) are the
# clients; keys go by wtype (zwp_virtual_keyboard_v1), and vimado's on-screen
# keyboard by compat.fake_key (#467), the palette's `:!` and `:term` (ex.sh, #728). The X-only checks of
# spec/mcp/integration (xdotool, xrandr, Xephyr heads, dmenu) stay there.
set -euo pipefail

# shellcheck source=spec/private_session.sh
source "$(dirname "$0")/../private_session.sh"
unset DISPLAY WAYLAND_DISPLAY VIMADO_NESTED

if [[ -n ${SOMEWM_PREFIX:-} ]]; then
  export PATH=$SOMEWM_PREFIX/bin:$PATH
fi
for b in somewm somewm-client socat jq kitty gtk3-demo wtype; do
  command -v "$b" >/dev/null || {
    echo "ERROR: $b not found"
    exit 2
  }
done
export SOMEWM_BINARY
SOMEWM_BINARY=$(command -v somewm)

root=$(pwd)
tmp=$(mktemp -d)
chmod 700 "$tmp"
export XDG_RUNTIME_DIR=$tmp VIMADO_CONFIG=$tmp/config.lua VIMADO_SESSION=0
# raw `rules` (#657): a raising callback, then one that must still run
cat >"$VIMADO_CONFIG" <<EOF
local out = "$tmp/rules.log"
return { gutter = true, mcp = true, modal = true, rules = {
  { rule = { class = "kitty" }, callback = function() error("rules test: raising on purpose", 0) end },
  { rule = { class = "kitty" }, callback = function(c)
      local f = io.open(out, "a"); f:write(c.class, "\n"); f:close() end },
} }
EOF
name=vimado-mcp-$$
log=$tmp/somewm-test/$name/log
cleanup() {
  somewm-client test stop --name "$name" >/dev/null 2>&1 || true
  rm -rf "$tmp"
}
trap cleanup EXIT

# shellcheck source=spec/mcp/integration/proto.sh
source "$root/spec/mcp/integration/proto.sh"

# eval's reply is "OK" then the value; eval runs only a chunk's first line,
# so the lines are joined (no -- comments in chunks)
ev() { somewm-client test eval --name "$name" "${1//$'\n'/ }" | sed -n 2p; }
spawn() { somewm-client test run --name "$name" -- "$@" >/dev/null; }

somewm-client test start --host headless --name "$name" --config "$root/rc.lua" >/dev/null || {
  echo "FAIL somewm-client test start"
  tail -n 40 "$log"
  exit 1
}

# vimado's own runtime dir and display (Xwayland's), for bin/vimado-mcp only:
# somewm-client keeps its test state under this shell's XDG_RUNTIME_DIR
krun=$(ev 'return os.getenv("XDG_RUNTIME_DIR")')
kdisplay=$(ev 'return os.getenv("DISPLAY")')
msession() { XDG_RUNTIME_DIR=$krun DISPLAY=$kdisplay session "$@"; }
sock=$(ev 'return (require("vimado.mcp.transport").socket_path(os.getenv))')
for _ in $(seq 50); do
  [[ -S $sock ]] && break
  sleep 0.1
done
check "MCP socket at \$XDG_RUNTIME_DIR/vimado (display $kdisplay)" test -S "$sock"

spawn env GDK_BACKEND=wayland gtk3-demo
spawn kitty -e sleep 120
for _ in $(seq 50); do
  [[ $(ev 'return #client.get()') == 2 ]] && break
  sleep 0.2
done
check "two Wayland clients map (kitty, gtk3-demo)" test "$(ev 'return #client.get()')" = 2

eq "rules: a raising callback is skipped, the next one runs" "$(cat "$tmp/rules.log" 2>/dev/null)" kitty

read_session() {
  req 2 tools/list
  call 3 list_windows
  call 4 list_tags
  call 5 vimado_state
  call 9 list_screens
  call 43 list_keys
  call 44 list_rules
}
msession read_session "$tmp/read.jsonl"
eq "initialize: server is vimado" "$(r 1 | jq -r .result.serverInfo.name)" vimado
eq "tools/list: read and act tiers" "$(r 2 | jq '.result.tools | length')" 24
eq "list_windows: both clients, distinct ids" \
  "$(text 3 | jq -c '[([.windows[].class] | sort), ([.windows[].id] | unique | length), all(.windows[]; .id >= 1)]')" \
  '[["gtk3-demo","kitty"],2,true]'
eq "list_tags: one line, red" "$(text 4 | jq -c '[(.tags | length), .tags[0].ink, .tags[0].clients]')" '[1,"red",2]'
eq "vimado_state: theme, no mode" "$(text 5 | jq -c '[.theme, .modal]')" '["manga-kami",null]'
eq "list_screens: one screen with the gutter" "$(text 9 | jq -c '[(.screens | length), .screens[0].gutter]')" '[1,true]'
eq "list_keys: mod + the normal key" \
  "$(text 43 | jq -c '[.keys[] | select(.description == "terminal") | .combo]')" '["Mod4+Return"]'
eq "list_rules: vimado's rules" "$(text 44 | jq '.rules | length > 0')" true

kid=$(text 3 | jq '.windows[] | select(.class == "kitty") | .id')
act_session() {
  call 10 add_tag '{"name":"two"}'
  call 11 move_to_tag "{\"id\":$kid,\"tag\":2}"
  call 12 view_tag '{"tag":2}'
  call 13 focus_window "{\"id\":$kid}"
  call 14 set_layout '{"layout":"max","tag":1}'
  call 15 move_window "{\"id\":$kid,\"x\":100,\"y\":120}"
  call 16 resize_window "{\"id\":$kid,\"width\":400,\"height\":300}"
}
msession act_session "$tmp/act.jsonl"
eq "add_tag: line 2" "$(text 10 | jq -c '[.index, .label]')" '[2,"2 two"]'
eq "move_to_tag: kitty on line 2" "$(text 11 | jq -c .tags)" '["two"]'
eq "view_tag: line 2" "$(text 12 | jq .tag)" 2
eq "focus_window: kitty focused" "$(text 13 | jq .focused)/$(ev 'return client.focus and client.focus.class')" true/kitty
eq "set_layout: line 1 is max" "$(text 14 | jq -r .layout)/$(ev 'return screen[1].tags[1].layout.name')" max/max
eq "move_window: floating at 100,120" "$(text 15 | jq -c '[.floating, .geometry.x, .geometry.y]')" '[true,100,120]'
eq "resize_window: 400x300" "$(text 16 | jq -c '[.geometry.width, .geometry.height]')" '[400,300]'

# ── modal keys (#389): typed by wtype into vimado's own Wayland display ──────
kwayland=$(ev 'return os.getenv("WAYLAND_DISPLAY")')
key() {
  XDG_RUNTIME_DIR=$krun WAYLAND_DISPLAY=$kwayland wtype "$@"
  sleep 0.4
}
mode() { ev 'local i = require("vimado.modes").info() return i and i.mode or "insert"'; }
# a terminal that appends every line it reads to a file: what reached a client
typed=$tmp/typed
: >"$typed"
# a script file: test run's argv does not keep a quoted sh -c program whole
cat >"$tmp/reader" <<EOF
#!/bin/sh
while read -r l; do printf '%s\n' "\$l" >>"$typed"; done
EOF
chmod +x "$tmp/reader"
spawn kitty --class reader "$tmp/reader"
focus_reader() {
  ev 'for _, c in ipairs(client.get()) do if c.class == "reader" then c:jump_to() end end return client.focus and client.focus.class'
}
for _ in $(seq 50); do
  [[ $(focus_reader) == reader ]] && break
  sleep 0.2
done
key ab -k Return
eq "insert: keys reach the focused Wayland client" "$(cat "$typed")" ab

# root key presses of mod+j (the capi keys behind root.keys) and the paths
# vimado's grabber and run_once report (vimado::keys)
ev '_G.vimado_rk, _G.vimado_kk = 0, 0
for _, k in ipairs(root._keys()) do
  if k.key == "j" and table.concat(k.modifiers, "+") == "Mod4" then
    k:connect_signal("press", function() _G.vimado_rk = _G.vimado_rk + 1 end)
  end
end
awesome.connect_signal("vimado::keys", function() _G.vimado_kk = _G.vimado_kk + 1 end)' >/dev/null
counts() { ev 'return _G.vimado_rk .. " " .. _G.vimado_kk'; }
key -M logo -k semicolon -m logo
eq "mod+semicolon: normal mode" "$(mode)" normal
modal_session() { call 50 vimado_state; }
msession modal_session "$tmp/modal.jsonl"
eq "vimado_state: the mode" "$(text 50 | jq -r .modal.mode)" normal
key -M logo -k j -m logo
eq "normal: mod+j goes to the grabber, not the root key (passthrough)" "$(counts)/$(mode)" "0 1/normal"
key -k Escape
# Escape is the grabber's too: vimado::keys again
eq "Escape: back to insert" "$(counts)/$(mode)" "0 2/insert"
key -M logo -k j -m logo
eq "insert: mod+j is the root key" "$(counts)" "1 3"
focus_reader >/dev/null
key c -k Return
eq "nothing typed in normal mode reached the client" "$(tail -n 1 "$typed")" c

# ── the float layer's keys (#736): kitty floats (move_window), reader tiles ──
kitty_x() { ev 'for _, c in ipairs(client.get()) do if c.class == "kitty" then return c.x end end'; }
ev 'for _, c in ipairs(client.get()) do if c.class == "kitty" then c:jump_to() end end' >/dev/null
x0=$(kitty_x)
key -M logo -M ctrl -k l -m ctrl -m logo
eq "float: mod+ctrl+l moves the floating client right" "$(( $(kitty_x) > x0 ))" 1
key -M logo -k w -m logo -k Tab
eq "float: mod+w tab focuses the tiled layer" "$(ev 'return client.focus and client.focus.class')" reader
key -M logo -k w -m logo -k z
eq "float: mod+w z hides the line's floating client" \
  "$(ev 'for _, c in ipairs(client.get()) do if c.class == "kitty" then return tostring(c.hidden) end end')" true
key -M logo -k w -m logo -k z
eq "float: mod+w z again shows it" \
  "$(ev 'for _, c in ipairs(client.get()) do if c.class == "kitty" then return tostring(c.hidden) end end')" false
# capitals by wtype's text, never -k / -M shift: its keymap gives each
# keysym a one-level key, so Shift picks no level and -k P is p (#747).
# The trace tells F from f, which do the same with one floating client.
ev '_G.vimado_typed = {}
awesome.connect_signal("vimado::keys", function(k) _G.vimado_typed[#_G.vimado_typed + 1] = table.concat(k, " ") end)' >/dev/null
typed_keys() { ev 'local t = _G.vimado_typed _G.vimado_typed = {} return table.concat(t, ",")'; }
focus_reader >/dev/null
typed_keys >/dev/null
key -M logo -k w -m logo F
eq "float: mod+w F (typed) focuses the previous floating client" \
  "$(typed_keys)/$(ev 'return client.focus and client.focus.class')" "Control+w,F/kitty"

# ── ghost cells (#738): a minimized client keeps a hollow minimap cell, `t r`
# brings one back, or picks among several in the palette ──────────────────
min_of() {
  ev "for _, c in ipairs(client.get()) do if c.class == '$1' then c.minimized = $2 end end return 'ok'" >/dev/null
}
ghosts() {
  ev 'local n = 0
    for w in pairs(screen[1].mygutter._drawable._clay_wired) do
      if rawget(w, "widget_name") == "vimado.sidebar.cells" then
        for _ in (w.vimado_text or ""):gmatch("~") do n = n + 1 end end end
    return n'
}
minimized() { ev 'local n = 0 for _, c in ipairs(client.get()) do if c.minimized then n = n + 1 end end return n'; }
focus_reader >/dev/null
min_of kitty true
sleep 0.5
eq "ghost: a minimized client keeps a ~ cell in the gutter" "$(ghosts)" 1
key -M logo -k t -m logo -k r
eq "ghost: mod+t r restores the line's one minimized client" "$(minimized)/$(ghosts)" "0/0"
ev '_G.vimado_pick = nil
  local p = require("vimado.cmdpalette") local open = p.open
  p.open = function(a) _G.vimado_pick = a p.open = open return open(a) end return "ok"' >/dev/null
min_of kitty true
min_of reader true
sleep 0.5
eq "ghost: two minimized clients, two ghosts" "$(ghosts)" 2
key -M logo -k t -m logo -k r
eq "ghost: mod+t r with several opens the pick list" \
  "$(ev 'return _G.vimado_pick and (_G.vimado_pick.title .. " " .. #_G.vimado_pick.rows) or "none"')/$(minimized)" "minimized 2/2"
ev 'local a = _G.vimado_pick require("vimado.cmdpalette").hide()
  for _, r in ipairs(a.rows) do if r.label == "reader" then a.on_pick(r) end end return "ok"' >/dev/null
eq "ghost: the pick restores that client" "$(minimized)/$(ev 'return client.focus and client.focus.class')" "1/reader"
min_of kitty false

# ── pin / unpin as verbs (#737): kitty pinned, u, unpinned after reader ──
kitty_sticky() { ev 'for _, c in ipairs(client.get()) do if c.class == "kitty" then return tostring(c.sticky) end end'; }
ev 'for _, c in ipairs(client.get()) do if c.class == "kitty" then c:jump_to() end end' >/dev/null
typed_keys >/dev/null
key -M logo -k w -m logo Piw
eq "pin: ^W P iw (typed) pins the focused client" "$(typed_keys)/$(kitty_sticky)" "Control+w,P,i,w/true"
key -M logo -k u -m logo
eq "pin: mod+u undoes it" "$(kitty_sticky)" false
key -M logo -k w -m logo Piw
key -M logo -k w -m logo U
eq "unpin: ^W U unpins it after the line's last focused word" "$(kitty_sticky)/$(ev 'local s = client.focus.screen
local cs = {}
for _, c in ipairs(client.get(s)) do
  for _, t in ipairs(c:tags()) do if t == s.selected_tag and not c.sticky then cs[#cs + 1] = c.class end end
end
return table.concat(cs, ",")')" "false/reader,kitty"
key -M logo -k u -m logo
eq "unpin: mod+u pins it again" "$(kitty_sticky)" true
ev 'for _, c in ipairs(client.get()) do if c.class == "kitty" then c.sticky = false end end' >/dev/null

# ── the scroll layout on two outputs (#608) ───────────────────────────────
# head 2's strip overflows toward head 1: every word stays on head 2's line,
# the off-strip ones parked far off (never minimized, never hidden)
wait_for() {
  for _ in $(seq 50); do
    [[ $(ev "return tostring($1)") == true ]] && return 0
    sleep 0.2
  done
  return 1
}
# $1: what, $2: a Lua condition waited for (check's own locals shadow $name, which ev reads)
holds() {
  local r=no
  wait_for "$2" && r=yes
  eq "$1" "$r" yes
}
# $1: fake_screen's arguments (Lua), run in-process as spec/somewm/screens.sh does
fake_screen() {
  ev 'vimado_scr = nil
local h
for _, x in ipairs(require("vimado.mcp.tools.dev")) do if x.name == "fake_screen" then h = x.handler end end
local co = coroutine.create(h)
local _, out = coroutine.resume(co, '"$1"')
if coroutine.status(co) == "dead" then vimado_scr = out
else out(function(v) local _, r = coroutine.resume(co, v) vimado_scr = r end) end
return "ok"' >/dev/null
  wait_for 'vimado_scr ~= nil'
}
fake_screen '{ action = "add", x = 1280, y = 0, width = 1280, height = 720 }'
holds "a second output" 'screen.count() == 2 and screen[2].mywibar ~= nil'
ev 'require("awful").screen.focus(screen[2]) return "ok"' >/dev/null
for _ in 1 2 3 4; do spawn kitty --class kstrip -e sleep 120; done
strip='local cs = {} for _, c in ipairs(client.get()) do if c.class == "kstrip" then cs[#cs + 1] = c end end'
holds "four kitties map" "(function() $strip return #cs == 4 end)()"
sleep 0.5
words() {
  ev "$strip"'
local scr, tags, parked, off = {}, {}, 0, false
for _, c in ipairs(cs) do
  scr[c.screen.index] = true
  for _, t in ipairs(c:tags()) do tags[t] = true end
  local y = c:geometry().y
  if y > 20000 or y < -20000 then parked = parked + 1 end
  off = off or c.minimized or c.hidden
end
local ns, nt, lay = 0, 0, "?"
for _ in pairs(scr) do ns = ns + 1 end
for t in pairs(tags) do nt = nt + 1; lay = t.layout.name end
return table.concat({ ns, next(scr), nt, lay, parked > 0 and "parked" or "none", tostring(off) }, " ")'
}
eq "scroll: one line on head 2, words parked, never minimized or hidden" "$(words)" "1 2 1 scroll parked false"
ev "$strip"' for _, c in ipairs(cs) do local y = c:geometry().y
  if y > 20000 or y < -20000 then client.focus = c; vimado_far = c break end end return "ok"' >/dev/null
holds "scroll: focus brings the parked word onto head 2" \
  '(function() local g = vimado_far:geometry() return vimado_far.screen.index == 2 and g.x >= 1280 and g.y < 20000 end)()'
eq "scroll: still one line on head 2 after the scroll" "$(words)" "1 2 1 scroll parked false"
fake_screen '{ action = "remove", screen = 2 }'
holds "output 2 off: the words move to head 1, none lost" \
  "(function() $strip"' if #cs ~= 4 then return false end
    for _, c in ipairs(cs) do if c.screen.index ~= 1 or c.minimized or c.hidden then return false end end
    return true end)()'
# the guarded callback of the rules test logs one traceback on purpose
check "no Lua error on the two outputs" bash -c "! grep -qE 'error executing|luaA_dofunction' '$log' && [[ \$(grep -c 'stack traceback' '$log') -le 1 ]]"

# the palette's shell ex commands (#728)
# shellcheck source=spec/somewm/ex.sh
source "$root/spec/somewm/ex.sh"

# vimado's on-screen keyboard (#464, #467): compat.fake_key types through
# root.fake_input, which wtype's exits above left without a seat keyboard (a
# modifier sets it again), and feeds a running grabber by _keygrabber.inject.
# The headless host has no pointer buttons, so a tap is the wibox's own press
# on the key's box (the bar presses the gutter so too).
focus_reader >/dev/null
eq "osk: vimado's keyboard shows on somewm" "$(ev 'local o = require("vimado.oskbar") return tostring(o.available()) .. "/" .. tostring(o.toggle())')" true/true

# the keyboard's band (#729): somewm reads no drawin struts, only a bar in its
# flow, which the somewm gutter's height (#435) must leave room for. The
# workarea stops at the keyboard, at the screen's bottom, and so do the tiled
# clients on screen 1 (the scroll strip's parked words aside); hidden, the
# workarea reaches the bottom again
osk_band='(function()
local _, kb = debug.getupvalue(require("vimado.oskbar").shown, 1)
local s, wa = screen[1], screen[1].workarea
local g, k = s.geometry, kb.wb:geometry()
if k.y + k.height ~= g.y + g.height or wa.y + wa.height > k.y then return false end
for _, c in ipairs(require("awful").client.tiled(s)) do
  local cg = c:geometry()
  if cg.y < 20000 and cg.y + cg.height + 2 * c.border_width > k.y then return false end
end
return true end)()'
holds "osk: the workarea and tiled clients stop above the keyboard" "$osk_band"
ev 'require("vimado.oskbar").toggle() return "ok"' >/dev/null
holds "osk: hidden, the workarea reaches the screen's bottom again" \
  '(function() local wa, g = screen[1].workarea, screen[1].geometry return wa.y + wa.height == g.y + g.height end)()'
ev 'require("vimado.oskbar").toggle() return "ok"' >/dev/null
holds "osk: shown again, it reserves its band again" "$osk_band"
# tap keys by keysym, action or mod id (eval takes one line)
tap() {
  local want
  want=$(printf '"%s",' "$@")
  ev 'local _, kb = debug.getupvalue(require("vimado.oskbar").shown, 1)
local d = kb.wb._drawable.drawable
for _, w in ipairs({ '"$want"' }) do
  for _, r in ipairs(kb.geo.rects) do
    local k = r.key
    if k.sym == w or k.action == w or (k.kind == "mod" and k.id == w) then
      d:emit_signal("button::press", r.x + 2, r.y + 2, 1, {})
      d:emit_signal("button::release", r.x + 2, r.y + 2, 1, {})
      break
    end
  end
end return "ok"' >/dev/null
  sleep 0.4
}
tap l Return
eq "osk: a tap types into the Wayland client (after wtype left)" "$(tail -n 1 "$typed")" l
tap shift k Return
eq "osk: a latched shift" "$(tail -n 1 "$typed")" K
tap normal
eq "osk: the vimado row's normal" "$(mode)" normal
tap Escape
eq "osk: esc reaches the grabber, not the client" "$(mode)/$(tail -n 1 "$typed")" insert/K
tap m Return
eq "osk: back in insert, keys reach the client" "$(tail -n 1 "$typed")" m
eq "osk: the toggle hides it" "$(ev 'local o = require("vimado.oskbar") o.toggle() return tostring(o.shown())')" false


# the bottom edge's reserves on somewm (#742): its frame reads bars and layer
# surfaces' exclusive zones, never a struts table. The gutter's height (#435)
# leaves room for the external keyboard's zone, and a docked client's strut is
# an invisible reserving bar; tiled clients (parked words aside) stop at both
tiled_clear='local function clear(s, x0, y0)
for _, c in ipairs(require("awful").client.tiled(s)) do
  local g, b = c:geometry(), 2 * c.border_width
  if g.y < 20000 and g.y > -20000 and (g.y + g.height + b > y0 or g.x + g.width + b > x0) then return false end
end return true end'
if command -v wvkbd-mobintl >/dev/null; then
  # wvkbd 0.21 may map no surface on somewm, on its first start above all
  # (#467): a show that maps nothing is hidden and shown again, up to three
  # times, then the checks are skipped (wvkbd's, not the reserve's)
  zone='(function() for _, x in ipairs(layer_surface.get()) do if x.mapped and x.exclusive_zone > 0 then return true end end return false end)()'
  ext_show() {
    ev 'return tostring(require("vimado.oskext").show())' >/dev/null
    for _ in 1 2 3; do
      wait_for "$zone" && return 0
      ev 'require("vimado.oskext").hide() return "ok"' >/dev/null
      sleep 1
      ev 'return tostring(require("vimado.oskext").show())' >/dev/null
    done
    wait_for "$zone"
  }
  ext_band='(function() '"$tiled_clear"'
local s, l = screen[1]
for _, x in ipairs(layer_surface.get()) do if x.mapped and x.exclusive_zone > 0 then l = x end end
if not l then return false end
local g, wa, k = s.geometry, s.workarea, l.geometry
return k.y + k.height == g.y + g.height and wa.y + wa.height <= k.y and clear(s, g.x + g.width, k.y) end)()'
  ev 'require("vimado.config").osk = { cmd = "wvkbd-mobintl" } return "ok"' >/dev/null
  if ext_show; then
    holds "osk.cmd: wvkbd's zone shows on the screen, the workarea and tiled clients stop above it" "$ext_band"
    ev 'require("vimado.oskext").hide() return "ok"' >/dev/null
    holds "osk.cmd: hidden, the workarea reaches the screen's bottom again" \
      '(function() local wa, g = screen[1].workarea, screen[1].geometry return wa.y + wa.height == g.y + g.height end)()'
    if ext_show; then
      holds "osk.cmd: shown again, its zone is reserved again" "$ext_band"
    else
      echo "SKIP osk.cmd: shown again, wvkbd mapped no surface (#467)"
    fi
  else
    echo "SKIP osk.cmd: wvkbd mapped no surface (#467)"
  fi
  ev 'require("vimado.oskext").hide() require("vimado.config").osk = {} return "ok"' >/dev/null
else
  echo "SKIP osk.cmd: wvkbd-mobintl not installed"
fi

spawn kitty --class kdock -e sleep 120
dock='local d for _, c in ipairs(client.get()) do if c.class == "kdock" then d = c end end'
holds "dock: the client maps" "(function() $dock return d ~= nil end)()"
ev "$dock"' client.focus = d d:geometry{ width = 300, height = 200 } d.floating = true return "ok"' >/dev/null
# $1: the edge; the dock is flush to the screen's edge there, the workarea and
# tiled clients stop at it, and so does the gutter at the bottom
dock_holds() {
  holds "dock: $1, the workarea and tiled clients stop at it" '(function() '"$tiled_clear"' '"$dock"'
local s = d.screen
local g, wa, c, b = s.geometry, s.workarea, d:geometry(), 2 * d.border_width
if "'"$1"'" == "right" then
  return c.x + c.width + b == g.x + g.width and wa.x + wa.width <= c.x and clear(s, c.x, g.y + g.height)
end
for _, w in ipairs(drawin.get()) do
  local e, wg = w.visible and w.bar and w.bar.edge, w:geometry()
  if (e == "left" or e == "right") and wg.y + wg.height > c.y then return false end
end
return c.y + c.height + b == g.y + g.height and wa.y + wa.height <= c.y and clear(s, g.x + g.width, c.y) end)()'
}
ev "$dock"' require("vimado.docker").dock(d, "right") return "ok"' >/dev/null
dock_holds right
ev "$dock"' require("vimado.docker").dock(d, "bottom") return "ok"' >/dev/null
dock_holds bottom
ev "$dock"' d.minimized = true return "ok"' >/dev/null
holds "dock: minimized, its strut is freed" \
  '(function() local wa, g = screen[1].workarea, screen[1].geometry return wa.y + wa.height == g.y + g.height end)()'
ev "$dock"' d.minimized = false return "ok"' >/dev/null
dock_holds bottom
ev "$dock"' require("vimado.docker").undock(d) return "ok"' >/dev/null
holds "dock: undocked, the workarea reaches the screen's bottom again" \
  '(function() local wa, g = screen[1].workarea, screen[1].geometry return wa.y + wa.height == g.y + g.height end)()'
# (each kitty of class kitty logs the rules test's traceback on purpose)
check "no Lua error after the reserves" bash -c "! grep -qE 'error executing|luaA_dofunction' '$log' && [[ \$(grep -c 'stack traceback' '$log') -le \$(grep -c 'raising on purpose' '$log') ]]"

finish
