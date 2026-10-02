#!/usr/bin/env bash
# install.sh — install vimado into ~/.config/awesome and the fonts.
set -euo pipefail

SRC="$(cd "$(dirname "$0")" && pwd)"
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

# 3. fonts — all bundled as TTF; no network fetch required
if [ "$NOFONTS" -eq 0 ]; then
  mkdir -p "$FONTDIR"
  cp "$SRC/fonts/IosevkaCharon-Bold.ttf" "$FONTDIR/"
  cp "$SRC/fonts/darumadrop-one-v14-latin-regular.ttf" "$FONTDIR/DarumadropOne-Regular.ttf"
  cp "$SRC/fonts/yusei-magic-v16-japanese_latin-regular.ttf" "$FONTDIR/YuseiMagic-Regular.ttf"
  fc-cache -f "$FONTDIR" >/dev/null 2>&1 || true
  echo "fonts installed to $FONTDIR (Iosevka Charon, Darumadrop One, Yusei Magic)"
fi

cat <<'EOF'

vimado installed. Log out and pick "awesome", or reload with mod+ctrl+r.

Optional dependencies (the rice degrades gracefully without them):
  rofi          launcher        (falls back to a native menu)
  kitty         terminal        (set config.terminal to change)
  pamixer       volume widget   (falls back to amixer)
  nvidia-smi    gpu widget      (shows -- without it)
  mpc/playerctl now-playing     (shows -- without it)
  picom         compositing     (optional eye-candy)

Optional extra fonts (the SFX/margin-note look degrades without them):
  Permanent Marker   big wallpaper onomatopoeia
  Caveat Brush       handwritten margin notes
EOF
