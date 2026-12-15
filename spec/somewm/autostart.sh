# shellcheck shell=bash disable=SC2154,SC2034 # tmp, log: spec/somewm/run.sh's; autostart_knob is for it
# spec/somewm/autostart.sh — the user's autostart apps on somewm (#458),
# sourced by spec/somewm/run.sh (ev, wait_for) after gtk.sh, whose systemctl
# stub logs to $tmp/systemctl.log: the `autostart` commands run once and the
# XDG target is asked for once, not again on an in-place reload; with
# VIMADO_SESSION=0 neither. The D-Bus helper is a stub too: its --systemd half
# would look for the host's user manager.

printf '#!/bin/sh\n' >"$tmp/stub/dbus-update-activation-environment"
chmod 755 "$tmp/stub/dbus-update-activation-environment"
: >"$tmp/autostart.log"
# the knob: a shell string and an argv
autostart_knob="autostart = { \"echo string >>$tmp/autostart.log\", { \"sh\", \"-c\", \"echo argv >>$tmp/autostart.log\" } }"

# the commands that ran, and how often the target was started
autostart_seen() {
  echo "$(sort "$tmp/autostart.log" | xargs)," \
    "$(grep -cxF -- '--user start --no-block vimado-autostart.target' "$tmp/systemctl.log" || true)"
}

# $1: what autostart_seen must say; $2: when. The wait lets a wrong extra
# start show up too
autostart_is() {
  local got
  sleep 1.5
  got=$(autostart_seen)
  [[ $got == "$1" ]] || {
    echo "$2: ran '$got', want '$1'"
    return 1
  }
}

autostart_reloaded() {
  local n _
  n=$(grep -c 'hot-reload: complete' "$log" || true)
  ev 'awesome.restart()' >/dev/null || true
  for _ in $(seq 100); do
    (($(grep -c 'hot-reload: complete' "$log" || true) > n)) && break
    sleep 0.1
  done
  (($(grep -c 'hot-reload: complete' "$log" || true) > n)) || {
    echo "no reload completed"
    return 1
  }
  wait_for 'package.loaded["vimado"] ~= nil and screen.count() >= 1' || return 1
  # the session script did run again, without the autostart target
  autostart_is "$1" "after a reload" || return 1
  (($(grep -cxF -- '--user start --no-block vimado-session.target' "$tmp/systemctl.log" || true) == 2)) || {
    echo "vimado-session.target not started twice: $(cat "$tmp/systemctl.log")"
    return 1
  }
}
