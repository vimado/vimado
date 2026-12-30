# vimado — build and checks.
# optional, untracked per-machine overrides (see .make.env.example); included
# first so its values beat the ?= defaults below, while command-line values win
-include .make.env

LUA         ?= /usr/bin/lua5.3

# the LuaJIT gate (check-luajit); BUSTED_ARGS goes to busted in test-luajit
LUAJIT      ?= luajit
BUSTED_ARGS ?=

# tokens.json lives on the orphan branch docs/vimado-design; TOKENS_JSON=path
# reads a local file instead.
TOKENS_REF  ?= origin/docs/vimado-design
TOKENS_JSON ?=
TOKENS_CAT   = $(if $(TOKENS_JSON),cat "$(TOKENS_JSON)",git show "$(TOKENS_REF):tokens.json")
# a design system's cards: components/<Name>/ dirs with a README.md or preview.html
CARDS = git ls-tree -r --name-only "$(1):components" | grep -E '^[^/]+/(README\.md|preview\.html)$$' | cut -d/ -f1 | sort -u
# the manga skin's upstream, manga (t)ui, snapshotted on the orphan branch docs/manga-tui-design; that branch is
# private, so a public clone doesn't have it and check-design skips
MANGA_REF   ?= origin/docs/manga-tui-design
# flags for bin/bench-wm-ops.sh (make bench); AWESOME=path in the env picks the build
BENCH_ARGS  ?=
# somewm install prefix for make test-somewm (bin/somewm, bin/somewm-client); empty uses PATH
SOMEWM_PREFIX ?=

# make install: PREFIX is where the files will live, DESTDIR a staging root a package adds in front
PREFIX  ?= /usr/local
DESTDIR ?=
# families a package takes from the distro instead, e.g. WITHOUT_FONTS="Inter JetBrainsMono" (docs/ASSETS.md)
WITHOUT_FONTS ?=
# make test-package: which of "arch ubuntu:24.04 ubuntu:26.04"; empty is all
DISTRO ?=
FONT_FAMILIES = CaveatBrush DarumadropOne Inter InterTight IosevkaCharon IosevkaCharonMono JetBrainsMono PermanentMarker YuseiMagic
SHARE = $(DESTDIR)$(PREFIX)/share
UNITS = $(DESTDIR)$(PREFIX)/lib/systemd/user
# what the installed tree runs; the rest of bin/ is for developing vimado
RUNTIME_BIN = vimado vimado-awesome vimado-somewm vimado-session.sh vimado-setup vimado-tutor vimado-mcp vimado-dmenu vimado-theme test-xephyr.sh
# started with the vimado session, the ones install.sh enables; picom and nm-applet stay opt-in
CORE_UNITS = vimado-polkit vimado-xss-lock vimado-udiskie vimado-xsettingsd
# apps with an XDG autostart entry and a unit of ours, as systemd-escape spells them
XDG_TWINS = 'app-picom' 'app-nm\x2dapplet' 'app-polkit\x2dgnome\x2dauthentication\x2dagent\x2d1'
LUA_FILES = $(shell git ls-files 'vimado/*.lua' rc.lua theme.lua config.example.lua 'examples/*.lua')

.PHONY: check test lint syntax check-luajit syntax-luajit lint-luajit test-luajit gen-tokens check-tokens gen-kitty check-kitty gen-gtk check-gtk gen-qt check-qt gen-onboard check-onboard gen-keys check-keys gen-api check-api gen-mcp check-mcp gen-themes check-themes gen-config check-config check-examples check-assets check-design check-manga-tokens check-components check-canon test-integration test-integration-prompt test-integration-real test-integration-mcp test-integration-tutor test-setup test-install test-package install uninstall test-somewm xephyr bench

# the gate: everything below that needs no X server
check: syntax lint check-examples check-kitty check-gtk check-qt check-onboard check-keys check-api check-mcp check-themes check-config test  ## syntax, lint, kitty/gtk/qt/onboard/keys/api/mcp/themes/config-drift and unit tests (no X server)

test:  ## busted unit specs (shell + vimado AI)
	busted

