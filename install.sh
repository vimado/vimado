#!/usr/bin/env bash
# install.sh — install vimado into ~/.config/awesome and the fonts.
set -euo pipefail

# -P: run via the installed symlink, a logical pwd would make SRC == DEST
SRC="$(cd "$(dirname "$0")" && pwd -P)"
DEST="${XDG_CONFIG_HOME:-$HOME/.config}/awesome"
FONTDIR="$HOME/.local/share/fonts/vimado"
SYMLINK=0; NOFONTS=0

for a in "$@"; do
  case "$a" in
    --symlink)  SYMLINK=1 ;;
    --no-fonts) NOFONTS=1 ;;
    -h|--help)  echo "usage: install.sh [--symlink] [--no-fonts]"; exit 0 ;;
  esac
done

# the installed copy of a copy install: step 1 would move SRC itself away
if [ -d "$DEST" ] && [ ! -L "$DEST" ] && [ "$(cd "$DEST" && pwd -P)" = "$SRC" ]; then
  echo "install.sh: this is the installed copy ($DEST); run it from the repo checkout" >&2
  exit 1
fi

# 1. back up an existing config
if [ -e "$DEST" ] && [ ! -L "$DEST" ]; then
  bak="$DEST.bak.$(date +%Y%m%d%H%M%S)"
  echo "backing up existing config -> $bak"
  mv "$DEST" "$bak"
elif [ -L "$DEST" ]; then
  rm -f "$DEST"
fi

mkdir -p "$(dirname "$DEST")"

# 2. install config
if [ "$SYMLINK" -eq 1 ]; then
  ln -s "$SRC" "$DEST"; echo "symlinked $SRC -> $DEST"
else
  cp -r "$SRC" "$DEST"; echo "copied $SRC -> $DEST"
fi

# 3. user config overlay — seeded once, never overwritten
USERCONF="${VIMADO_CONFIG:-${XDG_CONFIG_HOME:-$HOME/.config}/vimado/config.lua}"
if [ ! -e "$USERCONF" ]; then
  mkdir -p "$(dirname "$USERCONF")"
  cp "$SRC/config.example.lua" "$USERCONF"; echo "seeded $USERCONF"
else
  echo "kept existing $USERCONF"
fi

# 4. fonts — all bundled as TTF; no network fetch required
if [ "$NOFONTS" -eq 0 ]; then
  mkdir -p "$FONTDIR"
  cp "$SRC/fonts/IosevkaCharon-Bold.ttf" "$FONTDIR/"
  cp "$SRC/fonts/darumadrop-one-v14-latin-regular.ttf" "$FONTDIR/DarumadropOne-Regular.ttf"
  cp "$SRC/fonts/yusei-magic-v16-japanese_latin-regular.ttf" "$FONTDIR/YuseiMagic-Regular.ttf"
  cp "$SRC/fonts/PermanentMarker-Regular.ttf" "$SRC/fonts/CaveatBrush-Regular.ttf" "$FONTDIR/"
  fc-cache -f "$FONTDIR" >/dev/null 2>&1 || true
  echo "fonts installed to $FONTDIR (Iosevka Charon, Darumadrop One, Yusei Magic, Permanent Marker, Caveat Brush)"
fi

cat <<'EOF'

vimado installed. Log out and pick "awesome", or reload with mod+ctrl+r.
Customize in ~/.config/vimado/config.lua (see docs/CUSTOMIZING.md).

Optional dependencies (the rice degrades gracefully without them):
  rofi          launcher        (falls back to a native menu)
  kitty         terminal        (set terminal in your config.lua)
  pamixer       volume widget   (falls back to amixer)
  nvidia-smi    gpu widget      (shows -- without it)
  mpc/playerctl now-playing     (shows -- without it)
  picom         compositing     (optional eye-candy)
EOF
