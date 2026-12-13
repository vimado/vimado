# shellcheck shell=bash disable=SC2154 # tmp, log: spec/somewm/run.sh's
# spec/somewm/idle.sh — idle and DPMS on somewm (#403), sourced by
# spec/somewm/run.sh (ev, die, wait_for): vimado runs one swayidle with the
# lock and blank timeouts and no xset; an org.freedesktop.ScreenSaver inhibit
# sets awesome.idle_inhibit (which holds swayidle's timeouts) until its holder
# quits; a reload leaves exactly one swayidle. VIMADO_SESSION=0: no logind
# events (the system bus is the host's). xset is a stub on PATH that logs.

mkdir -p "$tmp/stub"
printf '#!/bin/sh\necho "$*" >>"%s"\n' "$tmp/xset.log" >"$tmp/stub/xset"
chmod 755 "$tmp/stub/xset"
: >"$tmp/xset.log"
export PATH=$tmp/stub:$PATH

# the swayidle processes of this compositor (its XDG_RUNTIME_DIR), one a line
idle_ours() {
  local run p
  run=$(ev 'return os.getenv("XDG_RUNTIME_DIR")')
  for p in $(pgrep -x swayidle || true); do
    tr '\0' '\n' <"/proc/$p/environ" 2>/dev/null | grep -qxF "XDG_RUNTIME_DIR=$run" && echo "$p"
  done
}

# vimado's swayidle: one, alive, the default knobs (600 s lock, 900 s blank)
idle_running() {
  local pid argv ours
  pid=$(ev 'return tostring(require("vimado.screensaver").swayidle_pid())')
  [[ -r /proc/$pid/cmdline ]] || {
    echo "no swayidle running (pid $pid)"
    return 1
  }
  argv=$(tr '\0' ' ' <"/proc/$pid/cmdline")
  [[ $argv == "swayidle -w timeout 600 swaylock "*" timeout 900 somewm-client dpms off resume somewm-client dpms on " ]] ||
    {
      echo "swayidle argv: $argv"
      return 1
    }
  [[ $argv != *idlehint* && $argv != *before-sleep* ]] || {
    echo "logind events in a nested vimado: $argv"
    return 1
  }
  ours=$(idle_ours)
  [[ $ours == "$pid" ]] || {
    echo "swayidle: $(echo "$ours" | wc -l) running, vimado's is $pid"
    return 1
  }
  [[ ! -s $tmp/xset.log ]] || {
    echo "xset ran: $(cat "$tmp/xset.log")"
    return 1
  }
}

# an Inhibit held by a live caller pauses idle; its exit (no UnInhibit)
# drops the cookie and resumes; SimulateUserActivity answers
idle_kept() {
  local holder r
  idle_running || return 1
  [[ $(ev 'return tostring(awesome.idle_inhibit)') == false ]] || {
    echo "idle inhibited at start"
    return 1
  }
  python3 - >"$tmp/holder.out" 2>&1 <<'PY' &
import time
from gi.repository import Gio, GLib
bus = Gio.bus_get_sync(Gio.BusType.SESSION)
r = bus.call_sync("org.freedesktop.ScreenSaver", "/org/freedesktop/ScreenSaver", "org.freedesktop.ScreenSaver",
                  "Inhibit", GLib.Variant("(ss)", ("vimado-probe", "idle check")), None, 0, -1)
print(r.unpack()[0], flush=True)
time.sleep(30)
PY
  holder=$!
  wait_for 'awesome.idle_inhibit' || {
    echo "Inhibit did not pause idle: $(cat "$tmp/holder.out")"
    kill "$holder"
    return 1
  }
  kill "$holder"
  wait "$holder" 2>/dev/null || true
  wait_for 'not awesome.idle_inhibit' || {
    echo "the holder's exit did not resume idle"
    return 1
  }
  r=$(gdbus call --session --dest org.freedesktop.ScreenSaver --object-path /org/freedesktop/ScreenSaver \
    --method org.freedesktop.ScreenSaver.SimulateUserActivity) || return 1
  [[ $r == "()" && $(ev 'return tostring(awesome.idle_inhibit)') == false ]] ||
    {
      echo "SimulateUserActivity: '$r'"
      return 1
    }
  [[ ! -s $tmp/xset.log ]] || {
    echo "xset ran: $(cat "$tmp/xset.log")"
    return 1
  }
}

# after a reload: the old swayidle gone (SIGTERM on "exit"), the new Lua
# state's one running
idle_reloaded() {
  local _
  for _ in $(seq 20); do
    idle_running >/dev/null && return 0
    sleep 0.1
  done
  idle_running
}
