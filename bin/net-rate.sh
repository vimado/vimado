#!/bin/sh
# bin/net-rate.sh — prints the default interface's 1s tx rate, human-readable.
set -eu
dev=$(ip -o route get 1.1.1.1 2>/dev/null | awk '{for(i=1;i<=NF;i++) if($i=="dev"){print $(i+1); exit}}')
[ -z "$dev" ] && { echo "--"; exit 0; }
f="/sys/class/net/$dev/statistics/tx_bytes"
a=$(cat "$f" 2>/dev/null || echo 0); sleep 1; b=$(cat "$f" 2>/dev/null || echo 0)
d=$((b - a))
if   [ "$d" -gt 1048576 ]; then printf '%dM\n' $((d / 1048576))
elif [ "$d" -gt 1024 ];    then printf '%dK\n' $((d / 1024))
else printf '%dB\n' "$d"; fi
