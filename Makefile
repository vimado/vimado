LUA         = /usr/bin/lua5.3
LUA_VERSION = 5.3

DEMO_CONF   = $(CURDIR)/examples/rc.lua
DEMO_SIZE   = 1280x800
XEPHYR_DISP = :1
XPRA_DISP   = :2

.PHONY: test test-unit test-integration test-integration-prompt test-integration-real gen-spec install clean demo-xephyr demo-xpra demo-stop

gen-spec:
	@echo "Generating fllowm/spec.lua from spec/awesome-api.md"
	@$(LUA) -e 'local f = io.open("spec/awesome-api.md", "r"); local content = f:read("*a"); f:close(); local out = io.open("fllowm/spec.lua", "w"); out:write("-- AUTO-GENERATED from spec/awesome-api.md. Do not edit.\n"); out:write("return [[\n"); out:write(content); out:write("]]\n"); out:close(); print("Generated fllowm/spec.lua")'

test-unit:
	$(LUA) run_tests.lua tests/unit/ --output=TAP

test-integration:
	xvfb-run -a bash tests/integration/run.sh

test-integration-prompt:
	xvfb-run -a bash tests/integration/run_prompt.sh

test-integration-real:
	xvfb-run -a bash tests/integration/run_real.sh

test: test-unit test-integration

install: gen-spec
	luarocks --lua-version $(LUA_VERSION) make fllowm-scm-1.rockspec

clean:
	rm -f fllowm/spec.lua

demo-xephyr demo-xpra: export LUA_PATH := $(CURDIR)/?.lua;$(CURDIR)/?/init.lua;$(shell $(LUA) -e 'print(package.path)')

demo-xephyr:
	@echo "Starting AwesomeWM in Xephyr on $(XEPHYR_DISP) ($(DEMO_SIZE))"
	@echo "Press Mod4+F1 inside the window to open fllowm."
	@Xephyr $(XEPHYR_DISP) -screen $(DEMO_SIZE) -resizeable & \
	  XPID=$$!; \
	  sleep 0.5; \
	  DISPLAY=$(XEPHYR_DISP) awesome --config $(DEMO_CONF); \
	  kill $$XPID 2>/dev/null || true

demo-xpra:
	@echo "Starting AwesomeWM under xpra on $(XPRA_DISP)"
	@echo "Ctrl-C detaches without stopping the session."
	@echo "Press Mod4+F1 inside the window to open fllowm."
	xpra start-desktop $(XPRA_DISP) \
	  --start="awesome --config $(DEMO_CONF)" \
	  --exit-with-children=yes
	xpra attach $(XPRA_DISP)

demo-stop:
	@echo "Stopping demo processes..."
	@pkill -f "Xephyr $(XEPHYR_DISP)" 2>/dev/null || true
	@pkill -f "xpra.*$(XPRA_DISP)" 2>/dev/null || true
	@echo "Done."