# awesome runs Lua 5.3 while busted may run a newer Lua: parse with 5.3 too
syntax:  ## parse every Lua file with Lua 5.3 (awesome's runtime)
	@[ -n "$(LUA_FILES)" ] || { echo "syntax: no Lua files listed (git ls-files failed?)" >&2; exit 1; }
	@for f in $(LUA_FILES); do luac5.3 -p "$$f" || exit 1; done; echo "syntax: $(words $(LUA_FILES)) files ok (lua 5.3)"

# exit 1 = warnings only (3 pre-existing in vimado/decor.lua): reported, not
# fatal; exit 2+ = errors: fatal
lint:  ## luacheck the shell (vimado/, rc.lua, theme.lua)
	@luacheck vimado rc.lua theme.lua; rc=$$?; [ $$rc -le 1 ]

# Not part of check until LuaJIT is the floor (#449): each target lists what blocks vimado
# there. -k: one failing must not hide the others' lists.
check-luajit:  ## the LuaJIT gate: syntax-luajit, lint-luajit and test-luajit, all run (not in check)
	@$(MAKE) --no-print-directory -k syntax-luajit lint-luajit test-luajit

syntax-luajit:  ## parse every Lua file with LuaJIT, listing each line it refuses
	@[ -n "$(LUA_FILES)" ] || { echo "syntax-luajit: no Lua files listed (git ls-files failed?)" >&2; exit 1; }
	@$(LUAJIT) bin/syntax-luajit.lua $(LUA_FILES)

# 113/143 = undefined global/field; unlike lint, a warning is fatal. vimado/ai is in here
# (it runs there too), vimado/luacompat.lua is the one place allowed to probe for them.
lint-luajit:  ## luacheck for globals and fields LuaJIT lacks (table.unpack, utf8, math.type...)
	@luacheck $(LUA_FILES) --std luajit --only 113 143 --exclude-files vimado/vendor vimado/luacompat.lua --formatter plain

test-luajit:  ## busted specs under LuaJIT, failures grouped by cause (needs lua51-busted; BUSTED_ARGS)
	@$(LUAJIT) bin/test-luajit.lua $(BUSTED_ARGS)

gen-tokens:  ## regenerate vimado/tokens.lua from the design system's tokens.json
	@tmp=$$(mktemp) && trap 'rm -f "$$tmp"' EXIT && $(TOKENS_CAT) > "$$tmp" \
	  && $(LUA) bin/gen-tokens.lua < "$$tmp" > vimado/tokens.lua.new && mv vimado/tokens.lua.new vimado/tokens.lua \
	  && echo "Generated vimado/tokens.lua"

# not part of check: a design change shouldn't fail unrelated work
check-tokens:  ## fail if vimado/tokens.lua is stale against tokens.json
	@tmp=$$(mktemp) && trap 'rm -f "$$tmp" "$$tmp.lua"' EXIT && $(TOKENS_CAT) > "$$tmp" \
	  && $(LUA) bin/gen-tokens.lua < "$$tmp" > "$$tmp.lua" && diff -u vimado/tokens.lua "$$tmp.lua" \
	  && echo "check-tokens: vimado/tokens.lua is up to date"

gen-kitty:  ## regenerate kitty/vimado-<theme>.conf from vimado/tokens.lua
	@mkdir -p kitty && $(LUA) bin/gen-kitty.lua kitty && echo "Generated kitty/vimado-*.conf"

# part of check: it reads only the committed vimado/tokens.lua
check-kitty:  ## fail if kitty/*.conf is stale against vimado/tokens.lua
	@tmp=$$(mktemp -d) && trap 'rm -rf "$$tmp"' EXIT && $(LUA) bin/gen-kitty.lua "$$tmp" \
	  && diff -ru kitty "$$tmp" && echo "check-kitty: kitty/*.conf are up to date"

gen-gtk:  ## regenerate gtk/vimado-<theme>.{gtk3,gtk4-theme,gtk4}.css from vimado/tokens.lua
	@mkdir -p gtk && $(LUA) bin/gen-gtk.lua gtk && echo "Generated gtk/vimado-*.css"

