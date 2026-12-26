#!/usr/bin/env bash
# install.sh — point ~/.config/awesome/rc.lua at this checkout; install the fonts.
set -euo pipefail

# -P: a symlinked ~/.config/awesome must not make SRC look like DEST
SRC="$(cd "$(dirname "$0")" && pwd -P)"
DEST="${XDG_CONFIG_HOME:-$HOME/.config}/awesome"
FONTDIR="$HOME/.local/share/fonts/vimado"
REPLACE_RC=0; NOFONTS=0; NOUNITS=0; KEPT_RC=0
MARK="-- written by vimado/install.sh"

usage() { echo "usage: install.sh [--replace-rc] [--no-fonts] [--no-units]"; }
for a in "$@"; do
  case "$a" in
    --replace-rc) REPLACE_RC=1 ;;
    --no-fonts)   NOFONTS=1 ;;
    --no-units)   NOUNITS=1 ;;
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

# 4. fonts — everything the design names is bundled as TTF (docs/ASSETS.md); no network fetch.
# A missing source file warns and moves on: fonts must not abort the rc.lua install.
if [ "$NOFONTS" -eq 0 ]; then
  mkdir -p "$FONTDIR"
  nfonts=0
  # <source in fonts/>[:<installed name>]
  for spec in \
    IosevkaCharon-Bold.ttf IosevkaCharonMono-Regular.ttf IosevkaCharonMono-Bold.ttf \
    darumadrop-one-v14-latin-regular.ttf:DarumadropOne-Regular.ttf \
    yusei-magic-v16-japanese_latin-regular.ttf:YuseiMagic-Regular.ttf \
    PermanentMarker-Regular.ttf CaveatBrush-Regular.ttf \
    InterTight-Regular.ttf InterTight-Medium.ttf InterTight-SemiBold.ttf InterTight-Bold.ttf \
    Inter-Regular.ttf JetBrainsMono-Regular.ttf JetBrainsMono-Medium.ttf JetBrainsMono-Bold.ttf; do
    from="${spec%%:*}"; to="${spec##*:}"
    if cp "$SRC/fonts/$from" "$FONTDIR/$to"; then
      nfonts=$((nfonts + 1))
    else
      echo "install.sh: could not install fonts/$from (see docs/ASSETS.md)" >&2
    fi
  done
  fc-cache -f "$FONTDIR" >/dev/null 2>&1 || true
  echo "$nfonts fonts installed to $FONTDIR (families and licences: docs/ASSETS.md)"
fi

