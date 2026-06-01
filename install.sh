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

# 3. fonts
if [ "$NOFONTS" -eq 0 ]; then
  mkdir -p "$FONTDIR"
  cp "$SRC/fonts/IosevkaCharon-Bold.ttf" "$FONTDIR/"
  daruma="$FONTDIR/DarumadropOne-Regular.ttf"
  if [ ! -f "$daruma" ]; then
    url="https://github.com/google/fonts/raw/main/ofl/darumadropone/DarumadropOne-Regular.ttf"
    echo "fetching Darumadrop One TTF..."
    if command -v curl >/dev/null 2>&1; then curl -fsSL "$url" -o "$daruma" || echo "  (skip: fetch failed; title font will fall back)"
    elif command -v wget >/dev/null 2>&1; then wget -qO "$daruma" "$url" || echo "  (skip: fetch failed)"
    else echo "  (skip: no curl/wget; install Darumadrop One manually)"; fi
  fi
  fc-cache -f "$FONTDIR" >/dev/null 2>&1 || true
  echo "fonts installed to $FONTDIR"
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

Recommended JP/hand fonts (optional): Yusei Magic, Caveat, Permanent Marker.
EOF
