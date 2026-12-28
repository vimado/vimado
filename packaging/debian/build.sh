#!/usr/bin/env bash
# packaging/debian/build.sh [OUTDIR]: make install, wrapped as OUTDIR/vimado_<version>_all.deb.
# Needs make and dpkg-deb, no root and no git, so a release tarball will do.
set -euo pipefail
export LC_ALL=C
umask 022

root="$(cd "$(dirname "$0")/../.." && pwd -P)"
here="$root/packaging/debian"
out="${1:-$PWD}"
version=$(sed -n 's/^return "\(.*\)"$/\1/p' "$root/vimado/version.lua")
[[ -n $version ]] || {
  echo "build.sh: no version in vimado/version.lua" >&2
  exit 1
}
version=${version/-/\~} # 0.1.0~dev sorts before 0.1.0
# dpkg-deb clamps the files' times to it: the same tree gives the same package
export SOURCE_DATE_EPOCH="${SOURCE_DATE_EPOCH:-$(stat -c %Y "$root/vimado/version.lua")}"

stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
chmod 755 "$stage" # it is the package's /, and mktemp makes it 0700

make -s -C "$root" install DESTDIR="$stage" PREFIX=/usr >/dev/null
rm -r "$stage/usr/share/licenses" # Debian's place for the same texts is doc/vimado/copyright
doc="$stage/usr/share/doc/vimado"
install -Dm644 -t "$doc" "$here/copyright" "$here/README.Debian"
install -Dm644 "$here/lintian-overrides" "$stage/usr/share/lintian/overrides/vimado"
printf 'vimado (%s) unstable; urgency=medium\n\n  * See /usr/share/vimado/CHANGELOG.md.\n\n -- %s  %s\n' \
  "$version" "$(sed -n 's/^Maintainer: //p' "$here/control")" "$(date -uRd "@$SOURCE_DATE_EPOCH")" |
  gzip -9n >"$doc/changelog.gz"

size=$(du -sk --apparent-size "$stage" | cut -f1)
mkdir "$stage/DEBIAN"
# md5sum escapes the backslash in systemd's name for nm-applet's drop-in; dpkg reads names as they are
(cd "$stage" && find usr -type f -print0 | sort -z | xargs -0 md5sum | sed '/^\\/ { s/^.//; s/\\\\/\\/g }') >"$stage/DEBIAN/md5sums"
sed "s/^Architecture:/Version: $version\nInstalled-Size: $size\n&/" "$here/control" >"$stage/DEBIAN/control"
dpkg-deb --root-owner-group --build "$stage" "$out/vimado_${version}_all.deb"
