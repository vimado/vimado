#!/usr/bin/env bash
# spec/install/setup.sh — bin/vimado-setup and install.sh, and their --undo
# (#824), in a throwaway HOME. systemctl, fc-cache and gsettings are stubs: the
# real user manager would enable units in the real home. make test-setup.
set -euo pipefail

root="$(cd "$(dirname "$0")/../.." && pwd -P)"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir "$tmp/bin"
unset VIMADO_CONFIG XINITRC XDG_CONFIG_HOME XDG_DATA_HOME XDG_RUNTIME_DIR DBUS_SESSION_BUS_ADDRESS
export HOME="$tmp/unset" PATH="$tmp/bin:$PATH"

printf '#!/bin/sh\nexit 0\n' >"$tmp/bin/fc-cache"
printf "#!/bin/sh\necho \"'Adwaita'\"\n" >"$tmp/bin/gsettings"
# enable as systemd does it: a link in the WantedBy= target's .wants
cat >"$tmp/bin/systemctl" <<'EOF'
#!/bin/sh
u="$HOME/.config/systemd/user"
case " $* " in *" enable "*)
  mkdir -p "$u/graphical-session.target.wants"
  for a; do case $a in *.service) ln -sf "$(readlink "$u/$a")" "$u/graphical-session.target.wants/$a" ;; esac; done ;;
