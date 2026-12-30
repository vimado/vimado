# Make targets and variables

How to use them for a change: [CONTRIBUTING.md](../CONTRIBUTING.md#verify).

<!-- sync:commands:start -->
## Make targets

| Command | Description |
|---------|-------------|
| `make check` | `syntax lint check-examples check-kitty check-gtk check-qt check-onboard check-keys check-api check-mcp check-themes check-config test`: the gate, no X server |
| `make test` | `busted`: unit specs (shell + vimado AI) |
| `make syntax` | `luac5.3 -p` on every tracked Lua file (awesome's runtime) |
| `make lint` | `luacheck vimado rc.lua theme.lua`; warnings pass, errors fail |
| `make check-luajit` | `syntax-luajit lint-luajit test-luajit`, all run: the LuaJIT gate (not in `check`) |
| `make syntax-luajit` | parse every tracked Lua file with LuaJIT, listing each line it refuses |
| `make lint-luajit` | luacheck for globals and fields LuaJIT lacks (`table.unpack`, `utf8`, `math.type`...); warnings fail |
| `make test-luajit` | busted under LuaJIT, failures grouped by cause (`BUSTED_ARGS`) |
| `make gen-tokens` | regenerate vimado/tokens.lua from tokens.json (`TOKENS_REF`, default `origin/docs/vimado-design`) |
| `make check-tokens` | fail if vimado/tokens.lua is stale against tokens.json (not in `check`) |
| `make check-assets` | fail if a tokens.json font family has neither fonts/ + licence nor a docs/ASSETS.md entry (not in `check`) |
| `make check-design` | `check-manga-tokens` + `check-components` + `check-canon`: vimado's design snapshot against manga (t)ui's (not in `check`; run after every re-snapshot; skipped without `MANGA_REF`, a private branch) |
| `make check-manga-tokens` | fail if vimado's `manga-*` tokens drifted from manga (t)ui's tokens.json (runs the artifact's `tools/sync_manga.py`; needs python3) |
| `make check-components` | fail if `tools/manga-components.json` disagrees with either snapshot's cards or the `[m]` tags in the vimado-design snapshot's README components table |
| `make check-canon` | fail if the vimado-design snapshot's `assets/Canon/{sfx,kaomoji,ascii-art}.md` differ from manga (t)ui's `assets/` (they are copied unchanged) |
| `make gen-kitty` | regenerate kitty/vimado-<theme>.conf from vimado/tokens.lua |
| `make check-kitty` | fail if kitty/*.conf is stale against vimado/tokens.lua |
| `make gen-gtk` | regenerate gtk/vimado-<theme>.{gtk3,gtk4-theme,gtk4}.css from vimado/tokens.lua |
| `make check-gtk` | fail if gtk/*.css is stale against vimado/tokens.lua |
| `make gen-qt` | regenerate qt/vimado-<theme>.conf (qt6ct colour schemes) from vimado/tokens.lua |
| `make check-qt` | fail if qt/*.conf is stale against vimado/tokens.lua |
| `make gen-onboard` | regenerate onboard/vimado-<theme>.{theme,colors} (Onboard) from vimado/tokens.lua |
| `make check-onboard` | fail if onboard/* is stale against vimado/tokens.lua |
| `make gen-keys` | regenerate docs/KEYBINDINGS.md's key tables (between `gen:keys` markers) from the keytables |
| `make check-examples` | load and validate every examples/*/config.lua as vimado does (no X server) |
| `make check-keys` | fail if docs/KEYBINDINGS.md's key tables are stale against the keytables |
| `make gen-api` | regenerate docs/API.md's signals table (between `gen:api` markers) from vimado.api |
| `make check-api` | fail if docs/API.md is stale against vimado.api, or a Lua block doesn't parse under Lua 5.3 |
| `make gen-mcp` | regenerate docs/mcp.md's tier table and tool list (between `gen:mcp` markers) from vimado/mcp |
| `make check-mcp` | fail if docs/mcp.md's tier table or tool list is stale against vimado/mcp |
| `make gen-themes` | regenerate docs/THEMES.md's theme tables (between `gen:themes` markers) from the palette |
| `make check-themes` | fail if docs/THEMES.md's theme tables are stale against the palette |
| `make gen-config` | regenerate docs/CONFIG.md's knob reference (between `gen:config` markers) from vimado/knobs.lua and vimado/defaults.lua |
| `make check-config` | fail if docs/CONFIG.md is stale against the knobs, the defaults or the guides' anchors, or docs/CUSTOMIZING.md states a default |
| `make test-integration` | vimado AI in awesome under xvfb against a mock Ollama |
| `make test-integration-prompt` | as test-integration, with the simple prompt widget |
| `make test-integration-real` | vimado AI against a real Ollama on :11434 |
| `make test-integration-mcp` | vimado's MCP socket and tools in awesome under xvfb |
| `make test-integration-tutor` | replay every vimado tutor lesson's solution in awesome under xvfb |
| `make test-setup` | bin/vimado-setup, install.sh and their --undo in throwaway homes (no X server) |
| `make install` / `make uninstall` | install vimado system-wide or remove it (`PREFIX`, `DESTDIR`, `WITHOUT_FONTS`): [INSTALL.md](../INSTALL.md#system-wide) |
| `make test-install` | make install into a throwaway `DESTDIR`, then vimado from it read-only at `/usr` with no checkout in sight (bwrap, Xvfb, Xephyr) |
| `make test-package` | build the Arch package and the `.deb` and test each in a clean container (`DISTRO`, `ENGINE`, `OUT`): [Packages](MAINTAINING.md#packages) |
| `make release-prep` / `make release-next` | step 3 / step 7 of a release: `VERSION=X.Y.Z` (and `DATE`) into vimado/version.lua, CHANGELOG.md and the PKGBUILD; no commit, tag or push: [Releases](MAINTAINING.md#releases) |
| `make test-somewm` | boot vimado headless under somewm, list the widgets Clay refuses, MCP + modal keys with Wayland clients (SOMEWM_PREFIX) |
| `make xephyr` | run vimado in a nested Xephyr display (functional test) |
| `make bench` | window-management latency, vimado vs the stock rc.lua, and vimado's felt scenarios (palette, launcher, modes, folds, restart), in nested Xephyr (BENCH_ARGS, AWESOME) |
<!-- sync:commands:end -->

## Make variables

Defaults live in the Makefile. To override per machine, copy
[`.make.env.example`](../.make.env.example) to `.make.env` (untracked, included by the Makefile);
`make VAR=value` and exported env vars win over it when the file uses `?=`.

| Variable | Default | Purpose |
|----------|---------|---------|
| `LUA` | `/usr/bin/lua5.3` | interpreter for `gen-*`, `check-assets` and `check-components` |
| `LUAJIT` | `luajit` | interpreter for `syntax-luajit` and `test-luajit` |
| `BUSTED_ARGS` | empty | busted arguments for `make test-luajit` |
| `TOKENS_REF` | `origin/docs/vimado-design` | git ref holding tokens.json |
| `TOKENS_JSON` | empty | local tokens.json, read instead of `TOKENS_REF` |
| `MANGA_REF` | `origin/docs/manga-tui-design` | git ref holding the manga (t)ui snapshot (`check-design`) |
| `BENCH_ARGS` | empty | flags for `bin/bench-wm-ops.sh` (`make bench`), e.g. `-w vimado -p warm,keys` |
| `DISTRO` | empty (all) | which of `arch ubuntu:24.04 ubuntu:26.04` `make test-package` runs |
| `SOMEWM_PREFIX` | empty | somewm install prefix for `make test-somewm`; empty uses `PATH` |
