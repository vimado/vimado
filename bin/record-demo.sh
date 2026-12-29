#!/usr/bin/env bash
# bin/record-demo.sh — remake docs/demo.gif, the README's recording of window editing.
#
# Usage: bin/record-demo.sh [-d :N] [-o outdir]
#   -d  nested display to use (default :6); must be free
#   -o  output dir (default: <repo>/docs)
# The setup is bin/capture-ui.sh's (temp copy, private bus, demo host and user,
# scratch config), and so are the requirements, plus chromium, thunar and tumbler
# (thunar's thumbnails).
#
# Types the keys of the script below into a real vimado, one at a time, and
# takes one frame per key once the windows have settled. The GIF holds each
# frame long enough to read, so its pace is set here, not measured. The strip
# under the screen is added when encoding, from the same table as the keys.
# After each command it asks vimado for the windows on each line, and writes
# nothing if they aren't the expected ones.
set -euo pipefail

# shellcheck source=bin/capture-ui.sh
source "$(dirname "$0")/capture-ui.sh" "$@"

for cmd in chromium thunar; do
  command -v "$cmd" >/dev/null || die "missing dependency: $cmd"
done

W=1000 H=640 STRIP=72
FRAMES=()   # magick arguments: -delay N file ...

mkey() { DISPLAY="$NDISP" xdotool key --delay 100 "$@"; }

# windows per line, as "6 2 2"; cut ones keep a tag but are hidden
lines() {
  run 'local n = {}
    for _, t in ipairs(screen.primary.tags) do
      local shown = 0
      for _, c in ipairs(t:clients()) do if not c.hidden then shown = shown + 1 end end
      n[#n + 1] = shown
    end
    return table.concat(n, " ")' | sed -n 's/^ *string "\(.*\)"$/\1/p'
}

want() { # want "6 2 2" WHERE
  local got; got="$(lines)"
  [[ "$got" == "$1" ]] || die "$2: windows per line are '$got', not '$1'; nothing written"
}

frame() { # frame CENTISECONDS KEYS TEXT: the screen as it is, over a strip with both
  local n="${#FRAMES[@]}" f
  f="$TMP/raw/demo-$(printf '%03d' "$n").png"
  settled "$f"
  magick "$f" -background '#1a1a1a' -gravity south -splice "0x$STRIP" \
    -font "$SRC/fonts/JetBrainsMono-Bold.ttf" -pointsize 38 -fill '#ffd23f' \
    -gravity southwest -annotate +28+12 "$2" \
    -font "$SRC/fonts/InterTight-SemiBold.ttf" -pointsize 28 -fill '#ffffff' \
    -annotate +150+18 "$3" "$f"
  FRAMES+=(-delay "$1" "$f")
}

command_() { # command_ LINES TEXT KEY...: a frame per key; TEXT comes with the last one
  local lines_after="$1" text="$2" typed="" k
  shift 2
  while (($#)); do
    k="$1"; shift
    mkey "$k"
    case "$k" in period) typed+="." ;; *) typed+="$k" ;; esac
    if (($#)); then sleep 0.3; frame 35 "$typed" ""; else sleep 0.7; frame 210 "$typed" "$text"; fi
  done
  want "$lines_after" "$typed"
}

gui_setup

# ── the document: a paragraph of three lines, then one of a single line ─────
# Two windows a line in the paragraph: a put makes new lines, in the default
# scroll layout, which shows two whole columns.
# chromium's --app windows are pop-ups, which vimado floats: the rule tiles this one
cat >"$USERCONF" <<'EOF'
return { gutter = true, theme = "manga-kami", modal = true,
  client_rules = { { rule = { class = "Chromium" }, properties = { floating = false } } } }
EOF
start "${W}x$H"
browse cat-warrior;     edit vimado/marks.lua
mkey super+semicolon 0 t n i
edit theme.lua;         page CHANGELOG.md
mkey super+semicolon 0 t n i
edit vimado/ink.lua;    shell 'ls wallpapers'
mkey super+semicolon 0 t n t p t l a i
shell 'printf "%s\n" "vimado · awesome v4.3"'
page LICENSE;           edit README.md
shell 'cal';            files
shell 'ls bin | head -n 6'
mkey super+semicolon 0 g g
# the pointer on the bar: a window re-tiled under it would take the focus
DISPLAY="$NDISP" xdotool mousemove $((W / 2)) 2; sleep 1
want "2 2 2 6" "setup"

# ── the script; it ends where it starts, so the GIF loops ───────────────────
frame 170 "" "Tags are lines, windows are words."
command_ "6"       "cut the paragraph: 3 lines, 6 windows"  d i p
command_ "6 2 2 2" "put it back below: now lines 2 to 4"    p
command_ "2 2 2 6" "undo both: lines 1 to 3 again"          2 u
command_ "2 2 2 4" "cut 2 windows"                          2 x
command_ "2 2 2 2" "repeat: cut 2 more"                     period
command_ "2 2 2 6" "undo both"                              2 u
command_ "2 2 2 6" "go to the first line"                   g g
stop
check_log

mkdir -p "$OUT"
# one palette for all frames, no dither: colours stay put from frame to frame
magick "${FRAMES[@]}" -strip -dither None +remap -layers OptimizeFrame -loop 0 "$OUT/demo.gif"
printf 'record-demo: wrote %s (%s bytes)\n' "$OUT/demo.gif" "$(stat -c %s "$OUT/demo.gif")"
