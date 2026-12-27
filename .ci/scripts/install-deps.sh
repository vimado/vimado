#!/bin/sh
# Toolchain for make check / make check-design on alpine (the image tag pins the versions).
# POSIX sh: the alpine image has no bash.
set -eu

# bash: spec/vimado_session_spec.lua runs bin/vimado-session.sh
apk add --no-cache bash make git python3 lua5.3 lua5.3-busted luacheck >/dev/null
# throwaway container, root over a checkout it may not own: without this git refuses the repo
# and the Makefile's `git ls-files` comes back empty
git config --global --add safe.directory '*'
# the Makefile calls plain `busted`; Alpine ships it per Lua version
ln -sf /usr/bin/busted-5.3 /usr/local/bin/busted
