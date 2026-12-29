#!/usr/bin/env bash
# bin/capture-ui.sh — retake the docs' UI captures in a nested Xephyr.
#
# Runs the rice from a temp copy of the working tree (so uncommitted changes
# are captured), with demo-only tweaks: a fake `mpc` that reports a track from
# the design's playlist, clean terminals (nvim --clean -n, htop, plain sh) so no
# personal shell config or paths leak, and a scratch user config.
# Writes PNG8-quantized images to docs/screenshot.png and docs/screens/.
#
# Usage: bin/capture-ui.sh [-d :N] [-o outdir] [-p WxH@DPI]...
#   -d  nested display to use (default :6); must be free
#   -o  output dir (default: <repo>/docs)
#   -p  display profile, repeatable (e.g. -p 1920x1200@144): instead of the
#       docs set, take a legibility subset per profile into
#       <outdir>/screens/dpi/<WxH>-<DPI>-<shot>.png. Default: 1440x900 at 96.
# Requires a running X session (DISPLAY), Xephyr, awesome, xdotool,
# ImageMagick 7 (magick), kitty, nvim, htop, hostname (Arch: inetutils).
# fonts/ is loaded through a private fontconfig, so an uninstalled checkout has them.
set -euo pipefail
# a private session bus: on the host's, its awesome owns the notification name
# and the nested vimado would toast a warning into every capture (#78)
[[ -z ${VIMADO_CAPTURE_BUS:-} ]] && VIMADO_CAPTURE_BUS=1 exec dbus-run-session -- "$0" "$@"

SRC="$(cd "$(dirname "$0")/.." && pwd)"
NDISP=":6"
OUT="$SRC/docs"
DPI=96
PROFILES=()

while getopts "d:o:p:h" opt; do
  case "$opt" in
    d) NDISP="$OPTARG" ;;
    o) OUT="$OPTARG" ;;
    p) PROFILES+=("$OPTARG") ;;
    *) sed -n '2,18p' "$0" | sed 's/^# \{0,1\}//'; exit 2 ;;
  esac
done

die() { printf 'capture-ui: %s\n' "$*" >&2; exit 1; }

[[ -n "${DISPLAY:-}" ]] || die "DISPLAY is unset; Xephyr needs a host X session"
for cmd in Xephyr awesome xdotool magick kitty nvim htop hostname git; do
  command -v "$cmd" >/dev/null || die "missing dependency: $cmd"
done
for p in "${PROFILES[@]}"; do
  [[ "$p" =~ ^[0-9]+x[0-9]+@[0-9]+$ ]] || die "bad profile '$p'; want WxH@DPI, e.g. 1920x1200@144"
done
[[ -e "/tmp/.X11-unix/X${NDISP#:}" ]] && die "display $NDISP is in use; pick another with -d"

HOST_DISPLAY="$DISPLAY"
TMP="$(mktemp -d -t vimado-capture.XXXX)"
XPID="" APID=""

stop() {
  # only our own PIDs: a pattern kill could hit another nested awesome.
  # awesome first and wait for it, or it logs "X server connection broke"
  if [[ -n "$APID" ]]; then kill "$APID" 2>/dev/null || true; wait "$APID" 2>/dev/null || true; fi
  if [[ -n "$XPID" ]]; then kill "$XPID" 2>/dev/null || true; wait "$XPID" 2>/dev/null || true; fi
  APID="" XPID=""
  # wait for the server socket to go away before the next start
  for _ in $(seq 20); do [[ -e "/tmp/.X11-unix/X${NDISP#:}" ]] || break; sleep 0.25; done
}
cleanup() { stop; rm -rf "$TMP"; }
trap cleanup EXIT
trap 'exit 130' INT TERM

# ── scratch copy of the working tree ────────────────────────────────────────
mkdir -p "$TMP/cfg" "$TMP/bin" "$TMP/home" "$TMP/raw"
git -C "$SRC" ls-files -z -co --exclude-standard \
  | (cd "$SRC" && tar --null -T - -cf -) | tar -xf - -C "$TMP/cfg"
