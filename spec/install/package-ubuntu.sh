#!/usr/bin/env bash
# spec/install/package-ubuntu.sh DISTRO [DEB]: build, check, install, run, remove and purge the .deb. Runs
# as root in the container spec/install/package.sh starts, with the source in /tree. With DEB, that one is
# installed instead of the one built here.
set -euo pipefail
# shellcheck source=spec/install/package-lib.sh
source /tree/spec/install/package-lib.sh
export DEBIAN_FRONTEND=noninteractive

apt() { # quiet unless it fails
  apt-get "$@" >/tmp/apt.log 2>&1 || {
    tail -n 30 /tmp/apt.log
    return 1
  }
}
# the image drops documentation at install, which a real system doesn't
rm -f /etc/dpkg/dpkg.cfg.d/excludes
apt update
apt install -y --no-install-recommends make lintian

echo "== build"
useradd -m builder
install -d -o builder /build
as builder bash /tree/packaging/debian/build.sh /build
built=$(ls /build/vimado_*.deb)
deb="${2:-$built}"
[[ -n ${2:-} ]] || cp "$built" /out/

echo "== lintian"
check "lintian" as builder lintian --fail-on error,warning "$built"

echo "== apt install $deb"
# with its Recommends, as apt does by default
apt install -y "$deb"
dpkg-query -W -f '${Package} ${Version} ${Status}\n' vimado awesome
dpkg -L vimado >/tmp/files
check "dpkg finds its files whole" test -z "$(dpkg --verify vimado)"
check "README.Debian names vimado setup" grep -q 'vimado setup' /usr/share/doc/vimado/README.Debian
apt install -y --no-install-recommends xvfb xserver-xephyr x11-utils xdotool socat jq xterm procps

echo "== a session, as a fresh user"
check "installed.sh" session "/out/${1/:/-}.png"

echo "== remove"
forgotten() { ! dpkg-query -W vimado 2>/dev/null; }
apt remove -y vimado
check "nothing of vimado is left" removed /tmp/files
check "no configuration files are left to purge" forgotten

echo "== purge"
apt install -y "$deb"
apt purge -y vimado
check "nothing of vimado is left" removed /tmp/files
check "dpkg has forgotten it" forgotten
finish
