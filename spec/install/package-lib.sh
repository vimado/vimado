# shellcheck shell=bash
# spec/install/package-lib.sh: what package-arch.sh and package-ubuntu.sh share. Runs as root in a
# throwaway container, with the source in /tree.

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
as() { # USER COMMAND...: with that user's home and nothing of root's environment
  local user="$1"
  shift
  runuser -u "$user" -- env -i PATH=/usr/bin HOME="/home/$user" LANG=C.UTF-8 "$@"
}

# session SCREENSHOT: spec/install/installed.sh as a fresh user, on what the package put in /usr
session() {
  install -Dm644 -t /run/t /tree/spec/install/installed.sh /tree/spec/mcp/integration/proto.sh
  useradd -m fresh
  install -d -m 700 -o fresh /run/user
  as fresh XDG_RUNTIME_DIR=/run/user SHOT=/tmp/shot.png dbus-run-session -- bash /run/t/installed.sh || return 1
  cp /tmp/shot.png "$1"
}

# removed FILE: none of the paths listed in FILE is left, nor anything named vimado outside the
# user's home and this test's own places
removed() {
  local f left=0
  while IFS= read -r f; do
    if [[ -L $f || -f $f ]]; then
      echo "left: $f"
      left=1
    fi
  done <"$1"
  f=$(find / -xdev \( -path /proc -o -path /home -o -path /tree -o -path /src -o -path /out -o -path /build -o -path /tmp -o -path /run \) \
    -prune -o -iname '*vimado*' -print)
  [[ -z $f ]] || {
    echo "left: $f"
    left=1
  }
  [[ $left -eq 0 ]]
}
finish() {
  echo "fresh's files after the removal:"
  (cd /home/fresh && find . -newer /run/t/installed.sh -type f | sort)
  echo "$fails failed"
  [[ $fails -eq 0 ]]
}
