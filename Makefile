LUA         = /usr/bin/lua5.3
LUA_VERSION = 5.3

FENNEL         ?= fennel

-include .make.env
OLLAMA_HOST  ?= 127.0.0.1
OLLAMA_PORT  ?= 11434
OLLAMA_MODEL ?= qwen2.5:3b
LLM_API      ?= ollama
DEV_LOG     ?= $(CURDIR)/awesome-dev.log
FENNEL_GLOBALS  = awful,wibox,beautiful,gears,client,screen,root,naughty,awesome,require,print,next,pairs,ipairs,type,tostring,tonumber,math,string,table,io,os,pcall,xpcall,error,assert,setmetatable,getmetatable,rawget,rawset,rawequal,select,unpack,load,loadstring,_ENV,_VERSION
FENNEL_MACRO_PATH = src/?.fnl

DEMO_CONF   = $(CURDIR)/examples/rc.lua
DEMO_SIZE   = 1280x800
XEPHYR_DISP = :1
XPRA_DISP   = :2000

.PHONY: test test-unit test-fennel-ls test-integration test-integration-prompt test-integration-real gen-spec install clean demo-xephyr demo-xpra demo-stop compile-fennel check-compiled dev watch

compile-fennel:
	@command -v $(FENNEL) >/dev/null 2>&1 || { \
	  echo "fennel not found — run: luarocks --lua-version $(LUA_VERSION) install fennel 1.5.1-1"; \
	  exit 1; \
	}
	@for f in src/fllowm/*.fnl; do \
	  [ -f "$$f" ] || continue; \
	  out=fllowm/$$(basename "$${f%.fnl}.lua"); \
	  echo "  FNC $$f -> $$out"; \
	  $(FENNEL) --globals "$(FENNEL_GLOBALS)" --add-macro-path "$(FENNEL_MACRO_PATH)" --compile "$$f" > "$$out.tmp" && mv "$$out.tmp" "$$out" || { rm -f "$$out.tmp"; exit 1; }; \
	done
	@$(FENNEL) --globals "$(FENNEL_GLOBALS)" --add-macro-path "$(FENNEL_MACRO_PATH)" \
	  --compile examples/rc.fnl > examples/rc.lua.tmp && mv examples/rc.lua.tmp examples/rc.lua \
	  || { rm -f examples/rc.lua.tmp; exit 1; }

check-compiled:
	@command -v $(FENNEL) >/dev/null 2>&1 || { \
	  echo "fennel not found — run: luarocks --lua-version $(LUA_VERSION) install fennel 1.5.1-1"; \
	  exit 1; \
	}
	@tmpdir=$$(mktemp -d); \
	ok=true; \
	for f in src/fllowm/*.fnl; do \
	  [ -f "$$f" ] || continue; \
	  base=$$(basename "$${f%.fnl}.lua"); \
	  out=$$tmpdir/$$base; \
	  $(FENNEL) --globals "$(FENNEL_GLOBALS)" --add-macro-path "$(FENNEL_MACRO_PATH)" --compile "$$f" > "$$out" || { rm -rf "$$tmpdir"; exit 1; }; \
	  diff -u "fllowm/$$base" "$$out" || ok=false; \
	done; \
	$(FENNEL) --globals "$(FENNEL_GLOBALS)" --add-macro-path "$(FENNEL_MACRO_PATH)" \
	  --compile examples/rc.fnl > "$$tmpdir/rc.lua" || { rm -rf "$$tmpdir"; exit 1; }; \
	diff -u "examples/rc.lua" "$$tmpdir/rc.lua" || ok=false; \
	rm -rf "$$tmpdir"; \
	$$ok || exit 1; \
	echo "check-compiled: all compiled outputs are up to date"

gen-spec:
	@echo "Generating fllowm/spec.lua from spec/awesome-api.md"
	@$(LUA) -e 'local f = io.open("spec/awesome-api.md", "r"); local content = f:read("*a"); f:close(); local out = io.open("fllowm/spec.lua", "w"); out:write("-- AUTO-GENERATED from spec/awesome-api.md. Do not edit.\n"); out:write("return [[\n"); out:write(content); out:write("]]\n"); out:close(); print("Generated fllowm/spec.lua")'

test-unit:
	$(LUA) run_tests.lua tests/unit/ --output=TAP

test-fennel-ls:
	lua5.4 tests/fennel_ls_test.lua

test-integration:
	xvfb-run -a bash tests/integration/run.sh

test-integration-prompt:
	xvfb-run -a bash tests/integration/run_prompt.sh

test-integration-real:
	xvfb-run -a bash tests/integration/run_real.sh

test: test-unit test-fennel-ls test-integration

install: compile-fennel gen-spec
	luarocks --lua-version $(LUA_VERSION) make fllowm-scm-1.rockspec

clean:
	rm -f fllowm/spec.lua

LUA_MODULES = $(CURDIR)/lua_modules/share/lua/$(LUA_VERSION)
demo-xephyr demo-xpra: export LUA_PATH    := $(CURDIR)/?.lua;$(CURDIR)/?/init.lua;$(LUA_MODULES)/?.lua;$(LUA_MODULES)/?/init.lua;$(shell $(LUA) -e 'print(package.path)')
demo-xephyr demo-xpra: export OLLAMA_HOST  := $(OLLAMA_HOST)
demo-xephyr demo-xpra: export OLLAMA_PORT  := $(OLLAMA_PORT)
demo-xephyr demo-xpra: export OLLAMA_MODEL := $(OLLAMA_MODEL)
demo-xephyr demo-xpra: export LLM_API := $(LLM_API)

demo-xephyr:
	@echo "Starting AwesomeWM in Xephyr on $(XEPHYR_DISP) ($(DEMO_SIZE))"
	@echo "Press Mod4+g inside the window to open fllowm."
	@Xephyr $(XEPHYR_DISP) -screen $(DEMO_SIZE) -resizeable & \
	  XPID=$$!; \
	  sleep 0.5; \
	  DISPLAY=$(XEPHYR_DISP) awesome --config $(DEMO_CONF); \
	  kill $$XPID 2>/dev/null || true

demo-xpra:
	@echo "Starting AwesomeWM under xpra on $(XPRA_DISP)"
	@echo "Ctrl-C detaches without stopping the session."
	@echo "Press Mod4+g inside the window to open fllowm."
	xpra start-desktop $(XPRA_DISP) \
	  --start-child="awesome --config $(DEMO_CONF)" \
	  --exit-with-children=yes \
	  $(if $(AWESOME_LOG),--log-file=$(AWESOME_LOG),) \
	  --xvfb="Xvfb +extension Composite +extension GLX +extension RANDR +extension RENDER -nolisten tcp -noreset"
	xpra attach $(XPRA_DISP)

demo-stop:
	@echo "Stopping demo processes..."
	@xpra stop $(XPRA_DISP) 2>/dev/null || true
	@pgrep -f "Xephyr $(XEPHYR_DISP)" 2>/dev/null | grep -v $$ | xargs kill 2>/dev/null || true
	@echo "Done."

dev: compile-fennel
	@echo "awesome log: $(DEV_LOG)"
	$(MAKE) demo-xpra AWESOME_LOG=$(DEV_LOG)

watch:
	@command -v inotifywait >/dev/null 2>&1 || { \
	  echo "inotifywait not found — install inotify-tools (e.g. sudo pacman -S inotify-tools)"; \
	  exit 1; \
	}
	@echo "Watching src/fllowm/ for .fnl changes (Ctrl-C to stop)..."
	@inotifywait -r -m -e close_write,moved_to --include '\.fnl$$' src/fllowm/ 2>/dev/null | \
	  while read dir event file; do \
	    echo "[$$(date +%H:%M:%S)] Changed: $$dir$$file"; \
	    if $(MAKE) --no-print-directory compile-fennel; then \
	      DISPLAY=$(XPRA_DISP) awesome-client "awesome.restart()" 2>/dev/null \
	        || echo "  [warn] awesome-client failed — is xpra running?"; \
	      echo "  [ok] Reloaded AwesomeWM"; \
	    else \
	      echo "  [err] Compile failed — skipping reload"; \
	    fi; \
	  done
