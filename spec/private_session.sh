# shellcheck shell=bash
# spec/private_session.sh — sourced first by every integration script: runs that script again on
# its own D-Bus and in a throwaway home, then fails it if a file vimado writes changed in the real
# one. vimado under test saves its AI history, ex history, kitty, GTK and Qt files like any other.
#
# Always, even with a bus in the environment: a desktop session exports one, so the test
# awesome would share it and awesome-client could talk to the wrong awesome.

if [[ -z ${VIMADO_TEST_BUS:-} ]]; then
  real_files=(
    "${XDG_CONFIG_HOME:-$HOME/.config}"/{vimado,kitty/vimado.conf,gtk-3.0,gtk-4.0,qt6ct}
    "${XDG_DATA_HOME:-$HOME/.local/share}"/{vimado,onboard,themes/vimado-a,themes/vimado-b}
    "${XDG_CACHE_HOME:-$HOME/.cache}/awesome"
  )
  # path, size, mtime and link target of each; a missing one lists nothing
  real_state() { find "${real_files[@]}" -printf '%p %s %T@ %l\n' 2>/dev/null | sort || true; }

  home=$(mktemp -d)
  trap 'rm -rf "$home"' EXIT
  mkdir -p "$home"/{.config,.local/share,.local/state,.cache}
  # only read: the fonts install.sh put there, rocks installed with --local
  fonts=${XDG_DATA_HOME:-$HOME/.local/share}/fonts
  [[ ! -d $fonts ]] || ln -s "$fonts" "$home/.local/share/fonts"
  [[ ! -d $HOME/.luarocks ]] || ln -s "$HOME/.luarocks" "$home/.luarocks"

  before=$(real_state)
  rc=0
  VIMADO_TEST_BUS=1 HOME=$home XDG_CONFIG_HOME=$home/.config XDG_DATA_HOME=$home/.local/share \
    XDG_STATE_HOME=$home/.local/state XDG_CACHE_HOME=$home/.cache \
    dbus-run-session -- "$0" "$@" || rc=$?
  # strings, not streams: a home without any of the files is an empty string both times
  after=$(real_state)
  if [[ "$after" != "$before" ]]; then
    printf 'FAIL %s changed the real home (or a WM running there did):\n' "$0" >&2
    diff <(printf '%s\n' "$before") <(printf '%s\n' "$after") >&2 || true
    [[ $rc -ne 0 ]] || rc=1
  fi
  exit "$rc"
fi