# desktop stack: print what is missing, never fail. One row per program, the
# same rows as docs/ASSETS.md "Programs":
#   command | role | Arch package | Ubuntu package (unverified, #142) | core/optional
# <command> is looked up on PATH; `name=/abs/a:/abs/b` checks those paths instead
# (programs in a per-distro libexec dir). core: the default keys and enabled
# session units use it; optional: vimado degrades gracefully without it. A missing
# program of either tier is printed, never a failure of the install.
ASKPASS_PATHS=/usr/lib/ssh/x11-ssh-askpass:/usr/bin/ssh-askpass # Arch, then Ubuntu
askpass_path() { # first existing x11-ssh-askpass; empty (not a failure) when none
  local -a paths
  local p
  IFS=: read -ra paths <<<"$ASKPASS_PATHS"
  for p in "${paths[@]}"; do
    if [[ -x "$p" ]]; then
      printf '%s\n' "$p"
      return 0
    fi
  done
  return 0
}
STACK=(
  "kitty|terminal|kitty|kitty|core"
  "pamixer|volume widget; amixer without it|pamixer|pamixer|core"
  "brightnessctl|brightness keys|brightnessctl|brightnessctl|core"
  "thunar|file manager (file_manager)|thunar|thunar|core"
  "maim|Print keys: screenshots|maim|maim|core"
  "xclip|Print keys: copy the shot|xclip|xclip|core"
  "xss-lock|lock button, lock on suspend|xss-lock|xss-lock|core"
  "i3lock|screen locker|i3lock|i3lock|core"
  "xsettingsd|GTK apps follow the tag ink live|xsettingsd|xsettingsd|core"
  "polkit-gnome=/usr/lib/polkit-gnome/polkit-gnome-authentication-agent-1:/usr/lib/policykit-1-gnome/polkit-gnome-authentication-agent-1|polkit agent (pkexec prompts)|polkit-gnome|policykit-1-gnome|core"
  "udiskie|automount removable media|udiskie|udiskie|core"
  "playerctl|now-playing|playerctl|playerctl|optional"
  "mpc|now-playing|mpc|mpc|optional"
  "picom|compositing|picom|picom|optional"
  "nm-applet|network tray applet|network-manager-applet|network-manager-gnome|optional"
  "startx|start awesome from a tty (~/.xinitrc)|xorg-xinit|xinit|optional"
  "ssh-askpass=$ASKPASS_PATHS|ssh passphrase prompt without a tty|x11-ssh-askpass|ssh-askpass|optional"
  "qt6ct|Qt apps follow the theme and ink (opt-in: qt = true, see docs/CUSTOMIZING.md#qt)|qt6ct|qt6ct|optional"
  "Xephyr|nested test sessions and bin/vimado-tutor: test-xephyr.sh runs vimado in a nested window|xorg-server-xephyr|xserver-xephyr|optional"
  "inotifywait|dev: test-xephyr.sh -w restarts the nested awesome on edits|inotify-tools|inotify-tools|optional"
  "nvidia-smi|gpu widget|nvidia-utils|nvidia-utils-<driver version>|optional"
  # somewm (Wayland) only: checked when somewm is on PATH (INSTALL.md#somewm)
  "swaylock|somewm: screen locker|swaylock|swaylock|somewm"
  "swayidle|somewm: idle lock, blank, suspend|swayidle|swayidle|somewm"
  "wl-copy|somewm: Print keys: copy the shot|wl-clipboard|wl-clipboard|somewm"
  "wlr-randr|somewm: arrange screens|wlr-randr|wlr-randr|somewm"
)
stack_missing() {
  local -a paths
  local row name check role arch ubuntu tier p found
  for row in "${STACK[@]}"; do
    IFS='|' read -r check role arch ubuntu tier <<<"$row"
    [[ "$tier" != somewm ]] || command -v somewm >/dev/null 2>&1 || continue
    name="${check%%=*}"
    found=0
    if [[ "$check" == *=* ]]; then
      IFS=: read -ra paths <<<"${check#*=}"
      for p in "${paths[@]}"; do
        [[ -x "$p" ]] && found=1
      done
    elif command -v "$name" >/dev/null 2>&1; then
      found=1
    fi
    [[ "$found" -eq 1 ]] ||
      printf '  %-13s %-8s %s (pacman -S %s | apt install %s)\n' "$name" "$tier" "$role" "$arch" "$ubuntu"
  done
}
MISSING="$(stack_missing)"
if [[ -n "$MISSING" ]]; then
  printf 'not found (printed only, the install does not fail; core: default keys and session units; optional: vimado degrades gracefully; Ubuntu names unverified; docs/ASSETS.md):\n%s\n' "$MISSING"
fi
# D-Bus can start any of these on the first notify-send; if that is before
# awesome, it keeps the name (vimado warns at startup)
for f in /usr/share/dbus-1/services/*.service "${XDG_DATA_HOME:-$HOME/.local/share}"/dbus-1/services/*.service; do
  if [[ -f "$f" ]] && grep -qx 'Name=org.freedesktop.Notifications' "$f"; then
    printf 'another notification daemon is installed (%s): see docs/ASSETS.md "Notifications"\n' "$f"
  fi
done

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
# a renamed theme (#520) leaves our old link dangling
for t in "$KITTYDIR"/themes/vimado-*.conf; do
  if [[ -L "$t" && ! -e "$t" && "$(readlink "$t")" == */kitty/"$(basename "$t")" ]]; then
    rm -f "$t"
    echo "removed stale $t"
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

# 6. session env — one file for the user manager (environment.d(5)) and, via
# a line in ~/.xinitrc, for awesome: under xinit nothing reads environment.d
# for awesome (checked in Xephyr, #136). Seeded once; the user owns it after.
ENVFILE="${XDG_CONFIG_HOME:-$HOME/.config}/environment.d/90-vimado.conf"
if [[ ! -e "$ENVFILE" && ! -L "$ENVFILE" ]]; then
  mkdir -p "${ENVFILE%/*}"
  askpass="$(askpass_path)"
  {
    echo "# written by vimado/install.sh; yours now, install.sh never rewrites it."
    echo "# Read by the systemd user manager (environment.d(5)) and by awesome"
    echo "# through ~/.xinitrc; vimado-session.sh imports these into the manager."
    echo "# ssh passphrase prompt when there is no tty (x11-ssh-askpass)"
    if [[ -n "$askpass" ]]; then
      echo "SSH_ASKPASS=$askpass"
    else
      echo "#SSH_ASKPASS=/usr/lib/ssh/x11-ssh-askpass"
    fi
    echo "# Qt theming, opt-in (#137): uncomment, install qt6ct and set qt = true in config.lua"
    echo "#QT_QPA_PLATFORMTHEME=qt6ct"
  } >"$ENVFILE"
  echo "seeded $ENVFILE"
