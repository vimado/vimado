#!/usr/bin/env bash
# install.sh — point ~/.config/awesome/rc.lua at this checkout; install the fonts.
set -euo pipefail

# -P: a symlinked ~/.config/awesome must not make SRC look like DEST
SRC="$(cd "$(dirname "$0")" && pwd -P)"
DEST="${XDG_CONFIG_HOME:-$HOME/.config}/awesome"
FONTDIR="$HOME/.local/share/fonts/vimado"
REPLACE_RC=0; NOFONTS=0; KEPT_RC=0
MARK="-- written by vimado/install.sh"

usage() { echo "usage: install.sh [--replace-rc] [--no-fonts]"; }
for a in "$@"; do
  case "$a" in
    --replace-rc) REPLACE_RC=1 ;;
    --no-fonts)   NOFONTS=1 ;;
    -h|--help)    usage; exit 0 ;;
    *)            usage >&2; exit 2 ;;
  esac
done

stamp() { date +%Y%m%d%H%M%S; }
# <path>.bak.<ts>, suffixed .N if taken: mv onto an existing backup would nest
# into it (dir) or overwrite it (file)
bak_path() {
  local b n=1
  b="$1.bak.$(stamp)"
  while [[ -e "$b" || -L "$b" ]]; do b="$1.bak.$(stamp).$n"; n=$((n + 1)); done
  printf '%s\n' "$b"
}
# a vimado tree: this checkout, or an older copy/symlink install of one
is_vimado_tree() { [[ -f "$1/vimado/palette.lua" ]]; }
lua_str() { local s="${1//\\/\\\\}"; printf '"%s"' "${s//\"/\\\"}"; }

write_stub() {
  mkdir -p "$DEST"
  cat > "$DEST/rc.lua" <<EOF
$MARK; rerun it to refresh.
-- Customize in ~/.config/vimado/config.lua, not here (docs/CUSTOMIZING.md).
package.path = $(lua_str "$SRC/?.lua;$SRC/?/init.lua;") .. package.path
pcall(require, "luarocks.loader")
require("vimado").setup()
EOF
  echo "wrote $DEST/rc.lua -> $SRC"
}

# 1-2. ~/.config/awesome/rc.lua: a stub that loads this checkout in place.
# The rest of ~/.config/awesome is never touched.
if [[ -d "$DEST" && "$(cd "$DEST" && pwd -P)" == "$SRC" && ! -L "$DEST" ]]; then
  echo "this checkout is $DEST; its rc.lua is used as-is"
elif [[ -L "$DEST" ]] && is_vimado_tree "$DEST"; then
  # old --symlink install: drop the link only, never the checkout behind it
  rm -f "$DEST"; echo "removed old symlink install $DEST"
  write_stub
elif [[ -d "$DEST" ]] && is_vimado_tree "$DEST"; then
  # old copy install: its vimado/config.lua edits belong in the user config now
  if [[ "$SRC/" == "$(cd "$DEST" && pwd -P)/"* ]]; then
    # e.g. a worktree inside it: the mv would take this checkout along
    echo "install.sh: this checkout is inside $DEST; run it from a checkout outside $DEST" >&2
    exit 1
  fi
  bak="$(bak_path "$DEST")"
  mv "$DEST" "$bak"; echo "moved old copy install -> $bak (port any config.lua edits)"
  write_stub
elif [[ ! -e "$DEST/rc.lua" && ! -L "$DEST/rc.lua" ]] || head -n 1 "$DEST/rc.lua" | grep -qF -- "$MARK"; then
  write_stub
elif [[ "$REPLACE_RC" -eq 1 ]]; then
  bak="$(bak_path "$DEST/rc.lua")"
  mv "$DEST/rc.lua" "$bak"; echo "backed up $DEST/rc.lua -> $bak"
  write_stub
else
  KEPT_RC=1
  cat <<EOF
kept your $DEST/rc.lua. vimado replaces a whole config (tags, bars, keys,
rules), so it can't be added to an existing one. To switch, rerun with
--replace-rc (backs up rc.lua only), or make your rc.lua:
  package.path = $(lua_str "$SRC/?.lua;$SRC/?/init.lua;") .. package.path
  require("vimado").setup()
EOF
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

# 5. kitty — theme files for `kitten themes`, vimado.conf seeded once (the WM
# rewrites it); kitty.conf is the user's: print the include, never edit it
KITTYDIR="${XDG_CONFIG_HOME:-$HOME/.config}/kitty"
mkdir -p "$KITTYDIR/themes"
for f in "$SRC"/kitty/vimado-*.conf; do
  t="$KITTYDIR/themes/$(basename "$f")"
  # a symlink to some checkout's kitty/<same name> is ours (maybe an older checkout)
  if [[ -L "$t" && "$(readlink "$t")" == */kitty/"$(basename "$f")" ]] || [[ ! -e "$t" && ! -L "$t" ]]; then
    ln -sfn "$f" "$t"
  else
    echo "kept $t (not ours)"
  fi
done
echo "kitty themes linked into $KITTYDIR/themes"
if [[ ! -e "$KITTYDIR/vimado.conf" ]]; then
  cp "$SRC/kitty/vimado-manga-kami.conf" "$KITTYDIR/vimado.conf"
  echo "seeded $KITTYDIR/vimado.conf"
fi
if ! grep -qsx 'include vimado.conf' "$KITTYDIR/kitty.conf"; then
  echo "kitty: add this line to $KITTYDIR/kitty.conf to follow the vimado theme and tag ink:"
  echo "  include vimado.conf"
fi

if [[ "$KEPT_RC" -eq 1 ]]; then
  echo "install.sh: config and fonts installed, but vimado is not active: see the rc.lua note above" >&2
  exit 1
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