# vimado leaves awful.remote out (least privilege); here run() and expect() need
# it, on the private bus
printf '\nrequire("awful.remote")\n' >>"$TMP/cfg/rc.lua"
# a scratch user config: the captures never pick up ~/.config/vimado
USERCONF="$TMP/user-config.lua"
# a scratch XDG config too: awesome writes kitty/vimado.conf there, not into the
# user's ~/.config/kitty, and the demo kittys include it (themed captures)
export XDG_CONFIG_HOME="$TMP/xdg"
# and a scratch cache: awesome keeps its launch counts and the ex history there
export XDG_CACHE_HOME="$TMP/cache"
mkdir -p "$XDG_CONFIG_HOME/kitty" "$XDG_CACHE_HOME"
printf 'include vimado.conf\n' >"$XDG_CONFIG_HOME/kitty/kitty.conf"

# no-op pkill: awesome's kitty reload would signal every kitty the user runs.
# Not needed here: start() restarts Xephyr, so the demo kittys always start
# after awesome has written vimado.conf.
printf '#!/usr/bin/env bash\n' >"$TMP/bin/pkill"
chmod +x "$TMP/bin/pkill"

# ── keep host data out of the captures (#238) ───────────────────────────────
# The nested awesome runs as the demo persona: hostname arch-tenshi (a UTS
# namespace, see start), USER kaito, and these stand-ins for what would
# otherwise list the host: ps (the palette's kill rows count processes),
# the launcher's apps (.desktop files: XDG_DATA_DIRS / XDG_DATA_HOME) and htop's
# process list, user column and host meters (apps, htoprc).
cat > "$TMP/bin/ps" <<'EOF'
#!/usr/bin/env bash
# demo ps: the processes of the demo desktop, whatever is asked. All under the
# nested awesome's pid: a nested vimado lists only processes on its own display
printf "$PPID %s\n" awesome kitty kitty kitty sh htop nvim
EOF
chmod +x "$TMP/bin/ps"
mkdir -p "$TMP/share/applications" "$TMP/home/.local/share" "$XDG_CONFIG_HOME/htop"
# the checkout's fonts, as in bin/test-xephyr.sh; the user's own stay out (XDG_DATA_HOME below)
xml() { sed 's/&/\&amp;/g; s/</\&lt;/g' <<<"$1"; }
cat >"$TMP/fonts.conf" <<EOF
<?xml version="1.0"?>
<!DOCTYPE fontconfig SYSTEM "fonts.dtd">
<fontconfig>
  <include ignore_missing="yes">$(xml "${FONTCONFIG_FILE:-/etc/fonts/fonts.conf}")</include>
  <dir>$(xml "$SRC/fonts")</dir>
</fontconfig>
EOF
export FONTCONFIG_FILE="$TMP/fonts.conf"
# gdk-pixbuf finds its image loaders (glycin) and the file types through
# XDG_DATA_DIRS too: without them no wallpaper image loads (#842)
for d in glycin-loaders mime; do
  if [[ -d "/usr/share/$d" ]]; then ln -s "/usr/share/$d" "$TMP/share/$d"; fi
done
# Categories give the launcher rows their glyph and word (vimado/apps.lua)
while IFS='|' read -r name comment categories; do
  printf '[Desktop Entry]\nType=Application\nName=%s\nGenericName=%s\nCategories=%s\nExec=true\n' \
    "$name" "$comment" "$categories" >"$TMP/share/applications/${name// /-}.desktop"
done <<'EOF'
kitty|Terminal emulator|System;TerminalEmulator;
Firefox|Web Browser|Network;WebBrowser;
Neovim|Text Editor|Utility;TextEditor;
htop|Process Viewer|System;Monitor;
mpv|Media Player|AudioVideo;Video;
GIMP|Image Editor|Graphics;
Files|File Manager|System;FileManager;
Inkscape|Vector Graphics Editor|Graphics;
EOF
# nvim 0.13 puts the hostname in its status line in an ssh session
unset SSH_TTY SSH_CONNECTION SSH_CLIENT
# no USER column, no host tasks / load / uptime meters (htop reads
# $XDG_CONFIG_HOME, exported above)
cat > "$XDG_CONFIG_HOME/htop/htoprc" <<'EOF'
fields=0 17 18 38 39 40 2 46 47 49 1
show_program_path=0
column_meters_0=LeftCPUs Memory Swap
column_meter_modes_0=1 1 1
column_meters_1=RightCPUs
column_meter_modes_1=1
EOF