fi
# shellcheck disable=SC2016 # printed for ~/.xinitrc, expanded there
XINITRC_LINE='set -a; . "${XDG_CONFIG_HOME:-$HOME/.config}/environment.d/90-vimado.conf"; set +a'
if ! grep -qsF -- "$XINITRC_LINE" "${XINITRC:-$HOME/.xinitrc}"; then
  echo "session env: with startx/xinit, add this line to ~/.xinitrc before \`exec awesome\`:"
  echo "  $XINITRC_LINE"
fi

# 7. session daemons — systemd user units, linked like the kitty themes; the
# core ones enabled (a missing binary only skips its unit: Condition*), the
# optional ones (picom, nm-applet) left for the user to enable
UNITDIR="${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user"
if [[ "$NOUNITS" -eq 1 ]]; then
  :
elif ! systemctl --user show-environment >/dev/null 2>&1; then
  echo "no systemd user manager: session units not installed (docs/ASSETS.md)"
else
  # $1: a file of systemd/user/; $2: its link, replaced only if it is ours
  link_unit() {
    local f="$SRC/systemd/user/$1"
    if [[ -L "$2" && "$(readlink "$2")" == */systemd/user/"$1" ]] || [[ ! -e "$2" && ! -L "$2" ]]; then
      ln -sfn "$f" "$2"
    else
      echo "kept $2 (not ours)"
    fi
  }
  mkdir -p "$UNITDIR"
  for f in "$SRC"/systemd/user/vimado-*; do link_unit "$(basename "$f")" "$UNITDIR/$(basename "$f")"; done
  # the .desktop names under /etc/xdg/autostart of the apps vimado has a unit for
  for app in picom nm-applet polkit-gnome-authentication-agent-1; do
    d="$UNITDIR/app-$(systemd-escape "$app")@autostart.service.d"
    mkdir -p "$d"
    link_unit xdg-twin.conf "$d/vimado.conf"
  done
  systemctl --user daemon-reload
  systemctl --user enable --quiet vimado-polkit.service vimado-xss-lock.service vimado-udiskie.service vimado-xsettingsd.service
  echo "session units linked into $UNITDIR; enabled polkit, xss-lock, udiskie, xsettingsd"
  echo "  optional: systemctl --user enable vimado-picom.service vimado-nm-applet.service"
fi

# 8. somewm session entry: display managers list ~/.local/share/wayland-sessions
# only sometimes (greetd's tuigreet with --sessions, ly); GDM and SDDM read the
# system dir, which takes root, so that copy is printed, not run. TryExec hides
# the entry while somewm is not installed.
WLDIR="${XDG_DATA_HOME:-$HOME/.local/share}/wayland-sessions"
mkdir -p "$WLDIR"
cat >"$WLDIR/vimado.desktop" <<DESKTOP
[Desktop Entry]
Name=vimado (somewm)
Comment=vimado on somewm, the Wayland AwesomeWM
Exec=$SRC/bin/vimado-somewm
TryExec=somewm
Type=Application
DesktopNames=somewm
DESKTOP
echo "somewm session entry: $WLDIR/vimado.desktop"
if [[ ! -e /usr/share/wayland-sessions/vimado.desktop ]] && command -v somewm >/dev/null 2>&1; then
  echo "  for GDM/SDDM: sudo install -Dm644 $WLDIR/vimado.desktop /usr/share/wayland-sessions/vimado.desktop"
fi

# user config, so printed rather than run
if command -v thunar >/dev/null 2>&1; then
  echo "open folders from apps in thunar: xdg-mime default thunar.desktop inode/directory"
fi

if [[ "$KEPT_RC" -eq 1 ]]; then
  echo "install.sh: config and fonts installed, but vimado is not active: see the rc.lua note above" >&2
  exit 1
fi

cat <<'EOF'

vimado installed. Log out and pick "awesome" (or "vimado (somewm)"), or reload with mod+ctrl+r.
Customize in ~/.config/vimado/config.lua (see docs/CUSTOMIZING.md).
EOF
