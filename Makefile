# vimado — build and checks. The shell (vimado/) is Lua; vimado AI is Fennel in
# src/vimado/ai/, compiled to the committed vimado/ai/*.lua (never edit those).
# optional, untracked per-machine overrides (see .make.env.example); included
# first so its values beat the ?= defaults below, while command-line values win
-include .make.env

LUA         ?= /usr/bin/lua5.3
LUA_VERSION ?= 5.3

# the LuaJIT gate (check-luajit); BUSTED_ARGS goes to busted in test-luajit
LUAJIT      ?= luajit
BUSTED_ARGS ?=

FENNEL         ?= fennel

FENNEL_GLOBALS  = awful,wibox,beautiful,gears,client,screen,root,naughty,awesome,require,print,next,pairs,ipairs,type,tostring,tonumber,math,string,table,io,os,pcall,xpcall,error,assert,setmetatable,getmetatable,rawget,rawset,rawequal,select,unpack,load,loadstring,_ENV,_VERSION
FENNEL_MACRO_PATH = src/?.fnl
AI_SRC = src/vimado/ai
AI_OUT = vimado/ai
# tokens.json lives on the orphan branch docs/vimado-design; TOKENS_JSON=path
# reads a local file instead.
TOKENS_REF  ?= origin/docs/vimado-design
TOKENS_JSON ?=
TOKENS_CAT   = $(if $(TOKENS_JSON),cat "$(TOKENS_JSON)",git show "$(TOKENS_REF):tokens.json")
# a design system's cards: components/<Name>/ dirs with a README.md or preview.html
CARDS = git ls-tree -r --name-only "$(1):components" | grep -E '^[^/]+/(README\.md|preview\.html)$$' | cut -d/ -f1 | sort -u
# the manga skin's upstream, manga (t)ui, snapshotted on the orphan branch docs/manga-tui-design
MANGA_REF   ?= origin/docs/manga-tui-design
# flags for bin/bench-wm-ops.sh (make bench); AWESOME=path in the env picks the build
BENCH_ARGS  ?=
# somewm install prefix for make test-somewm (bin/somewm, bin/somewm-client); empty uses PATH
SOMEWM_PREFIX ?=
LUA_FILES = $(shell git ls-files 'vimado/*.lua' rc.lua theme.lua config.example.lua)

.PHONY: check test lint syntax check-luajit syntax-luajit lint-luajit test-luajit compile-fennel check-compiled gen-spec gen-tokens check-tokens gen-kitty check-kitty gen-gtk check-gtk gen-qt check-qt gen-keys check-keys check-assets check-design check-manga-tokens check-components check-canon test-integration test-integration-prompt test-integration-real test-integration-mcp test-integration-tutor test-somewm xephyr bench

# the gate: everything below that needs no X server
check: syntax lint check-compiled check-kitty check-gtk check-qt check-keys test  ## syntax, lint, compiled-drift, kitty/gtk/qt/keys-drift and unit tests (no X server)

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

# Not part of check until the LuaJIT port lands (#449): each target fails and lists what
# blocks vimado there. -k: one failing must not hide the others' lists.
check-luajit:  ## the LuaJIT gate: syntax-luajit, lint-luajit and test-luajit, all run (fails until the port lands)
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