cat > "$TMP/bin/mpc" <<'EOF'
#!/usr/bin/env bash
# demo mpc: a playing track from the design's playlist
case "${*: -1}" in
  status) printf 'kira-9 - lo-orbit telemetry\n[playing] #2/10   1:47/4:47 (37%%)\nvolume: 64%%\n' ;;
esac
EOF
chmod +x "$TMP/bin/mpc"

# rc.lua plus demo toasts (normal, critical, low and vimado AI),
# fired after the startup notification is gone; timeout 0 keeps them up
cat > "$TMP/cfg/notify-rc.lua" <<'EOF'
dofile("rc.lua")
local naughty, gears = require("naughty"), require("gears")
gears.timer.start_new(5, function()
  naughty.notify{ appname = "dunst", title = "ckpt saved — epoch 14", timeout = 0,
    text = "val_auc <b>0.861</b> · +0.007 since last save." }
  naughty.notify{ preset = naughty.config.presets.critical, appname = "power", timeout = 0,
    title = "Battery low", text = "5% left · plug in soon." }
  naughty.notify{ preset = naughty.config.presets.low, appname = "mpd", timeout = 0,
    title = "now playing", text = "side a · track 3" }
  naughty.notify{ appname = "vimado AI", timeout = 0, title = "done",
    text = "moved 3 windows to tag 2.", actions = { open = function() end } }
  return false
end)
EOF

# ai = {} puts the vimado AI pill before the clock; no Ollama is needed to draw it.
# the demo kittys' htop and nvim read "ht" and "vi" by their program (#710)
set_theme() { printf 'return { gutter = true, theme = "%s", ai = {} }\n' "$1" > "$USERCONF"; }