# part of check, like check-kitty
check-gtk:  ## fail if gtk/*.css is stale against vimado/tokens.lua
	@tmp=$$(mktemp -d) && trap 'rm -rf "$$tmp"' EXIT && $(LUA) bin/gen-gtk.lua "$$tmp" \
	  && diff -ru gtk "$$tmp" && echo "check-gtk: gtk/*.css are up to date"

gen-qt:  ## regenerate qt/vimado-<theme>.conf (qt6ct colour schemes) from vimado/tokens.lua
	@mkdir -p qt && $(LUA) bin/gen-qt.lua qt && echo "Generated qt/vimado-*.conf"

# part of check, like check-kitty
check-qt:  ## fail if qt/*.conf is stale against vimado/tokens.lua
	@tmp=$$(mktemp -d) && trap 'rm -rf "$$tmp"' EXIT && $(LUA) bin/gen-qt.lua "$$tmp" \
	  && diff -ru qt "$$tmp" && echo "check-qt: qt/*.conf are up to date"

gen-onboard:  ## regenerate onboard/vimado-<theme>.{theme,colors} from vimado/tokens.lua
	@mkdir -p onboard && $(LUA) bin/gen-onboard.lua onboard && echo "Generated onboard/vimado-*"

# part of check, like check-kitty
check-onboard:  ## fail if onboard/* is stale against vimado/tokens.lua
	@tmp=$$(mktemp -d) && trap 'rm -rf "$$tmp"' EXIT && $(LUA) bin/gen-onboard.lua "$$tmp" \
	  && diff -ru onboard "$$tmp" && echo "check-onboard: onboard/* are up to date"

gen-keys:  ## regenerate docs/KEYBINDINGS.md's key tables (gen:keys markers) from the keytables
	@tmp=$$(mktemp) && trap 'rm -f "$$tmp"' EXIT && $(LUA) bin/gen-keys.lua docs/KEYBINDINGS.md > "$$tmp" \
	  && cat "$$tmp" > docs/KEYBINDINGS.md && echo "Generated docs/KEYBINDINGS.md key tables"

# part of check, like check-kitty: a keytable change needs make gen-keys
check-keys:  ## fail if docs/KEYBINDINGS.md's key tables are stale against the keytables
	@tmp=$$(mktemp) && trap 'rm -f "$$tmp"' EXIT && $(LUA) bin/gen-keys.lua docs/KEYBINDINGS.md > "$$tmp" \
	  && diff -u docs/KEYBINDINGS.md "$$tmp" && echo "check-keys: docs/KEYBINDINGS.md key tables are up to date"

gen-mcp:  ## regenerate docs/mcp.md's tier table and tool list (gen:mcp markers) from vimado/mcp
	@tmp=$$(mktemp) && trap 'rm -f "$$tmp"' EXIT && $(LUA) bin/gen-mcp.lua docs/mcp.md > "$$tmp" \
	  && cat "$$tmp" > docs/mcp.md && echo "Generated docs/mcp.md tier table and tool list"

# part of check, like check-keys: a policy or tool schema change needs make gen-mcp
check-mcp:  ## fail if docs/mcp.md's tier table or tool list is stale against vimado/mcp
	@tmp=$$(mktemp) && trap 'rm -f "$$tmp"' EXIT && $(LUA) bin/gen-mcp.lua docs/mcp.md > "$$tmp" \
	  && diff -u docs/mcp.md "$$tmp" && echo "check-mcp: docs/mcp.md tier table and tool list are up to date"

gen-themes:  ## regenerate docs/THEMES.md's theme tables (gen:themes markers) from the palette
	@tmp=$$(mktemp) && trap 'rm -f "$$tmp"' EXIT && $(LUA) bin/gen-themes.lua docs/THEMES.md > "$$tmp" \
	  && cat "$$tmp" > docs/THEMES.md && echo "Generated docs/THEMES.md theme tables"

