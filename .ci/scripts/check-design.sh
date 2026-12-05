#!/bin/sh
# Runs `make check-design` against the design snapshots the clone steps put in .ci-refs/,
# fetched into the refs the Makefile reads (origin/docs/*).
# POSIX sh: the alpine image has no bash.
set -eu

for b in vimado-design manga-tui-design; do
  git fetch --quiet --no-tags ".ci-refs/$b" "+HEAD:refs/remotes/origin/docs/$b"
done
make check-design
