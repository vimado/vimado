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

count() { run 'return #client.get()' | sed -n 's/^ *double //p'; }

spawn() { # spawn CMD...: a client on the cursor line, once it has painted
  local before now; before="$(count)"
  (cd "$TMP/cfg" && DISPLAY="$NDISP" HOME="$TMP/home" XDG_DATA_HOME="$TMP/home/.local/share" \
    ENV=/dev/null LESSHISTFILE=- exec "$@" >>"$TMP/apps.log" 2>&1) &
  for _ in $(seq 200); do now="$(count)"; [[ "$now" == "$before" ]] || break; sleep 0.1; done
  [[ "$now" != "$before" ]] || die "$1 opened no window; nothing written"
  settled "$TMP/raw/spawn.png"
}
# a steady cursor: a blinking one differs from frame to frame
win() { spawn kitty -o cursor_blink_interval=0 -e "$@"; }

# the GUI windows in view, as class=WxH+X+Y
guis() {
  run 'local r = {}
    for _, c in ipairs(screen.primary.clients) do
      local g = c:geometry()
      if c.class ~= "kitty" then r[#r + 1] = ("%s=%dx%d+%d+%d"):format(c.class, g.width, g.height, g.x, g.y) end
    end
    return table.concat(r, " ")' | sed -n 's/^ *string "\(.*\)"$/\1/p'
}

# thunar draws a generic icon until a thumbnail is there, and for good if none
# comes: look for each picture's commonest colour in its window
thumbnails() { # thumbnails FILE GEOMETRY
  local color
  for color in "${PICTURE_COLORS[@]}"; do
    (($(magick "$1" -crop "$2" +repage -shave 24x24 -fuzz 2% -fill black +opaque "$color" \
      -fill white -opaque "$color" -format '%[fx:round(mean*w*h)]' info:) > 400)) || return 1
  done
}

settled() { # settled FILE: the screen once two shots agree and the GUI windows have painted
  local f="$1" last="" now g blank
  for _ in $(seq 40); do
    DISPLAY="$NDISP" import -window root "$f"
    now="$(magick "$f" -format '%#' info:)" blank=""
    # a window that maps before it paints is one flat colour inside its inset
    for g in $(guis); do
      [[ "$g" != Thunar=* ]] || thumbnails "$f" "${g#*=}" || blank=1
      (($(magick "$f" -crop "${g#*=}" +repage -shave 24x24 -format '%k' info:) > 16)) || blank=1
    done
    [[ "$now" == "$last" && -z "$blank" ]] && return 0
    last="$now"; sleep 0.4
  done
  die "$f: the screen did not settle, or a GUI window stayed blank or without thumbnails; nothing written"
}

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

# word wrap everywhere: a word broken at the window's edge reads as cut off
prompt='PS1="kaito@arch-tenshi ~ \$ "; export PS1; exec sh -i'
shell() { win sh -c "$1; $prompt"; }
edit() { win nvim --clean -n -c 'set linebreak display= fillchars=lastline:\ ' "$1"; }
page() { win less --wordwrap "$1"; }

# ── two GUI apps, on scratch profiles ───────────────────────────────────────
# xfconfd and tumblerd are started by the bus, which is older than the scratch
# dirs: without this they would use the user's own ~/.config and ~/.cache
HOME="$TMP/home" dbus-update-activation-environment HOME XDG_CONFIG_HOME XDG_CACHE_HOME >/dev/null 2>&1
# a nested vimado writes its GTK theme only with a runtime dir of its own; not
# under $TMP, whose path can be too long for a socket
RUN="$(mktemp -d "${XDG_RUNTIME_DIR:-/tmp}/vimado-demo.XXXX")"
trap 'cleanup; rm -rf "$RUN"' EXIT
export XDG_RUNTIME_DIR="$RUN"
mkdir -p "$TMP/home/pictures" "$XDG_CONFIG_HOME/xfce4/xfconf/xfce-perchannel-xml" "$TMP/chromium/Default"
# one row of pictures: a second one would be cut off in the smallest tile
PICTURE_COLORS=()
while read -r name wallpaper; do
  cp "$SRC/wallpapers/$wallpaper.svg" "$TMP/home/pictures/$name.svg"
  PICTURE_COLORS+=("$(magick "$SRC/wallpapers/$wallpaper.svg" -resize 256x -alpha off -depth 8 \
    -format %c histogram:info: | sort -rn | sed -n '1s/.*\(#[0-9A-F]\{6\}\).*/\1/p')")
done <<'EOF'
city city
meadow nahui-aero
sunset nahui-vaporwave
EOF
# no side pane (it lists this machine's places and disks) and no path bar
cat >"$XDG_CONFIG_HOME/xfce4/xfconf/xfce-perchannel-xml/thunar.xml" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<channel name="thunar" version="1.0">
  <property name="last-side-pane" type="string" value="THUNAR_SIDEPANE_TYPE_HIDDEN_SHORTCUTS"/>
  <property name="last-location-bar" type="string" value="void"/>
  <property name="last-menubar-visible" type="bool" value="false"/>
  <property name="last-statusbar-visible" type="bool" value="false"/>
  <property name="misc-window-title-style" type="string" value="THUNAR_WINDOW_TITLE_STYLE_FOLDER_NAME_WITHOUT_THUNAR_SUFFIX"/>
  <property name="last-icon-view-zoom-level" type="string" value="THUNAR_ZOOM_LEVEL_200_PERCENT"/>
  <property name="last-view" type="string" value="ThunarIconView"/>
  <property name="misc-volume-management" type="bool" value="false"/>
</channel>
EOF
files() { spawn thunar --window "$TMP/home/pictures"; }

# the window manager's frame, not chromium's own title bar
printf '{"browser":{"custom_chrome_frame":false}}\n' >"$TMP/chromium/Default/Preferences"
cp "$SRC/wallpapers/cat-warrior.svg" "$TMP/home/cat-warrior.svg"
cat >"$TMP/home/cat-warrior.html" <<'EOF'
<!doctype html><meta charset="utf-8"><title>cat-warrior</title>
<style>html,body{margin:0;height:100%;overflow:hidden;background:#efe6d2}
img{width:100%;height:100%;object-fit:cover;display:block}</style>
<img src="cat-warrior.svg" alt="">
EOF
browse() { # no network: a proxy nobody listens on; a size, or it opens maximized
  TMPDIR="$RUN" spawn chromium --user-data-dir="$TMP/chromium" --app="file://$TMP/home/$1.html" --no-first-run \
    --no-default-browser-check --password-store=basic --disable-background-networking \
    --disable-component-update --disable-sync --proxy-server=127.0.0.1:9 --window-size=400,400
}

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
