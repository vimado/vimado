#!/usr/bin/env bash
# vimado-session.sh — hand the X session to the systemd user manager, so the
# units in systemd/user/ (polkit agent, xss-lock, ...) start with vimado.
#   vimado-session.sh start [rrggbb] [autostart]
#                          import env, start vimado-session.target; autostart (the
#                          session's first start, #458): the XDG autostart apps too
#   vimado-session.sh stop   stop them (awesome quit, not restart)
# Spawned by vimado/init.lua. A no-op (exit 0) without a systemd user manager,
# or with VIMADO_SESSION=0: a nested vimado (Xephyr) must not point the real
# session's manager at its display.
set -euo pipefail

usage() {
  echo "usage: vimado-session.sh start [rrggbb] [autostart] | stop" >&2
  exit 2
}

[[ "${VIMADO_SESSION:-1}" == 0 ]] && exit 0
command -v systemctl >/dev/null 2>&1 || exit 0
systemctl --user show-environment >/dev/null 2>&1 || exit 0

# toolkit vars come from environment.d/90-vimado.conf via ~/.xinitrc (#136):
# importing them keeps the manager equal to awesome without a daemon-reload.
# WAYLAND_DISPLAY (somewm) keeps the X-only units off (#406).
VARS=(DISPLAY WAYLAND_DISPLAY XAUTHORITY DBUS_SESSION_BUS_ADDRESS XDG_SESSION_TYPE XDG_CURRENT_DESKTOP
  SSH_ASKPASS QT_QPA_PLATFORMTHEME)
# somewm started by hand (not bin/vimado-somewm) inherits a tty's session type:
# portals and toolkits in the units read these (#407)
if [[ -n "${WAYLAND_DISPLAY:-}" ]]; then
  export XDG_SESSION_TYPE=wayland
  export XDG_CURRENT_DESKTOP="${XDG_CURRENT_DESKTOP:-somewm}"
fi
# autostart entries may name vimado (OnlyShowIn=vimado;), after the window manager:
# portals go by the first entry that has a config (#458)
export XDG_CURRENT_DESKTOP="${XDG_CURRENT_DESKTOP:-awesome}"
[[ ":$XDG_CURRENT_DESKTOP:" == *:vimado:* ]] || XDG_CURRENT_DESKTOP+=:vimado
ENVFILE="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/vimado/session.env"

case "${1:-}" in
  start)
    color="${2:-}"
    [[ -z "$color" || "$color" =~ ^[0-9a-fA-F]{6}$ ]] || usage
    [[ -z "${3:-}" || "$3" == autostart ]] || usage
    set_vars=()
    for v in "${VARS[@]}"; do [[ -n "${!v:-}" ]] && set_vars+=("$v"); done
    # dbus-update-activation-environment feeds D-Bus-activated services. On a
    # private bus (xpra's dbus-launch) its --systemd half only warns, so import
    # into the manager directly too: systemctl reaches it whatever the bus (#88).
    if command -v dbus-update-activation-environment >/dev/null 2>&1; then
      dbus-update-activation-environment --systemd "${set_vars[@]}"
    fi
    systemctl --user import-environment "${set_vars[@]}"
    [[ -d "${ENVFILE%/*}" ]] || mkdir -m 700 "${ENVFILE%/*}"
    # xss-lock, as a service, is in no logind session: name awesome's
    new="VIMADO_I3LOCK_ARGS=${color:+--color=$color}
VIMADO_XSS_LOCK_ARGS=${XDG_SESSION_ID:+--session=$XDG_SESSION_ID}"
    if [[ "$(cat "$ENVFILE" 2>/dev/null)" != "$new" ]]; then
      (
        umask 077
        printf '%s\n' "$new" >"$ENVFILE"
      )
      # xss-lock reads the colour at start: a theme change restarts it. No unit
      # (`systemctl disable` removes install.sh's link) must not end the session
      systemctl --user try-restart vimado-xss-lock.service || true
    fi
    systemctl --user start --no-block vimado-session.target
    if [[ -n "${3:-}" ]]; then
      # a vimado that died without `stop` left both active under a lingering
      # manager, and starting an active target starts nothing. Apps still
      # running are PartOf= the session, not of these: they stay, once.
      # A failure is an install.sh not run again: systemctl says so, go on
      systemctl --user stop vimado-autostart.target xdg-desktop-autostart.target || true
      systemctl --user start --no-block vimado-autostart.target || true
    fi
    ;;
  stop)
    systemctl --user stop vimado-session.target
    systemctl --user unset-environment DISPLAY WAYLAND_DISPLAY XAUTHORITY XDG_SESSION_TYPE XDG_CURRENT_DESKTOP
    ;;
  *) usage ;;
esac