# part of check, like check-keys: a theme change needs make gen-themes
check-themes:  ## fail if docs/THEMES.md's theme tables are stale against the palette
	@tmp=$$(mktemp) && trap 'rm -f "$$tmp"' EXIT && $(LUA) bin/gen-themes.lua docs/THEMES.md > "$$tmp" \
	  && diff -u docs/THEMES.md "$$tmp" && echo "check-themes: docs/THEMES.md theme tables are up to date"

gen-config:  ## regenerate docs/CONFIG.md's knob reference (gen:config markers) from vimado/knobs.lua and the defaults
	@out=$$($(LUA) bin/gen-config.lua docs/CONFIG.md) && printf '%s\n' "$$out" > docs/CONFIG.md \
	  && echo "Generated docs/CONFIG.md knob reference"

# part of check, like check-keys: a knob or default change needs make gen-config
check-config:  ## fail if docs/CONFIG.md is stale against vimado/knobs.lua, the defaults or the guides' anchors, or docs/CUSTOMIZING.md states a default
	@out=$$($(LUA) bin/gen-config.lua docs/CONFIG.md) && printf '%s\n' "$$out" | diff -u docs/CONFIG.md - \
	  && echo "check-config: docs/CONFIG.md knob reference is up to date"
	@! grep -nEi 'defaults? *(is|to|=|:|—)? *([`0-9]|"`)|`,? \(default[,)]' docs/CUSTOMIZING.md \
	  || { echo "check-config: docs/CUSTOMIZING.md repeats a default; docs/CONFIG.md has them" >&2; exit 1; }

