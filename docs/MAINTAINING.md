# Maintaining vimado

Packages, releases and the private pipelines. To send a change, read [CONTRIBUTING.md](../CONTRIBUTING.md) instead.

## Packages

`packaging/arch/PKGBUILD` and `packaging/debian/build.sh` (plain `dpkg-deb`) wrap `make install`: a new file goes in
the Makefile, never there. The `.deb`'s version comes from `vimado/version.lua` (`0.1.0-dev` becomes `0.1.0~dev`); the
PKGBUILD's `pkgver` is a copy that `spec/version_spec.lua` checks. A program added to
[docs/ASSETS.md](ASSETS.md#programs) also goes in the PKGBUILD's `optdepends`, `packaging/debian/control` and
`README.Debian`; `spec/packaging_spec.lua` checks that.

`make test-package` builds each package and tests it in clean Arch, Ubuntu 24.04 and 26.04 containers: namcap or
lintian, the install, a session started from the login entry's `Exec` as a fresh user, `vimado setup` and its undo,
the removal. It needs podman (`ENGINE=docker` for docker). The packages and a screenshot per distro land in `dist/`.
One distro: `make test-package DISTRO=arch`. A container has no display manager, no systemd user session and no logind:
the login screen, the session daemons, suspend and lock need a real machine.

## Releases

vimado has one version, in `vimado/version.lua`; MCP reports it (`vimado_state.version`, `serverInfo`). It is
[SemVer](https://semver.org): while it is 0.x, a minor release may break knobs, keys or paths (each listed
under *Breaking*) and a patch only fixes. Between releases `main` carries the next version with `-dev`.

`vimado.api` has its own version ([docs/API.md](API.md#versioning)), because modules depend on the API,
not on vimado's looks. A major bump of the API needs at least a minor of vimado (from 1.0 on, a major), and each
release's `### API` part names the API version it ships.

A release needs, in order:

1. `make check`, the integration suites (`make test-integration-mcp`, `make test-integration-tutor`),
   `make test-install`, `make test-setup` and `make test-package` pass.
2. Fresh captures (`bin/capture-ui.sh`).
3. `make release-prep VERSION=X.Y.Z` (`DATE=YYYY-MM-DD`, default today (UTC)): `vimado/version.lua` without `-dev`,
   `## Unreleased` in CHANGELOG.md renamed to `## X.Y.Z (YYYY-MM-DD)`, and `pkgver=X.Y.Z` with `pkgrel=1` in
   `packaging/arch/PKGBUILD`; `spec/version_spec.lua` checks all three. It refuses a version that isn't after the last
   release, a `version.lua` without `-dev`, an empty Unreleased and a tag that exists. It commits, tags and pushes
   nothing: run `make check`, commit and merge.
4. The tag `vX.Y.Z` on that commit, pushed to GitHub. Tag the merged commit, not main before the merge:
   `git show vX.Y.Z:vimado/version.lua` must say `X.Y.Z` before the push, or step 5 stops (0.1.1's first tag did).
5. `.github/workflows/release.yml` succeeds: it builds and tests the packages, then makes the GitHub release with the
   two it tested, `vimado-X.Y.Z-1-any.pkg.tar.zst` and `vimado_X.Y.Z_all.deb`; without either there is no release. It
   refuses a tag that isn't `vimado/version.lua`'s version.
6. The AUR. This waits for an account there: new registrations are paused (December 2026). Until then Arch users take
   the package from the GitHub release ([INSTALL.md](../INSTALL.md#arch)). The checksum is of the tarball GitHub makes
   for the tag, so the PKGBUILD in that tarball can't have it: it has zeros, and `makepkg` refuses them. Fill it in in
   a clone of the AUR repository, never here. `updpkgsums` is in `pacman-contrib`; run this in the vimado checkout, on
   the tag:

   ```bash
   git clone ssh://aur@aur.archlinux.org/vimado.git ../vimado-aur
   cp packaging/arch/PKGBUILD packaging/arch/vimado.install ../vimado-aur/
   cd ../vimado-aur
   updpkgsums
   makepkg -f
   makepkg --printsrcinfo > .SRCINFO
   ```

   Install the package once (`sudo pacman -U`), then stage the files and look at what goes out (`--cached`: on a
   first upload the files are new, and a plain `git diff` shows nothing):

   ```bash
   git add PKGBUILD vimado.install .SRCINFO
   git diff --cached
   ```

   If it is right, push:

   ```bash
   git commit -m "vimado X.Y.Z"
   git push origin HEAD:master
   ```
7. `make release-next VERSION=X.Y.Z` with the next version: `vimado/version.lua` gets it with `-dev`, CHANGELOG.md a
   new `## Unreleased` above the release, the PKGBUILD `pkgver=X.Y.Z` (no `-dev`) and `pkgrel=1`. Commit it.

Only a packaging mistake to fix on the AUR: raise `pkgrel` there and here.

## Design snapshots

This part and the next need a private forge or a private branch.

The manga skin's design comes from manga (t)ui, on the private branch `docs/manga-tui-design`. After re-snapshotting
that branch or `docs/vimado-design`, run `make check-design`; without the private branch it skips.

## Woodpecker

Woodpecker runs the pipelines in `.ci/pipelines/` (Alpine image, busted on Lua 5.3;
the image tag pins the toolchain, installed by `.ci/scripts/install-deps.sh`):

| Pipeline | Runs | When |
|---|---|---|
| `check.yml` | `make check` | every PR (drafts included), manual |
| `design.yml` | `make check-design` | daily `design-drift` cron, PRs touching `Makefile`, `bin/check-components.lua` or the pipeline, manual |

The design snapshots are orphan branches without `.ci/`, and Woodpecker reads the pipeline from the
commit it builds, so pushing a re-snapshot triggers nothing: run `make check-design` by hand,
or start `design.yml` manually on main.
Locally: `woodpecker lint .ci/pipelines`; `woodpecker exec --local` needs a plain clone (not a
worktree) and skips the clone steps, so seed `.ci-refs/` yourself for `design.yml`.