esac
EOF
# a box without systemd (CI's alpine) has no systemd-escape: escape as it does,
# / to - and \xNN for the rest of what isn't [A-Za-z0-9:_.] or is a leading .
command -v systemd-escape >/dev/null || cat >"$tmp/bin/systemd-escape" <<'EOF'
#!/usr/bin/env bash
out=()
for s; do
  e=""
  for ((i = 0; i < ${#s}; i++)); do
    c=${s:i:1}
    if [[ $c == / ]]; then e+=-
    elif [[ $c == [A-Za-z0-9:_] || ($c == . && $i -gt 0) ]]; then e+=$c
    else e+=$(printf '\\x%02x' "'$c"); fi
  done
  out+=("$e")
done
echo "${out[*]}"
EOF
chmod +x "$tmp"/bin/*

fails=0
check() { # NAME COMMAND...
  local name="$1"
  shift
  if "$@"; then
    echo "ok   $name"
  else
    echo "FAIL $name"
    fails=$((fails + 1))
  fi
}
same() { [[ "$1" == "$2" ]] || {
  diff <(printf '%s\n' "$1") <(printf '%s\n' "$2") | head -n 20
  return 1
}; }
missing() { [[ ! -e "$1" && ! -L "$1" ]]; }
# every path under HOME: files with their content, links with their target
snap() { (cd "$HOME" && find . \( -type l -printf '%p -> %l\n' \) -o \( -type d -printf '%p/\n' \) -o \( -type f -printf '%p ' -exec sha256sum {} \; \) | sort); }
new_home() { HOME="$tmp/$1" && mkdir "$HOME"; }
run() { "$@" >"$tmp/out" 2>&1 || {
  cat "$tmp/out"
  return 1
}; }
said() { grep -qF -- "$1" "$tmp/out"; }

# what vimado writes once it has run (vimado/gtksync.lua, qtsync.lua, oskext.lua)
fake_vimado_run() {
  local slot
  mkdir -p "$HOME"/.config/gtk-{3,4}.0 "$HOME/.config/qt6ct/colors" "$HOME/.local/share/onboard/themes"
  lua5.3 - "$root" "$HOME" <<'EOF'
    package.path = arg[1] .. "/?.lua;" .. package.path
    local gtk, qt, onboard = require("vimado.gtk"), require("vimado.qt"), require("vimado.onboard")
    local function put(path, text) local f = assert(io.open(arg[2] .. path, "w")); f:write(text); f:close() end
    local id = "manga-kami"
    put("/.config/gtk-3.0/settings.ini", gtk.settings_ini(id))
    put("/.config/gtk-4.0/settings.ini", gtk.settings_ini(id, 4))
    put("/.config/gtk-4.0/gtk.css", gtk.gtk4(id))
    put("/.config/qt6ct/colors/vimado.conf", qt.scheme(id))
    put("/.config/qt6ct/qt6ct.conf", qt.conf("/x"))
    for name, text in pairs(onboard.files(id)) do put("/.local/share/onboard/themes/" .. name, text) end
EOF
  for slot in vimado-a vimado-b; do
    mkdir -p "$HOME/.local/share/themes/$slot"/gtk-{3,4}.0
    cp "$root/gtk/vimado-manga-kami.gtk3.css" "$HOME/.local/share/themes/$slot/gtk-3.0/gtk.css"
    cp "$root/gtk/vimado-manga-kami.gtk4-theme.css" "$HOME/.local/share/themes/$slot/gtk-4.0/gtk.css"
  done
}

echo "== vimado-setup beside an existing desktop"
new_home beside
mkdir -p "$HOME"/.config/{awesome,kitty/themes,gtk-3.0} "$HOME/.local/share"
echo '-- my rc' >"$HOME/.config/awesome/rc.lua"
echo 'font_size 12' >"$HOME/.config/kitty/kitty.conf"
echo 'mine' >"$HOME/.config/kitty/themes/vimado-manga-kuro.conf"
printf '[Settings]\ngtk-theme-name=Mine\n' >"$HOME/.config/gtk-3.0/settings.ini"
before=$(snap)
run "$root/bin/vimado-setup" -n
check "-n changes nothing" same "$before" "$(snap)"
check "-n says what it would do" said "would: seeded $HOME/.config/vimado/config.lua"
run "$root/bin/vimado-setup"
check "config.lua seeded" cmp -s "$root/config.example.lua" "$HOME/.config/vimado/config.lua"
check "kitty theme linked" test -e "$HOME/.config/kitty/themes/vimado-manga-kami.conf"
once=$(snap)
run "$root/bin/vimado-setup"
check "a second run changes nothing" same "$once" "$(snap)"
run "$root/bin/vimado-setup" --undo -n
check "--undo -n changes nothing" same "$once" "$(snap)"
run "$root/bin/vimado-setup" --undo
check "--undo leaves the home as it was" same "$before" "$(snap)"
run "$root/bin/vimado-setup" --undo
check "a second --undo changes nothing" same "$before" "$(snap)"

echo "== what the user changed stays"
new_home edited
run "$root/bin/vimado-setup"
echo '-- edited' >>"$HOME/.config/vimado/config.lua"
echo 'QT_QPA_PLATFORMTHEME=qt6ct' >>"$HOME/.config/environment.d/90-vimado.conf"
echo 'cursor red' >"$HOME/.config/kitty/vimado.conf"
echo 'include vimado.conf' >"$HOME/.config/kitty/kitty.conf"
run "$root/bin/vimado-setup" --undo
check "edited config.lua kept" test -f "$HOME/.config/vimado/config.lua"
check "and named" said "kept $HOME/.config/vimado/config.lua"
check "edited session env kept" test -f "$HOME/.config/environment.d/90-vimado.conf"
check "own vimado.conf kept" test -f "$HOME/.config/kitty/vimado.conf"
check "kitty.conf's include named" said "yours to remove"

echo "== VIMADO_CONFIG outside ~/.config: only the file goes"
new_home custom
mkdir "$HOME/dots"
VIMADO_CONFIG="$HOME/dots/config.lua" run "$root/bin/vimado-setup"
VIMADO_CONFIG="$HOME/dots/config.lua" run "$root/bin/vimado-setup" --undo
check "its directory stays" same "./ ./dots/" "$(snap | grep -v config/ | xargs)"

echo "== a read-only tree reached through a link"
mkdir -p "$tmp/tree"
cp -R "$root/bin" "$root/kitty" "$root/config.example.lua" "$tmp/tree/"
chmod -R a-w "$tmp/tree"
ln -s "$tmp/tree/bin/vimado-setup" "$tmp/bin/vimado-setup-link"
new_home readonly
run vimado-setup-link
check "the seeds are writable" test -w "$HOME/.config/vimado/config.lua" -a -w "$HOME/.config/kitty/vimado.conf"
chmod -R u+w "$tmp/tree"

echo "== install.sh, then --undo"
new_home fresh
mkdir -p "$HOME/.config" "$HOME/.local/share"
before=$(snap)
run "$root/install.sh"
check "stub written" grep -qF "$root/?.lua" "$HOME/.config/awesome/rc.lua"
entry="$HOME/.local/share/wayland-sessions/vimado.desktop"
check "the somewm entry loads the stub" grep -qxF "Exec=$root/bin/vimado-somewm -c $HOME/.config/awesome/rc.lua" "$entry"
check "units enabled" test -L "$HOME/.config/systemd/user/graphical-session.target.wants/vimado-polkit.service"
once=$(snap)
run "$root/install.sh"
check "a second run changes nothing" same "$once" "$(snap)"
run "$root/install.sh" --undo -n
check "--undo -n changes nothing" same "$once" "$(snap)"
fake_vimado_run
run "$root/install.sh" --undo
check "--undo leaves the home as it was" same "$before" "$(snap)"

echo "== --undo without diffutils: Arch's base has no cmp"
new_home nocmp
mkdir -p "$HOME/.config" "$HOME/.local/share"
before=$(snap)
run "$root/install.sh"
font=$(cd "$HOME" && find .local/share/fonts -name '*.ttf' | sort | head -n 1)
# every command but diffutils' own, the stubs first
mkdir "$tmp/nodiff"
for dir in /usr/bin /bin; do
  find "$dir/" -maxdepth 1 ! -type d ! -name cmp ! -name diff ! -name diff3 ! -name sdiff -exec ln -sf -t "$tmp/nodiff" {} +
done
nodiff() { PATH="$tmp/bin:$tmp/nodiff" run "$@"; }
check "no cmp there" test -z "$(PATH="$tmp/bin:$tmp/nodiff" command -v cmp)"
echo mine >"$HOME/$font"
nodiff "$root/install.sh" --undo
check "a font that isn't the checkout's stays" said "kept $HOME/$font (not this checkout's)"
rm "$HOME/$font"
(cd "$HOME" && rmdir -p "${font%/*}" 2>/dev/null) || true
mkdir -p "$HOME/.config" "$HOME/.local/share"
check "the rest leaves the home as it was" same "$before" "$(snap)"

echo "== install.sh --replace-rc keeps the old rc.lua reachable"
new_home replaced
mkdir -p "$HOME/.config/awesome"
echo '-- my rc' >"$HOME/.config/awesome/rc.lua"
run "$root/install.sh" --replace-rc
run "$root/install.sh" --undo
check "the stub is gone" missing "$HOME/.config/awesome/rc.lua"
check "the backup is there" grep -qx -- '-- my rc' "$HOME"/.config/awesome/rc.lua.bak.*
check "and named" said "your earlier config: $HOME/.config/awesome/rc.lua.bak."

echo "== install.sh from a second checkout: optional units the user enabled move along"
second="$tmp/second"
mkdir "$second"
cp -R "$root"/{install.sh,bin,config.example.lua,fonts,kitty,sessions,systemd,vimado} "$second/"
new_home moved
mkdir -p "$HOME/.config" "$HOME/.local/share"
units="$HOME/.config/systemd/user"
wants="$units/graphical-session.target.wants"
picom="$wants/vimado-picom.service" applet="$wants/vimado-nm-applet.service"
run "$root/install.sh"
run systemctl --user enable vimado-picom.service
run "$second/install.sh"
check "an enabled one points at the second checkout" same "$second/systemd/user/vimado-picom.service" "$(readlink "$picom")"
check "one that was off stays off" missing "$applet"
check "no link points at the first checkout" same "" "$(find "$units" -type l -lname "$root/*")"
ln -s /gone/systemd/user/vimado-nm-applet.service "$applet" # a deleted checkout's
ln -sfn /elsewhere/picom.service "$picom"           # the user's own unit under our name
run "$second/install.sh"
check "a link to something else stays" same /elsewhere/picom.service "$(readlink "$picom")"
check "and is named" said "kept $picom (not ours)"
check "one to another install's unit is renewed" same "$second/systemd/user/vimado-nm-applet.service" "$(readlink "$applet")"
ln -sfn "$root/systemd/user/vimado-picom.service" "$picom"
run "$second/install.sh"
run "$second/install.sh" --undo
check "--undo removes the renewed links" missing "$picom"
check "both of them" missing "$applet"

echo "== install.sh keeps an rc.lua that isn't its own"
new_home foreign
mkdir -p "$HOME/.config/awesome"
echo '-- my rc' >"$HOME/.config/awesome/rc.lua"
rc=0
"$root/install.sh" >"$tmp/out" 2>&1 || rc=$?
check "exits 1: vimado is not active" test "$rc" -eq 1
run "$root/install.sh" --undo
check "--undo keeps it too" grep -qx -- '-- my rc' "$HOME/.config/awesome/rc.lua"

echo "$fails failed"
[[ "$fails" -eq 0 ]]
