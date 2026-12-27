# shellcheck shell=bash disable=SC2154 # tmp: spec/somewm/run.sh's
# spec/somewm/lock.sh — the lock button on somewm (#404), sourced by
# spec/somewm/run.sh after gtk.sh (ev, its stub dir on PATH): the default
# power.lock runs swaylock with vimado's colours. swaylock and loginctl are stubs
# that log their arguments: nothing is locked, here or on the host.

for b in swaylock loginctl; do
  printf '#!/bin/sh\necho "$*" >>"%s"\n' "$tmp/$b.log" >"$tmp/stub/$b"
  chmod 755 "$tmp/stub/$b"
  : >"$tmp/$b.log"
done
# awful.spawn.with_shell runs $SHELL: a login shell's rc files could reset PATH
export SHELL=/bin/sh

# press the power dialog's lock button: the third button the dialog builds (the
# close ×, cancel, lock). The others' commands are blanked first. may_act: this
# session is a nested one, where the button would only toast.
lock_kept() {
  local r want _
  : >"$tmp/swaylock.log"
  r="local p = require('vimado.config').power p.suspend, p.reboot, p.shutdown = 'true', 'true', 'true'
    local awful = require('awful') local button, fns = awful.button, {}
    awful.button = function(m, b, fn) fns[#fns + 1] = fn return button(m, b, fn) end
    require('vimado.power').open() awful.button = button
    local idle = require('vimado.idle') local may_act = idle.may_act
    idle.may_act = function() return true end fns[3]() idle.may_act = may_act
    return table.concat(require('vimado.lock').argv(require('vimado.config').theme), ' ', 2)"
  want=$(ev "${r//$'\n'/ }")
  [[ $want == -f\ * ]] || {
    echo "lock button: $want"
    return 1
  }
  for _ in $(seq 50); do
    [[ -s $tmp/swaylock.log ]] && break
    sleep 0.1
  done
  [[ $(cat "$tmp/swaylock.log") == "$want" && ! -s $tmp/loginctl.log ]] || {
    echo "swaylock ran with '$(cat "$tmp/swaylock.log")', not '$want'; loginctl: '$(cat "$tmp/loginctl.log")'"
    return 1
  }
}
