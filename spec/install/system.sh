#!/usr/bin/env bash
# spec/install/system.sh — make install, and vimado run from what it installed
# (#824). The tree is laid over /usr read-only in a sandbox (bwrap, no root),
# where the checkout and the real home don't exist: whatever still needs either
# fails in spec/install/installed.sh. make test-install.
# KEEP=1 leaves the staging directory for a look, and skips make uninstall.
set -euo pipefail

root="$(cd "$(dirname "$0")/../.." && pwd -P)"
for b in bwrap Xvfb Xephyr awesome dbus-run-session desktop-file-validate systemd-analyze socat jq xterm xdotool; do
  command -v "$b" >/dev/null || {
    echo "ERROR: $b not found"
    exit 1
  }
done
tmp=$(mktemp -d)
if [[ -n ${KEEP:-} ]]; then echo "staging: $tmp"; else trap 'rm -rf "$tmp"' EXIT; fi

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
files() { (cd "$1" && find . ! -type d | sort); }

# a release tarball's content: tracked files as they are now, no git
mkdir "$tmp/src"
commit=$(git -C "$root" stash create)
git -C "$root" archive "${commit:-HEAD}" | tar -x -C "$tmp/src"
make -s -C "$tmp/src" install DESTDIR="$tmp/usr-prefix" PREFIX=/usr >/dev/null
make -s -C "$tmp/src" install DESTDIR="$tmp/local" WITHOUT_FONTS="Inter JetBrainsMono" >/dev/null

echo "== the installed files"
dest="$tmp/usr-prefix/usr"
no_paths() { ! grep -rlF -e "$tmp" -e "$root" -e @EXEC@ "$1"; }
check "none names the build directory or DESTDIR" no_paths "$tmp/usr-prefix"
check "no link dangles" test -z "$(find "$tmp/usr-prefix" "$tmp/local" -xtype l)"
check "every module is there" test -z "$(diff <(cd "$tmp/src" && find vimado -name '*.lua' | sort) <(cd "$dest/share/vimado" && find vimado -name '*.lua' | sort))"
check "the entry of a /usr/local install points there" \
  grep -qx 'Exec=/usr/local/share/vimado/bin/vimado-awesome' "$tmp/local/usr/local/share/xsessions/vimado.desktop"
fonts() { (cd "$1/share/fonts/vimado" && printf '%s\n' * | grep -E '^(Inter|InterTight|JetBrainsMono)-' | sed 's/-.*//' | sort -u | xargs); }
check "every font by default" test "$(fonts "$dest")" = "Inter InterTight JetBrainsMono"
check "WITHOUT_FONTS leaves out those families only" test "$(fonts "$tmp/local/usr/local")" = InterTight
entry_ok() { # DesktopNames: display managers read it, the validator doesn't know it
  local out
  out=$(desktop-file-validate "$1" | grep -v '"DesktopNames"') || true
  [[ -z $out ]] || {
    echo "$out"
    return 1
  }
}
check "the X11 entry is valid" entry_ok "$dest/share/xsessions/vimado.desktop"
check "the Wayland entry is valid" entry_ok "$dest/share/wayland-sessions/vimado-somewm.desktop"

echo "== vimado from the read-only tree"
sandbox=(bwrap --unshare-all --die-with-parent --ro-bind / /
  --overlay-src /usr --overlay-src "$dest" --ro-overlay /usr
  --dev /dev --proc /proc --tmpfs /tmp --tmpfs /home --tmpfs /run
  --dir /home/user --perms 0700 --dir /run/user
  --ro-bind "$root/spec/install/installed.sh" /run/t/installed.sh
  --ro-bind "$root/spec/mcp/integration/proto.sh" /run/t/proto.sh
  --clearenv --setenv PATH /usr/bin --setenv HOME /home/user --setenv LANG C.UTF-8 --setenv XDG_RUNTIME_DIR /run/user
  --chdir /home/user)
check "installed.sh" "${sandbox[@]}" dbus-run-session -- bash /run/t/installed.sh

if [[ -z ${KEEP:-} ]]; then
  echo "== make uninstall"
  mkdir -p "$tmp/local/usr/local/share/fonts/other"
  echo other >"$tmp/local/usr/local/share/fonts/other/x.ttf"
  # as with PREFIX=~/.local, where vimado AI keeps its history and a user may add a font
  echo '[]' >"$tmp/local/usr/local/share/vimado/ai-history.json"
  echo mine >"$tmp/local/usr/local/share/fonts/vimado/Mine.ttf"
  make -s -C "$tmp/src" uninstall DESTDIR="$tmp/usr-prefix" PREFIX=/usr >/dev/null
  make -s -C "$tmp/src" uninstall DESTDIR="$tmp/local" >/dev/null
  check "nothing of vimado is left" test -z "$(files "$tmp/usr-prefix")"
  check "other files stay, in vimado's directories too" test "$(files "$tmp/local" | xargs)" = \
    "./usr/local/share/fonts/other/x.ttf ./usr/local/share/fonts/vimado/Mine.ttf ./usr/local/share/vimado/ai-history.json"
fi

echo "$fails failed"
[[ "$fails" -eq 0 ]]
