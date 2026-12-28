#!/usr/bin/env bash
# spec/install/package-arch.sh: build, check, install, run and remove the Arch package. Runs as root
# in the container spec/install/package.sh starts: the source in /tree, its tarball in /src.
set -euo pipefail
# shellcheck source=spec/install/package-lib.sh
source /tree/spec/install/package-lib.sh

# base-devel, namcap, pacman-contrib (updpkgsums) build and check it; the rest is what installed.sh uses.
# awesome is the package's own dependency, for makepkg
pacman -Syu --noconfirm --needed base-devel namcap pacman-contrib awesome \
  xorg-server-xvfb xorg-server-xephyr xorg-xprop xdotool socat jq xterm less maim >/tmp/pacman.log 2>&1 || {
  tail -n 30 /tmp/pacman.log
  exit 1
}

echo "== makepkg"
useradd -m builder
install -d -o builder /build
install -o builder -m644 -t /build /tree/packaging/arch/*
cd /build
# the tarball the release will have, in the place makepkg would download it to
install -o builder -m644 -t /build /src/vimado-*.tar.gz
refuses() { ! as builder makepkg --verifysource >/tmp/verify.log 2>&1 && grep -q FAILED /tmp/verify.log; }
check "makepkg refuses the placeholder checksum" refuses
as builder updpkgsums 2>/dev/null
as builder makepkg --printsrcinfo >/tmp/SRCINFO
check ".SRCINFO has the checksum" grep -q "sha256sums = $(sha256sum vimado-*.tar.gz | cut -d' ' -f1)" /tmp/SRCINFO
as builder makepkg >/tmp/makepkg.log 2>&1 || {
  tail -n 30 /tmp/makepkg.log
  exit 1
}
pkg=$(ls /build/vimado-*.pkg.tar.zst)
cp "$pkg" /out/

echo "== namcap"
namcap_ok() {
  local out
  # bin/vimado-awesome execs it, which namcap can't see
  out=$(as builder namcap PKGBUILD "$pkg" | grep -vxF "vimado W: Dependency included, but may not be needed ('awesome')") || true
  [[ -z $out ]] || {
    echo "$out"
    return 1
  }
}
check "namcap has nothing else to say" namcap_ok

echo "== install"
pacman -U --noconfirm "$pkg" | tee /tmp/install.log | sed -n '/post_install/,$p;/vimado setup/p'
check "the install names vimado setup" grep -q 'vimado setup' /tmp/install.log
pacman -Qlq vimado >/tmp/files
echo "$(grep -vc '/$' /tmp/files) files"
check "pacman finds its files whole" pacman -Qkk vimado

echo "== a session, as a fresh user"
check "installed.sh" session /out/arch.png

echo "== remove"
pacman -R --noconfirm vimado >/dev/null
check "nothing of vimado is left" removed /tmp/files
finish