check-examples:  ## load and validate every examples/*/config.lua as vimado does (no X server)
	@$(LUA) bin/check-examples.lua examples/*/config.lua

gen-api:  ## regenerate docs/API.md's signals table (gen:api markers) from vimado/api.lua
	@tmp=$$(mktemp) && trap 'rm -f "$$tmp"' EXIT && $(LUA) bin/gen-api.lua docs/API.md > "$$tmp" \
	  && cat "$$tmp" > docs/API.md && echo "Generated docs/API.md signals table"

# part of check, like check-keys: an api change needs make gen-api
check-api:  ## fail if docs/API.md is stale against vimado.api, or a block doesn't parse
	@tmp=$$(mktemp) && trap 'rm -f "$$tmp"' EXIT && $(LUA) bin/gen-api.lua docs/API.md > "$$tmp" \
	  && diff -u docs/API.md "$$tmp" && $(LUA) bin/check-api.lua docs/API.md

# not part of check, like check-tokens: it needs tokens.json from the design branch
check-assets:  ## fail if a tokens.json font family is neither in fonts/ (with a licence) nor in docs/ASSETS.md
	@$(TOKENS_CAT) | $(LUA) bin/check-assets.lua

# not part of check, like check-tokens: both need the design branches, and a design change
# shouldn't fail unrelated work. Run check-design after every artifact re-snapshot.
check-design:  ## fail if vimado's design snapshot drifted from manga (t)ui's (tokens, component ownership, text canons); skipped without MANGA_REF
	@if git rev-parse --quiet --verify "$(MANGA_REF)^{commit}" >/dev/null; then \
	  $(MAKE) --no-print-directory check-manga-tokens check-components check-canon; \
	else echo "check-design: skipped, no $(MANGA_REF) here (manga (t)ui's snapshot is private)"; fi

# runs the vimado artifact's own tools/sync_manga.py (python3, stdlib only) on the two snapshots
check-manga-tokens:  ## fail if vimado's manga-* tokens drifted from manga (t)ui's tokens.json
	@tmp=$$(mktemp -d) && trap 'rm -rf "$$tmp"' EXIT \
	  && git show "$(TOKENS_REF):tools/sync_manga.py" > "$$tmp/sync_manga.py" \
	  && git show "$(TOKENS_REF):tools/manga-sync.json" > "$$tmp/manga-sync.json" \
	  && git show "$(TOKENS_REF):tokens.json" > "$$tmp/vimado.json" \
	  && git show "$(MANGA_REF):tokens.json" > "$$tmp/manga.json" \
	  && python3 -I "$$tmp/sync_manga.py" --check "$$tmp/manga.json" "$$tmp/vimado.json"

check-components:  ## fail if tools/manga-components.json disagrees with either snapshot's components/ or the vimado-design README's tags
	@tmp=$$(mktemp -d) && trap 'rm -rf "$$tmp"' EXIT \
	  && git show "$(TOKENS_REF):tools/manga-components.json" > "$$tmp/manifest.json" \
	  && $(call CARDS,$(TOKENS_REF)) > "$$tmp/vimado" \
	  && $(call CARDS,$(MANGA_REF)) > "$$tmp/manga" \
	  && git show "$(TOKENS_REF):README.md" > "$$tmp/README.md" \
	  && $(LUA) bin/check-components.lua "$$tmp/manifest.json" "$$tmp/vimado" "$$tmp/manga" "$$tmp/README.md"

# vimado's Canon README says the canons are "copied unchanged from manga (t)ui": hold it to that
CANONS = sfx kaomoji ascii-art
check-canon:  ## fail if vimado's assets/Canon/{sfx,kaomoji,ascii-art}.md differ from manga (t)ui's assets/
	@tmp=$$(mktemp -d) && trap 'rm -rf "$$tmp"' EXIT && rc=0 \
	  && for c in $(CANONS); do \
	    git show "$(TOKENS_REF):assets/Canon/$$c.md" > "$$tmp/vimado-$$c.md" \
	    && git show "$(MANGA_REF):assets/$$c.md" > "$$tmp/manga-$$c.md" \
	    && { diff -u "$$tmp/manga-$$c.md" "$$tmp/vimado-$$c.md" || { echo "check-canon: $$c.md drifted from manga (t)ui" >&2; rc=1; }; } \
	    || exit 2; \
	  done && [ $$rc = 0 ] && echo "check-canon: $(CANONS) match manga (t)ui"

test-integration:  ## vimado AI in awesome under xvfb against a mock Ollama
	xvfb-run -a bash spec/ai/integration/run.sh

test-integration-prompt:  ## as test-integration, with the simple prompt widget
	xvfb-run -a bash spec/ai/integration/run_prompt.sh

test-integration-real:  ## vimado AI against a real Ollama on :11434
	xvfb-run -a bash spec/ai/integration/run_real.sh

# run.sh at 1280x800: tall enough for the gutter's sys cells (vimado_widgets_state)
test-integration-mcp:  ## vimado's MCP socket and tools in awesome under xvfb
	xvfb-run -a -s "-screen 0 1280x800x24" bash spec/mcp/integration/run.sh
	xvfb-run -a bash spec/mcp/integration/run_tiers.sh
	xvfb-run -a bash spec/mcp/integration/run_dev.sh
	xvfb-run -a bash spec/mcp/integration/run_dmenu.sh
	xvfb-run -a bash spec/mcp/integration/run_palette.sh
	xvfb-run -a -s "-screen 0 1280x1024x24" bash spec/mcp/integration/run_osk.sh
	xvfb-run -a bash spec/mcp/integration/run_keyhint.sh
	xvfb-run -a bash spec/mcp/integration/run_autogutter.sh
	xvfb-run -a -s "-screen 0 1280x800x24 -dpi 100" bash spec/mcp/integration/run_firststart.sh
	xvfb-run -a -s "-screen 0 1280x800x24" bash spec/mcp/integration/run_nahuibar.sh
	xvfb-run -a -s "-screen 0 1280x800x24" bash spec/mcp/integration/run_longpress.sh
	xvfb-run -a -s "-screen 0 2048x768x24" bash spec/mcp/integration/run_multihead.sh

# 1280x800: bin/vimado-tutor's size; the script adds a two-head Xephyr run
test-integration-tutor:  ## replay every vimado tutor lesson's solution in awesome under xvfb
	xvfb-run -a -s "-screen 0 1280x800x24" bash spec/tutor/integration/run.sh
	xvfb-run -a -s "-screen 0 1280x800x24" bash spec/tutor/integration/nested.sh

# not part of check: GitHub's check.yml runs it as a step of its own (Woodpecker doesn't);
# needs bash, lua5.3 and GNU find and ln, which busybox alone lacks
test-setup:  ## bin/vimado-setup, install.sh and their --undo in throwaway homes (no X server)
	bash spec/install/setup.sh

# The tree keeps the checkout's layout, so everything resolves under config.root as it does there.
# No git here: it runs from a release tarball. It removes nothing: uninstall before an upgrade.
install:  ## install vimado system-wide (PREFIX, DESTDIR, WITHOUT_FONTS); see INSTALL.md
	$(if $(filter /%,$(PREFIX)),,$(error PREFIX must be an absolute path, not '$(PREFIX)'))
	$(if $(filter-out $(FONT_FAMILIES),$(WITHOUT_FONTS)),$(error WITHOUT_FONTS takes: $(FONT_FAMILIES)))
	@{ find vimado examples -name '*.lua' && ls rc.lua theme.lua config.example.lua wallpapers/*.svg kitty/*.conf \
	    README.md INSTALL.md CHANGELOG.md docs/*.md docs/licenses/*.txt; } \
	  | while read -r f; do install -Dm644 "$$f" "$(SHARE)/vimado/$$f" || exit 1; done
	@for f in $(RUNTIME_BIN); do install -Dm755 "bin/$$f" "$(SHARE)/vimado/bin/$$f" || exit 1; done
	@install -d "$(DESTDIR)$(PREFIX)/bin" "$(SHARE)/xsessions" "$(SHARE)/wayland-sessions"
	@ln -sfn ../share/vimado/bin/vimado "$(DESTDIR)$(PREFIX)/bin/vimado"
	@sed 's|@EXEC@|$(PREFIX)/share/vimado/bin/vimado-awesome|' sessions/vimado.desktop.in > "$(SHARE)/xsessions/vimado.desktop"
	@sed 's|@EXEC@|$(PREFIX)/share/vimado/bin/vimado-somewm|' sessions/vimado-somewm.desktop.in > "$(SHARE)/wayland-sessions/vimado-somewm.desktop"
	@chmod 644 "$(SHARE)/xsessions/vimado.desktop" "$(SHARE)/wayland-sessions/vimado-somewm.desktop"
# the tree links its units: MCP's session_state lists them from there
	@install -d "$(SHARE)/vimado/systemd/user" "$(UNITS)/vimado-session.target.wants"
	@for f in systemd/user/vimado-*; do install -m644 "$$f" "$(UNITS)/" \
	  && ln -sfn "../../../../lib/$$f" "$(SHARE)/vimado/$$f" || exit 1; done
	@for u in $(CORE_UNITS); do ln -sfn "../$$u.service" "$(UNITS)/vimado-session.target.wants/$$u.service" || exit 1; done
	@for a in $(XDG_TWINS); do install -Dm644 systemd/user/xdg-twin.conf "$(UNITS)/$$a@autostart.service.d/vimado.conf" || exit 1; done
	@install -Dm644 LICENSE "$(SHARE)/licenses/vimado/LICENSE"
	@for f in fonts/*.ttf; do \
	  to=$${f#fonts/}; \
	  case $$to in darumadrop-one-*) to=DarumadropOne-Regular.ttf ;; yusei-magic-*) to=YuseiMagic-Regular.ttf ;; esac; \
	  case " $(WITHOUT_FONTS) " in *" $${to%%-*} "*) continue ;; esac; \
	  install -Dm644 "$$f" "$(SHARE)/fonts/vimado/$$to" || exit 1; \
	  for l in fonts/$${to%%-*}-*.txt fonts/$${to%%-*}-*.md; do \
	    [ ! -e "$$l" ] || install -m644 "$$l" "$(SHARE)/licenses/vimado/" || exit 1; \
	  done; \
	done
	@echo "installed vimado under $(DESTDIR)$(PREFIX); log out and choose \"vimado\""

# only what install creates: with PREFIX=~/.local, share/vimado also holds vimado AI's history, and
# share/fonts/vimado is install.sh's
uninstall:  ## remove what make install put there (same PREFIX and DESTDIR); per-user files first: vimado setup --undo
	$(if $(filter /%,$(PREFIX)),,$(error PREFIX must be an absolute path, not '$(PREFIX)'))
	@for d in vimado examples wallpapers kitty docs bin systemd; do rm -rf "$(SHARE)/vimado/$$d"; done
	@for f in rc.lua theme.lua config.example.lua README.md INSTALL.md CHANGELOG.md; do rm -f "$(SHARE)/vimado/$$f"; done
	@for f in $(FONT_FAMILIES); do rm -f "$(SHARE)/fonts/vimado/$$f"-*.ttf "$(SHARE)/licenses/vimado/$$f"-*; done
	rm -f "$(SHARE)/licenses/vimado/LICENSE"
	@for d in vimado fonts/vimado licenses/vimado; do \
	  [ ! -d "$(SHARE)/$$d" ] || rmdir --ignore-fail-on-non-empty "$(SHARE)/$$d"; done
	rm -f "$(DESTDIR)$(PREFIX)/bin/vimado" "$(SHARE)/xsessions/vimado.desktop" "$(SHARE)/wayland-sessions/vimado-somewm.desktop"
	@for u in $(CORE_UNITS); do rm -f "$(UNITS)/vimado-session.target.wants/$$u.service"; done
	@for f in systemd/user/vimado-*; do rm -f "$(UNITS)/$${f##*/}"; done
	@for a in $(XDG_TWINS); do rm -f "$(UNITS)/$$a@autostart.service.d/vimado.conf"; done
	@for d in vimado-session.target $(XDG_TWINS); do \
	  case $$d in *.target) d="$(UNITS)/$$d.wants" ;; *) d="$(UNITS)/$$d@autostart.service.d" ;; esac; \
	  [ ! -d "$$d" ] || rmdir --ignore-fail-on-non-empty "$$d"; done

