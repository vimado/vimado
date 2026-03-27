BUSTED    = ~/.luarocks/bin/busted
LUA       = /usr/bin/lua5.3
BUSTED_FLAGS = --lua=$(LUA) --output=TAP

.PHONY: test test-unit test-integration gen-spec install clean

gen-spec:
	@echo "Generating fllowm/spec.lua from spec/awesome-api.md"
	@lua5.3 -e ' \
		local f = io.open("spec/awesome-api.md", "r"); \
		local content = f:read("*a"); f:close(); \
		local out = io.open("fllowm/spec.lua", "w"); \
		out:write("-- AUTO-GENERATED from spec/awesome-api.md. Do not edit.\n"); \
		out:write("return [[\n"); \
		out:write(content); \
		out:write("]]\n"); \
		out:close(); \
		print("Generated fllowm/spec.lua")'

test-unit:
	$(BUSTED) $(BUSTED_FLAGS) tests/unit/

test-integration:
	xvfb-run -a bash tests/integration/run.sh

test: test-unit test-integration

install: gen-spec
	luarocks make fllowm-scm-1.rockspec

clean:
	rm -f fllowm/spec.lua