# ── session control ─────────────────────────────────────────────────────────
start() { # start WxH [rc file in the scratch copy]
  stop
  # -dpi: Xephyr reports 75 otherwise and awesome scales every font by it;
  # 96 (the default) is what Xorg gives a real desktop
  DISPLAY="$HOST_DISPLAY" Xephyr "$NDISP" -ac -dpi "$DPI" -screen "$1" >"$TMP/xephyr.log" 2>&1 &
  XPID=$!
  for _ in $(seq 40); do DISPLAY="$NDISP" xdotool getdisplaygeometry >/dev/null 2>&1 && break; sleep 0.25; done
  DISPLAY="$NDISP" xdotool getdisplaygeometry >/dev/null 2>&1 || die "Xephyr did not come up on $NDISP"
  # cd first: package.path tries ./?.lua, so require("vimado.*") loads the copy.
  # Its own hostname needs a UTS namespace, owned by a user namespace where we
  # are root; a nested one maps our uid back, so awesome runs as us. Each
  # step execs in place: APID stays awesome's pid.
  # shellcheck disable=SC2016 # $1..$3 expand in the inner sh
  (cd "$TMP/cfg" && PATH="$TMP/bin:$PATH" DISPLAY="$NDISP" VIMADO_CONFIG="$USERCONF" VIMADO_SESSION=0 \
    USER=kaito XDG_DATA_DIRS="$TMP/share" XDG_DATA_HOME="$TMP/home/.local/share" \
    exec unshare --user --map-root-user --uts sh -c 'hostname arch-tenshi &&
      exec unshare --user --map-user="$1" --map-group="$2" awesome -c "$3"' \
    sh "$(id -u)" "$(id -g)" "$TMP/cfg/${2:-rc.lua}") \
    >>"$TMP/awesome.log" 2>&1 &
  APID=$!
  sleep 3
}

key() { DISPLAY="$NDISP" xdotool key "$@"; }

apps() { # demo clients on the current tag; the newest becomes master, so nvim goes last
  local shell
  (cd "$TMP/cfg" && DISPLAY="$NDISP" HOME="$TMP/home" ENV=/dev/null exec kitty -e sh -c \
    'clear; printf "%s\n\n" "vimado · awesome v4.3"; PS1="kaito@arch-tenshi ~ \$ "; export PS1; exec sh -i' \
    >/dev/null 2>&1) &
  shell=$!
  sleep 1.2
  # htop lists the host's processes, full command lines included (other
  # sessions' prompts, paths): -p keeps it to the demo's awesome and shell
  (cd "$TMP/cfg" && DISPLAY="$NDISP" HOME="$TMP/home" kitty -e htop -p "$APID,$shell" >/dev/null 2>&1 &)
  sleep 1.2
  (cd "$TMP/cfg" && DISPLAY="$NDISP" kitty -e nvim --clean -n vimado/palette.lua >/dev/null 2>&1 &)
  sleep 2
}

layers() { # float and stick the focused client (nvim), shrunk off its tile, to show the lift and pin (#733)
  # first the previous client (mod+h; mod+j / k move lines) floats, unpinned, so a raised minimap
  # cell shows by the pin board's (#734, #735); back on nvim (mod+l) while it is still a word
  # the pointer on the top bar: a client re-tiled under it would take the focus
  DISPLAY="$NDISP" xdotool mousemove 720 2; sleep 0.3
  key super+h; sleep 0.3
  key super+z; sleep 0.3
  key --delay 120 f 1 2 K 1 2 H Escape
  sleep 1
  key super+l; sleep 0.3
  key super+z; sleep 0.3
  key --delay 120 f s 1 9 K 2 1 h 1 5 j Escape
  sleep 1
}

settle() { # park the pointer and outlast the startup notification (timeout 4s)
  DISPLAY="$NDISP" xdotool mousemove "$1" "$2"
  sleep 4
}

run() { awesome-client "$1"; } # run Lua in the nested vimado, print its answer

expect() { # expect SHOT WHAT EXPR: die, naming the shot, unless EXPR is true in the nested vimado
  local got
  got="$(run "return ($3) == true" 2>&1)" || true
  [[ "$got" == *"boolean true"* ]] || die "$1: $2 (vimado answered: ${got:-nothing}); nothing written"
}
# what a caption promises, asked right before its shot: a missed click or an
# image that doesn't load still leaves a clean desktop to photograph (#842)
expect_power() { expect "$1" "the power dialog is not open" 'require("vimado.power").is_open()'; }
expect_image() { expect "$1" "no wallpaper image is drawn" 'require("vimado.wallpaper").image(screen.primary) ~= nil'; }

expect_palette() { expect "$1" "the palette is not open" 'require("vimado.cmdpalette").query() ~= nil'; }

# vimado sometimes misses the first key sent to a fresh Xephyr; it reaches nvim
# instead, so Escape clears it there before the next try
open_launcher() {
  local _
  for _ in 1 2 3; do
    key super+r; sleep 2.5
    [[ "$(run 'return require("vimado.cmdpalette").query() ~= nil')" == *"boolean true"* ]] && return 0
    key Escape; sleep 0.5
  done
}

# not through the desk menu: its power row moves with the DPI and the open lines
open_power() { run 'require("vimado.power").open()'; sleep 1.5; }

shot() { DISPLAY="$NDISP" import -window root "$TMP/raw/$1.png"; }

png8() { magick "$1" -strip -dither None -colors 256 -define png:compression-level=9 "PNG8:$2"; }

check_log() {
  if grep -qE "stack traceback| E: awesome" "$TMP/awesome.log"; then
    sed -n '1,40p' "$TMP/awesome.log" >&2
    die "awesome logged errors during capture; nothing written"
  fi
}

# bin/record-demo.sh sources this file for the setup and helpers above
[[ "${BASH_SOURCE[0]}" == "$0" ]] || return 0

# ── profile mode: legibility subset per WxH@DPI ─────────────────────────────
if ((${#PROFILES[@]})); then
  SHOTS=(hero launcher palette layout-switcher desk-menu keyhint power notify)
  for p in "${PROFILES[@]}"; do
    res="${p%@*}" DPI="${p#*@}"
    w="${res%x*}" h="${res#*x}"
    set_theme manga-kami
    start "$res"
    apps
    settle $((w - 10)) $((h - 10))
    shot "$p-hero"
    open_launcher; expect_palette "$p-launcher"; shot "$p-launcher"
    key Escape;  sleep 1
    key super+shift+semicolon; sleep 1.5; expect_palette "$p-palette"; shot "$p-palette"
    key Escape;  sleep 1
    DISPLAY="$NDISP" xdotool keydown super; sleep 0.3
    key space; sleep 1; shot "$p-layout-switcher"
    key shift+space; sleep 0.5
    DISPLAY="$NDISP" xdotool keyup super; sleep 1
    key --delay 100 super+t n; sleep 1.5   # a new, empty line (ADR 0015, 0016: t n)
    DISPLAY="$NDISP" xdotool mousemove $((w / 4)) $((h / 5)) click 3; sleep 1; shot "$p-desk-menu"
    key Escape; sleep 1
    # key hint on the empty first line, then the power dialog over it
    printf 'return { gutter = true, theme = "manga-kami", ai = {}, keyhint = true }\n' >"$USERCONF"
    start "$res"
    settle $((w - 10)) $((h - 10)); shot "$p-keyhint"
    open_power; expect_power "$p-power"; shot "$p-power"
    set_theme manga-kami
    start "$res" notify-rc.lua
    apps
    settle $((w - 10)) $((h - 10)); shot "$p-notify"
  done
  stop
  check_log
  mkdir -p "$OUT/screens/dpi"
  for p in "${PROFILES[@]}"; do
    for name in "${SHOTS[@]}"; do png8 "$TMP/raw/$p-$name.png" "$OUT/screens/dpi/${p/@/-}-$name.png"; done
  done
  printf 'capture-ui: wrote %d profile(s) x {%s} to %s/screens/dpi/\n' \
    "${#PROFILES[@]}" "$(IFS=,; printf '%s' "${SHOTS[*]}")" "$OUT"
  exit 0
fi

# ── captures ────────────────────────────────────────────────────────────────
set_theme manga-kami
start 1440x900
apps
settle 1430 890
shot hero
key --delay 100 super+shift+z b; sleep 1.5; shot aux-hidden
key --delay 100 super+shift+z b; sleep 1.2
open_launcher; expect_palette launcher; shot launcher
key Escape;  sleep 1
key super+shift+semicolon; sleep 1.5; shot palette
# #167 row sources: windows by class, then `kill <name>` stopped at its confirm row
DISPLAY="$NDISP" xdotool type --delay 80 kitty; sleep 1; shot palette-windows
key ctrl+u; DISPLAY="$NDISP" xdotool type --delay 80 "kill htop"; sleep 1.5
key Return; sleep 1; shot palette-kill
key Escape;  sleep 0.5
key Escape;  sleep 1
key --delay 100 super+t n; sleep 2;   shot empty-tag   # a new, empty line (ADR 0015, 0016: t n)
# desk menu: right-click the desktop
DISPLAY="$NDISP" xdotool mousemove 420 200 click 3; sleep 1; shot desk-menu
key Escape; sleep 1
open_power; expect_power power; shot power
key Escape; sleep 1
# back to the line with the demo clients: on an empty line the centred "SHIIN."
# speech bubble would show through the popup's gaps as a second box
key super+1; sleep 1
# layout switcher: hold super, one step on, shot, step back (layout restored), release
DISPLAY="$NDISP" xdotool keydown super; sleep 0.3
key space; sleep 1; shot layout-switcher
key shift+space; sleep 0.5
DISPLAY="$NDISP" xdotool keyup super; sleep 1

start 900x1440
apps
settle 890 10
shot portrait

THEMES=(manga-kami manga-yoru manga-yami manga-kuro manga-shiro manga-sakura nahui-midnight nahui-paper nahui-vivid nahui-vivid-light nahui-aero nahui-vaporwave)
for theme in "${THEMES[@]}"; do
  set_theme "$theme"
  start 1440x900
  apps
  layers
  settle 1430 890
  # nahui themes that bring their own picture
  if [[ -e "$TMP/cfg/wallpapers/$theme.svg" ]]; then expect_image "theme-$theme"; fi
  shot "theme-$theme"
done

for theme in manga-kami manga-yoru nahui-midnight; do
  set_theme "$theme"
  start 1440x900 notify-rc.lua
  apps
  settle 1430 890
  shot "notify-$theme"
done

# image wallpapers on the empty first line, so no client covers them
printf 'return { gutter = true, wallpaper_mode = "panel" }\n' > "$USERCONF"
start 1440x900
settle 1430 890; expect_image wall-panel; shot wall-panel
printf 'return { gutter = true, wallpaper_mode = "full" }\n' > "$USERCONF"
start 1440x900
settle 1430 890; expect_image wall-full; shot wall-full

# key hint strip: off by default, shown while no client has focus
printf 'return { gutter = true, theme = "manga-kami", ai = {}, keyhint = true }\n' > "$USERCONF"
start 1440x900
settle 1430 890; shot keyhint

# tv density: larger bar, type and gaps for a couch-distance screen
printf 'return { gutter = true, theme = "manga-kami", ai = {}, density = "tv" }\n' > "$USERCONF"
start 1440x900
settle 1430 890; shot density-tv

# the on-screen keyboard at touch density (#464): docked with its strut, the
# bar's keyboard button lit; toggled by its global (Zk)
for theme in manga-kami nahui-midnight; do
  printf 'return { gutter = true, theme = "%s", ai = {}, density = "touch" }\n' "$theme" > "$USERCONF"
  start 1440x900
  settle 1430 10; key --delay 100 super+shift+z k; sleep 1; shot "osk-$theme"
done

# the switcher in the other skin: pictograms are the same, the chrome is not
set_theme nahui-midnight
start 1440x900
apps
settle 1430 890
key super+1; sleep 1
DISPLAY="$NDISP" xdotool keydown super; sleep 0.3
key space; sleep 1; shot layout-switcher-nahui
key shift+space; sleep 0.5
DISPLAY="$NDISP" xdotool keyup super; sleep 1

# nahui's own empty line, desk menu and power dialog
key --delay 100 super+t n; sleep 2; shot empty-tag-nahui-midnight
DISPLAY="$NDISP" xdotool mousemove 420 200 click 3; sleep 1; shot desk-menu-nahui-midnight
key Escape; sleep 1
open_power; expect_power power-nahui-midnight; shot power-nahui-midnight
key Escape; sleep 1
key super+1; sleep 1

# the launcher and palette in nahui's look (#483), both modes
for theme in nahui-midnight nahui-paper; do
  if [[ "$theme" != nahui-midnight ]]; then
    set_theme "$theme"
    start 1440x900
    apps
    settle 1430 890
    key super+1; sleep 1
  fi
  open_launcher; expect_palette "launcher-$theme"; shot "launcher-$theme"
  key Escape;  sleep 1
  key super+shift+semicolon; sleep 1.5; shot "palette-$theme"
  DISPLAY="$NDISP" xdotool type --delay 80 kitty; sleep 1; shot "palette-windows-$theme"
  key Escape;  sleep 1
done
stop

# the mode chip in every mode, both skins (#159): modal-<theme>-<mode>; the real
# modes: v visual, z client, M media, ^W p pointer (each returns to normal on Escape)
# the keygrabber needs a gap between keys (xdotool's default 12ms drops them)
mkey() { DISPLAY="$NDISP" xdotool key --delay 100 "$@"; }
for theme in manga-kami nahui-midnight; do
  printf 'return { gutter = true, theme = "%s", ai = {}, modal = true }\n' "$theme" > "$USERCONF"
  start 1440x900
  apps
  settle 1430 890
  mkey Super_L+semicolon; sleep 1; shot "modal-$theme-normal"
  mkey 3 g; sleep 0.5; shot "modal-$theme-pending"
  mkey Escape
  for pair in "v:visual" "z:client" "M:media" "ctrl+w p:pointer"; do
    # shellcheck disable=SC2086 # the key list is words
    mkey ${pair%%:*}; sleep 0.7; shot "modal-$theme-${pair##*:}"
    mkey Escape; sleep 0.5
  done
  # the register chip and the palette's reg (#596): x and "ax cut two clients
  mkey x quotedbl a x Escape; sleep 0.7; shot "registers-$theme"
  mkey super+shift+semicolon; sleep 1.5
  DISPLAY="$NDISP" xdotool type --delay 100 reg; sleep 0.7; shot "registers-palette-$theme"
  mkey Escape
  stop
done

# the key hint in normal mode and in the <C-w> submap (#162, #190): the real
# normal keytable (plain rc.lua), both skins; keyhint-mode-<theme>-{normal,window}
for theme in manga-kami nahui-midnight; do
  printf 'return { gutter = true, theme = "%s", ai = {}, modal = true, keyhint = true }\n' "$theme" > "$USERCONF"
  start 1440x900
  apps
  settle 1430 890
  mkey Super_L+semicolon; sleep 1; shot "keyhint-mode-$theme-normal"
  mkey ctrl+w; sleep 0.7; shot "keyhint-mode-$theme-window"
  # letter marks (#164): the bubble on the task (manga) and in the titlebar (nahui)
  mkey Escape; mkey m a l m b; sleep 0.7; shot "marks-$theme"
  mkey Escape
  stop
done

# the full-mode key hint panel (#220): every key of normal mode, then of <C-w>,
# on the keyhint key; keyhint-panel-<theme>-{normal,window}
for theme in manga-kami nahui-midnight; do
  printf 'return { gutter = true, theme = "%s", ai = {}, modal = true, keyhint = { show = "key" } }\n' "$theme" > "$USERCONF"
  start 1440x900
  apps
  settle 1430 890
  mkey Super_L+semicolon F1; sleep 1; shot "keyhint-panel-$theme-normal"
  mkey ctrl+w; sleep 0.7; shot "keyhint-panel-$theme-window"
  mkey Escape Escape
  stop
done

check_log

# ── write PNG8 (no visible loss on this palette, ~3x smaller) ───────────────
mkdir -p "$OUT/screens"
png8 "$TMP/raw/hero.png" "$OUT/screenshot.png"
for name in aux-hidden launcher palette palette-windows palette-kill empty-tag desk-menu power layout-switcher layout-switcher-nahui portrait wall-panel wall-full keyhint density-tv osk-manga-kami osk-nahui-midnight \
  notify-manga-kami notify-manga-yoru notify-nahui-midnight empty-tag-nahui-midnight desk-menu-nahui-midnight power-nahui-midnight "${THEMES[@]/#/theme-}" \
  $(for t in nahui-midnight nahui-paper; do printf 'launcher-%s palette-%s palette-windows-%s ' "$t" "$t" "$t"; done) \
  $(for t in manga-kami nahui-midnight; do for m in normal window; do printf 'keyhint-mode-%s-%s keyhint-panel-%s-%s ' "$t" "$m" "$t" "$m"; done; printf 'marks-%s ' "$t"; done) \
  $(for t in manga-kami nahui-midnight; do for m in normal pending visual client media pointer; do printf 'modal-%s-%s ' "$t" "$m"; done; printf 'registers-%s registers-palette-%s ' "$t" "$t"; done); do
  png8 "$TMP/raw/$name.png" "$OUT/screens/$name.png"
done
printf 'capture-ui: wrote %s and %s/{aux-hidden,launcher,palette,palette-windows,palette-kill,empty-tag,desk-menu,power,layout-switcher,layout-switcher-nahui,launcher-nahui-*,palette-nahui-*,palette-windows-nahui-*,portrait,wall-panel,wall-full,keyhint,keyhint-mode-*,keyhint-panel-*,marks-*,modal-*,density-tv,osk-*,notify-*,empty-tag-nahui-midnight,desk-menu-nahui-midnight,power-nahui-midnight,theme-*}.png\n' "$OUT/screenshot.png" "$OUT/screens"
