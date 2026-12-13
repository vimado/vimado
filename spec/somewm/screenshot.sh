# shellcheck shell=bash disable=SC2154 # tmp: spec/somewm/run.sh's
# spec/somewm/screenshot.sh — the Print keys on somewm (#405), sourced by
# spec/somewm/run.sh after lock.sh (ev, wait_for, its stub dir on PATH, SHELL):
# awful.screenshot saves real PNGs under $tmp and wl-copy is a stub that keeps
# what it was fed: the host's pictures and clipboard are never touched. The
# headless host has no pointer buttons (root.fake_input does nothing), so the
# region drag is fed to the picker's own mousegrabber callback.

printf '#!/bin/sh\necho "$*" >>"%s"\ncat >"%s"\n' "$tmp/wl-copy.log" "$tmp/clipboard" >"$tmp/stub/wl-copy"
chmod 755 "$tmp/stub/wl-copy"
export XDG_PICTURES_DIR=$tmp/pictures

# $1: the variant; runs its Print key's command on a fresh clipboard
shoot() {
  rm -rf "$tmp/pictures" "$tmp/clipboard" "$tmp/wl-copy.log"
  ev "require('vimado.modes.cmd').screenshot('$1') return 'ok'"
}

# the saved PNG is $1 (WxH), on the clipboard, and its path was toasted
shot_is() {
  local f _
  for _ in $(seq 50); do
    [[ -s $tmp/clipboard ]] && break
    sleep 0.1
  done
  f=$(echo "$tmp"/pictures/Screenshots/screenshot-*.png)
  [[ -s $f ]] || { echo "no PNG saved"; return 1; }
  python3 -c 'import struct, sys
d = open(sys.argv[1], "rb").read(24)
assert d[:8] == b"\x89PNG\r\n\x1a\n", "not a PNG"
print("%dx%d" % struct.unpack(">II", d[16:24]))' "$f" >"$tmp/size"
  [[ $(cat "$tmp/size") == "$1" ]] || { echo "PNG is $(cat "$tmp/size"), not $1"; return 1; }
  cmp -s "$f" "$tmp/clipboard" || { echo "the clipboard does not hold the PNG"; return 1; }
  [[ $(cat "$tmp/wl-copy.log") == "--type image/png" ]] || { echo "wl-copy $(cat "$tmp/wl-copy.log")"; return 1; }
  wait_for "(function() for _, n in ipairs(require('naughty').active) do if n.message == '$f' then return true end end end)()" ||
    { echo "no toast with the path"; return 1; }
}

# $1: full | window | region. window needs a focused client (run.sh's probe).
screenshot_kept() {
  local r want
  case $1 in
    full)
      want=$(ev 'local w, h = root.size() return w .. "x" .. h')
      shoot full >/dev/null
      shot_is "$want" || return 1
      ;;
    window)
      ev 'client.focus = client.get()[1] return "ok"' >/dev/null
      # the client's own surface: without vimado's titlebars, as maim -i
      r='local c = client.focus local g = c:geometry() local w, h = g.width, g.height
        for _, side in ipairs({ "left", "right" }) do w = w - select(2, c["titlebar_" .. side](c)) end
        for _, side in ipairs({ "top", "bottom" }) do h = h - select(2, c["titlebar_" .. side](c)) end
        return w .. "x" .. h'
      want=$(ev "${r//$'\n'/ }")
      shoot window >/dev/null
      shot_is "$want" || return 1
      ;;
    region)
      # keep the callback the picker hands to mousegrabber.run (eval: one line)
      r='local run = mousegrabber.run mousegrabber.run = function(fn, cur) vimado_drag = fn return run(fn, cur) end
        local ok, err = pcall(require("vimado.modes.cmd").screenshot, "region") mousegrabber.run = run
        return ok and tostring(mousegrabber.isrunning()) or tostring(err)'
      rm -rf "$tmp/pictures" "$tmp/clipboard" "$tmp/wl-copy.log"
      r=$(ev "${r//$'\n'/ }")
      [[ $r == true ]] || { echo "the picker did not start: $r"; return 1; }
      # Escape cancels: nothing saved, no toast of a failure
      ev '_keygrabber.inject("Escape", true) _keygrabber.inject("Escape", false) return "ok"' >/dev/null
      wait_for 'not mousegrabber.isrunning() and not keygrabber.isrunning()' || { echo "Escape left the picker"; return 1; }
      [[ ! -e $tmp/clipboard && -z $(ls -A "$tmp/pictures/Screenshots") ]] || { echo "a cancelled shot was saved"; return 1; }
      # press at 100,50, drag to 400,250, release
      r='local run = mousegrabber.run mousegrabber.run = function(fn, cur) vimado_drag = fn return run(fn, cur) end
        require("vimado.modes.cmd").screenshot("region") mousegrabber.run = run
        vimado_drag({ x = 100, y = 50, buttons = { true, false, false } })
        vimado_drag({ x = 400, y = 250, buttons = { true, false, false } })
        vimado_drag({ x = 400, y = 250, buttons = { false, false, false } })
        return tostring(mousegrabber.isrunning())'
      r=$(ev "${r//$'\n'/ }")
      [[ $r == false ]] || { echo "the drag left the picker: $r"; return 1; }
      shot_is 300x200 || return 1
      ;;
  esac
}