# not part of check: needs bwrap, Xvfb, Xephyr and awesome
test-install:  ## make install into a throwaway DESTDIR, then run vimado from it read-only at /usr with no checkout in sight
	bash spec/install/system.sh

# not part of check: needs podman (ENGINE=docker for docker) and the network
test-package:  ## build the Arch package and the .deb and test each in a clean container (DISTRO="arch ubuntu:24.04 ubuntu:26.04", ENGINE, OUT)
	bash spec/install/package.sh $(DISTRO)

test-somewm:  ## boot vimado headless under somewm, list the widgets Clay refuses, MCP + modal keys with Wayland clients (SOMEWM_PREFIX)
	SOMEWM_PREFIX="$(SOMEWM_PREFIX)" bash spec/somewm/run.sh
	SOMEWM_PREFIX="$(SOMEWM_PREFIX)" bash spec/somewm/clients.sh

xephyr:  ## run vimado in a nested Xephyr display (functional test)
	bin/test-xephyr.sh

bench:  ## window-management latency, vimado vs the stock rc.lua, and vimado's felt scenarios (palette, launcher, modes, folds, restart), in nested Xephyr (BENCH_ARGS, AWESOME)
	bin/bench-wm-ops.sh $(BENCH_ARGS)

# docs/MAINTAINING.md "Releases", steps 3 and 7. They edit tracked files (vimado/version.lua, CHANGELOG.md,
# packaging/arch/PKGBUILD) and nothing else: no commit, no tag, no push. Not part of check.
.PHONY: release-prep release-next
release-prep:  ## step 3 of a release: VERSION=X.Y.Z into vimado/version.lua, the PKGBUILD and CHANGELOG.md's Unreleased, dated DATE (default today (UTC))
	$(if $(VERSION),,$(error usage: make release-prep VERSION=X.Y.Z [DATE=YYYY-MM-DD]))
	@$(LUA) bin/release-prep.lua release "$(VERSION)" "$(or $(DATE),$(shell date -u +%F))"

release-next:  ## step 7 of a release: main carries VERSION=X.Y.Z with -dev and a new Unreleased section
	$(if $(VERSION),,$(error usage: make release-next VERSION=X.Y.Z))
	@$(LUA) bin/release-prep.lua next "$(VERSION)"