compile-fennel:  ## compile src/vimado/ai/*.fnl to vimado/ai/*.lua
	@command -v $(FENNEL) >/dev/null 2>&1 || { \
	  echo "fennel not found — run: luarocks --lua-version $(LUA_VERSION) install fennel 1.5.1-1"; \
	  exit 1; \
	}
	@for f in $(AI_SRC)/*.fnl; do \
	  [ -f "$$f" ] || continue; \
	  out=$(AI_OUT)/$$(basename "$${f%.fnl}.lua"); \
	  echo "  FNC $$f -> $$out"; \
	  $(FENNEL) --globals "$(FENNEL_GLOBALS)" --add-macro-path "$(FENNEL_MACRO_PATH)" --compile "$$f" > "$$out.tmp" && mv "$$out.tmp" "$$out" || { rm -f "$$out.tmp"; exit 1; }; \
	done

check-compiled:  ## fail if vimado/ai/*.lua is stale against its .fnl
	@command -v $(FENNEL) >/dev/null 2>&1 || { \
	  echo "fennel not found — run: luarocks --lua-version $(LUA_VERSION) install fennel 1.5.1-1"; \
	  exit 1; \
	}
	@tmpdir=$$(mktemp -d); \
	ok=true; \
	for f in $(AI_SRC)/*.fnl; do \
	  [ -f "$$f" ] || continue; \
	  base=$$(basename "$${f%.fnl}.lua"); \
	  out=$$tmpdir/$$base; \
	  $(FENNEL) --globals "$(FENNEL_GLOBALS)" --add-macro-path "$(FENNEL_MACRO_PATH)" --compile "$$f" > "$$out" || { rm -rf "$$tmpdir"; exit 1; }; \
	  diff -u "$(AI_OUT)/$$base" "$$out" || ok=false; \
	done; \
	rm -rf "$$tmpdir"; \
	$$ok || exit 1; \
	echo "check-compiled: all compiled outputs are up to date"

gen-spec:  ## regenerate vimado/ai/spec.lua from src/vimado/ai/awesome-api.md
	@echo "Generating $(AI_OUT)/spec.lua from $(AI_SRC)/awesome-api.md"
	@$(LUA) -e 'local f = io.open("$(AI_SRC)/awesome-api.md", "r"); local content = f:read("*a"); f:close(); local out = io.open("$(AI_OUT)/spec.lua", "w"); out:write("-- AUTO-GENERATED from $(AI_SRC)/awesome-api.md. Do not edit.\n"); out:write("return [[\n"); out:write(content); out:write("]]\n"); out:close(); print("Generated $(AI_OUT)/spec.lua")'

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

gen-gtk:  ## regenerate gtk/vimado-<theme>.gtk{3,4}.css from vimado/tokens.lua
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

gen-keys:  ## regenerate docs/KEYBINDINGS.md's key tables (gen:keys markers) from the keytables
	@tmp=$$(mktemp) && trap 'rm -f "$$tmp"' EXIT && $(LUA) bin/gen-keys.lua docs/KEYBINDINGS.md > "$$tmp" \
	  && cat "$$tmp" > docs/KEYBINDINGS.md && echo "Generated docs/KEYBINDINGS.md key tables"

# part of check, like check-kitty: a keytable change needs make gen-keys
check-keys:  ## fail if docs/KEYBINDINGS.md's key tables are stale against the keytables
	@tmp=$$(mktemp) && trap 'rm -f "$$tmp"' EXIT && $(LUA) bin/gen-keys.lua docs/KEYBINDINGS.md > "$$tmp" \
	  && diff -u docs/KEYBINDINGS.md "$$tmp" && echo "check-keys: docs/KEYBINDINGS.md key tables are up to date"

# not part of check, like check-tokens: it needs tokens.json from the design branch
check-assets:  ## fail if a tokens.json font family is neither in fonts/ (with a licence) nor in docs/ASSETS.md
	@$(TOKENS_CAT) | $(LUA) bin/check-assets.lua

# not part of check, like check-tokens: both need the design branches, and a design change
# shouldn't fail unrelated work. Run check-design after every artifact re-snapshot.
check-design: check-manga-tokens check-components check-canon  ## fail if vimado's design snapshot drifted from manga (t)ui's (tokens, component ownership, text canons)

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
	xvfb-run -a -s "-screen 0 2048x768x24" bash spec/mcp/integration/run_multihead.sh

# 1280x800: bin/vimado-tutor's size; the script adds a two-head Xephyr run
test-integration-tutor:  ## replay every vimado tutor lesson's solution in awesome under xvfb
	xvfb-run -a -s "-screen 0 1280x800x24" bash spec/tutor/integration/run.sh

test-somewm:  ## boot vimado headless under somewm, list the widgets Clay refuses, MCP + modal keys with Wayland clients (SOMEWM_PREFIX)
	SOMEWM_PREFIX="$(SOMEWM_PREFIX)" bash spec/somewm/run.sh
	SOMEWM_PREFIX="$(SOMEWM_PREFIX)" bash spec/somewm/clients.sh

xephyr:  ## run vimado in a nested Xephyr display (functional test)
	bin/test-xephyr.sh

bench:  ## window-management latency, vimado vs the stock rc.lua, in nested Xephyr (BENCH_ARGS, AWESOME)
	bin/bench-wm-ops.sh $(BENCH_ARGS)
