# shellcheck shell=bash disable=SC2154 # log: spec/somewm/run.sh's
# spec/somewm/screens.sh — screens through somewm's outputs instead of xrandr
# (#402), sourced by spec/somewm/run.sh (ev, wait_for): screens_kept runs the
# dev tools in-process (the dev tier needs a nested session). set_screen_size
# gives the headless output a custom mode with wlr-randr, session_state reads
# the outputs back from wlr-randr --json, and fake_screen adds a real headless
# output vimado dresses (the first one stays put), resizes it with wlr-randr and
# turns it off like an unplugged monitor, without a Lua error.
# wlr-randr talks to this headless somewm only: somewm hands its children its
# own WAYLAND_DISPLAY.

# $1: a dev or session tool; $2: its arguments (Lua). Starts the handler in a
# coroutine, as vimado.mcp.protocol does, and leaves its reply in vimado_screens;
# prints "ok" or the start error (eval takes one line)
screens_call() {
  ev "$(
    tr '\n' ' ' <<LUA
vimado_screens = nil
local t = {} for _, m in ipairs({ "dev", "session" }) do
  for _, x in ipairs(require("vimado.mcp.tools." .. m)) do t[x.name] = x.handler end end
local co = coroutine.create(t["$1"])
local ok, out = coroutine.resume(co, $2)
if not ok then return tostring(out) end
if coroutine.status(co) == "dead" then vimado_screens = out return "ok" end
out(function(v) local _, r = coroutine.resume(co, v) vimado_screens = r end)
return "ok"
LUA
  )"
}

# $1: tool, $2: arguments, $3: Lua over the reply r; waits for the reply
screens_reply() {
  local r
  r=$(screens_call "$1" "$2")
  [[ $r == ok ]] || {
    echo "$1: $r"
    return 1
  }
  wait_for 'vimado_screens ~= nil' || {
    echo "$1: no reply"
    return 1
  }
  ev "local r = vimado_screens return ${3//$'\n'/ }"
}

screens_kept() {
  local r from geo='local g = screen[1].geometry return g.width .. "x" .. g.height'
  from=$(($(wc -l <"$log") + 1))
  r=$(screens_reply set_screen_size '{ width = 800, height = 600 }' 'r.ok and "ok" or tostring(r.error)')
  [[ $r == ok ]] || {
    echo "set_screen_size: $r"
    return 1
  }
  wait_for "screen[1].geometry.width == 800 and screen[1].geometry.height == 600" || {
    echo "set_screen_size: screen 1 is $(ev "$geo")"
    return 1
  }
  # the wibar follows the new width
  wait_for 'screen[1].mywibar.width == 800' || {
    echo "the wibar kept width $(ev 'return screen[1].mywibar.width')"
    return 1
  }
  r=$(screens_reply session_state '{}' \
    '(function() local w = r.result.wlr_randr local o = w.outputs and w.outputs[1] or {} return table.concat({
      tostring(w.error or w.width), tostring(o.name), tostring(o.primary), tostring(o.mode),
      tostring(r.result.xrandr) }, " ") end)()')
  mcp_eq "session_state: wlr-randr's outputs" "$r" "800 HEADLESS-1 true 800x600 nil" || return 1

  # a second screen: a headless output vimado dresses, kept when the first changes
  r=$(screens_reply fake_screen '{ action = "add", x = 800, y = 0, width = 640, height = 480 }' \
    'r.ok and (r.result.screen .. " " .. r.result.count .. " " .. screen[1].geometry.x) or tostring(r.error)')
  mcp_eq "fake_screen add, screen 1 kept at x 0" "$r" "2 2 0" || return 1
  wait_for 'screen[2].mywibar ~= nil and screen[2].mygutter ~= nil' || {
    echo "fake_screen add: vimado left screen 2 bare"
    return 1
  }
  screens_reply set_screen_size '{ width = 640, height = 480 }' 'tostring(r.ok)' >/dev/null
  wait_for 'screen[1].geometry.width == 640' || {
    echo "set_screen_size with two screens: screen 1 is $(ev "$geo")"
    return 1
  }
  r=$(ev 'local g = screen[2].geometry return screen.count() .. " " .. g.x .. "," .. g.y .. " " .. g.width .. "x" .. g.height')
  mcp_eq "the added screen after a resize of the first" "$r" "2 800,0 640x480" || return 1
  r=$(screens_reply fake_screen '{ action = "resize", screen = 2, x = 1280, y = 0, width = 800, height = 600 }' \
    'tostring(r.ok or r.error)')
  mcp_eq "fake_screen resize" "$r" "true" || return 1
  wait_for 'screen[2].geometry.x == 1280 and screen[2].geometry.width == 800' || {
    echo "fake_screen resize: screen 2 is $(ev 'local g = screen[2].geometry return g.x .. "," .. g.y .. " " .. g.width .. "x" .. g.height')"
    return 1
  }
  r=$(screens_reply fake_screen '{ action = "remove", screen = 2 }' 'r.ok and r.result.count or tostring(r.error)')
  mcp_eq "fake_screen remove" "$r" "1" || return 1
  r=$(screens_reply fake_screen '{ action = "remove", screen = 1 }' 'tostring(r.error)')
  mcp_eq "fake_screen keeps the last screen" "$r" "won't remove the last screen" || return 1

  # back to the size the later checks expect
  screens_reply set_screen_size '{ width = 1280, height = 720 }' 'tostring(r.ok)' >/dev/null
  wait_for 'screen[1].geometry.width == 1280 and screen[1].geometry.height == 720' || {
    echo "set_screen_size back: screen 1 is $(ev "$geo")"
    return 1
  }
  # (screen.fake_remove would leave somewm v2.1.0 raising "invalid object"
  # from wibox/drawable.lua on every later commit, its stock rc too)
  r=$(tail -n "+$from" "$log" | grep -E -m 5 'error executing|luaA_dofunction|stack traceback' || true)
  [[ -z $r ]] || {
    echo "a Lua error with the screens changing: $r"
    return 1
  }
}
