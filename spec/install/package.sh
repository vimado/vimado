#!/usr/bin/env bash
# spec/install/package.sh [arch|ubuntu:TAG ...]: build and test vimado's packages, each distro in a
# clean container thrown away after. make test-package.
# ENGINE=docker for docker; the packages and a screenshot per distro land in OUT (default dist/).
# Ubuntu releases share one .deb: the first one's is installed on the others, as a release's is.
set -euo pipefail

root="$(cd "$(dirname "$0")/../.." && pwd -P)"
engine="${ENGINE:-podman}"
out="${OUT:-$root/dist}"
mkdir -p "$out"
out="$(cd "$out" && pwd -P)"
[[ $# -gt 0 ]] || set -- arch ubuntu:24.04 ubuntu:26.04

# what GitHub serves for a tag: the tracked files as they are now, in vimado-<version>/
src=$(mktemp -d)
trap 'rm -rf "$src"' EXIT
chmod 755 "$src" # the containers' normal users read it
version=$(sed -n 's/^pkgver=//p' "$root/packaging/arch/PKGBUILD")
debversion=$(sed -n 's/^return "\(.*\)"$/\1/p' "$root/vimado/version.lua")
commit=$(git -C "$root" stash create)
git -C "$root" archive --prefix="vimado-$version/" -o "$src/vimado-$version.tar.gz" "${commit:-HEAD}"

deb=
for distro in "$@"; do
  echo "== $distro"
  case $distro in
    arch) image=docker.io/library/archlinux:base script=package-arch.sh ;;
    ubuntu:*) image=docker.io/library/$distro script=package-ubuntu.sh ;;
    *)
      echo "package.sh: arch or ubuntu:TAG, not '$distro'" >&2
      exit 2
      ;;
  esac
  "$engine" run --rm --init -v "$src:/src:ro" -v "$out:/out" "${IMAGE:-$image}" bash -c \
    'mkdir /tree && tar -xzf /src/*.tar.gz -C /tree --strip-components=1 && exec bash "/tree/spec/install/$0" "$@"' \
    "$script" "$distro" ${deb:+"$deb"}
  if [[ $distro == ubuntu:* ]]; then deb="/out/vimado_${debversion/-/\~}_all.deb"; fi
done
