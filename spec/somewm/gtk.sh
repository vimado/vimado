# shellcheck shell=bash disable=SC2154 # tmp, log: spec/somewm/run.sh's
# spec/somewm/gtk.sh — GTK theming on somewm (#406), sourced by
# spec/somewm/run.sh (ev, die, wait_for): gtksync sets gsettings and writes
# settings.ini, and neither writes xsettingsd's config nor asks for its unit.
# gsettings and systemctl are stubs on PATH that log their arguments: the real
# gsettings and the host's user manager are never reached.

mkdir -p "$tmp/stub" "$tmp/config" "$tmp/data"
for b in gsettings systemctl; do
  printf '#!/bin/sh\necho "$*" >>"%s"\n' "$tmp/$b.log" >"$tmp/stub/$b"
  chmod 755 "$tmp/stub/$b"
  : >"$tmp/$b.log"
done
# vimado writes GTK files from a nested session only with all three XDG dirs
# pointed away (vimado/gtk.lua), and gsettings only with VIMADO_GSETTINGS=1
export PATH=$tmp/stub:$PATH XDG_CONFIG_HOME=$tmp/config XDG_DATA_HOME=$tmp/data
export VIMADO_GSETTINGS=1 XCURSOR_THEME=vimado-probe-cursor

# $1: a gsettings call's arguments after the schema; polls the stub's log
gsettings_got() {
  local _
  for _ in $(seq 50); do
    grep -qxF "set org.gnome.desktop.interface $1" "$tmp/gsettings.log" && return 0
    sleep 0.1
  done
  return 1
}

# neither xsettingsd's config nor its unit (session_state's read of every
# unit's state, systemctl show, is no start)
no_xsettingsd() {
  [[ ! -e ${log%/log}/runtime/vimado/xsettingsd.conf && ! -e $tmp/vimado/xsettingsd.conf ]] &&
    ! grep -v '^--user show ' "$tmp/systemctl.log" | grep -q xsettingsd
}

# vimado's own settings.ini (manga-kami): the settings reached gsettings at
# start, and a tag ink change serves GTK the other slot
gtk_kept() {
  local set slot next
  for set in 'gtk-theme vimado-b' 'color-scheme prefer-light' 'font-name Inter 10' 'cursor-theme vimado-probe-cursor'; do
    gsettings_got "$set" || {
      echo "no gsettings set $set: $(cat "$tmp/gsettings.log")"
      return 1
    }
  done
  grep -q '^gtk-theme-name=vimado-a$' "$tmp/config/gtk-3.0/settings.ini" || return 1
  [[ -s $tmp/data/themes/vimado-b/gtk-3.0/gtk.css ]] || return 1
  slot=$(cat "${log%/log}/runtime/vimado/gtk-slot") || return 1
  [[ $slot == vimado-a ]] && next=vimado-b || next=vimado-a
  : >"$tmp/gsettings.log"
  ev 'local ink = require("vimado.ink") ink.set(ink.current().name == "green" and "blue" or "green") return "ok"' >/dev/null
  gsettings_got "gtk-theme $next" || {
    echo "the ink change did not flip the slot from $slot: $(cat "$tmp/gsettings.log")"
    return 1
  }
  no_xsettingsd
}

# a settings.ini the user wrote (the next boot): their values go to gsettings
gtk_user_ini() {
  printf '[Settings]\ngtk-theme-name=Probe\ngtk-icon-theme-name=ProbeIcons\n' >"$tmp/config/gtk-3.0/settings.ini"
  : >"$tmp/gsettings.log"
}
gtk_user_kept() {
  gsettings_got 'gtk-theme Probe' && gsettings_got 'icon-theme ProbeIcons' &&
    gsettings_got 'color-scheme prefer-dark' && no_xsettingsd
}
