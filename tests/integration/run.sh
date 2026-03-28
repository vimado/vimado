#!/usr/bin/env bash
# tests/integration/run.sh
set -e

# Re-exec under a D-Bus session if not already in one.
# awesome-client requires D-Bus to reach AwesomeWM.
[ -z "$DBUS_SESSION_BUS_ADDRESS" ] && exec dbus-run-session -- "$0" "$@"

MOCK_PORT=19999
AWESOME_CONF="$(pwd)/tests/integration/rc_test.lua"

# Detect the Lua version awesome uses and build a complete Lua search path.
# $(pwd)/?.lua  — finds fllowm in the project root (not installed)
# luarocks path — finds dkjson (and any other user-installed rocks)
# ;; at the end  — keeps awesome's own built-in search paths
LUA_VER=$(awesome --version 2>&1 | grep -oP 'running with Lua \K[0-9]+\.[0-9]+') || true
LR_PATH=$(luarocks --lua-version "${LUA_VER:-5.3}" path --lr-path 2>/dev/null) || true
export LUA_PATH="$(pwd)/?.lua;$(pwd)/?/init.lua;${LR_PATH};;"

cleanup() {
  kill "$MOCK_PID" 2>/dev/null || true
  kill "$AWESOME_PID" 2>/dev/null || true
}
trap cleanup EXIT

# Start mock Ollama
MOCK_RESPONSE='{"type":"answer","text":"2 clients: Terminal, Firefox"}' \
  python3 tests/integration/mock_ollama.py $MOCK_PORT &
MOCK_PID=$!
sleep 0.5

# Start AwesomeWM. $DISPLAY is already set by the outer xvfb-run in the Makefile.
awesome --config "$AWESOME_CONF" &
AWESOME_PID=$!
sleep 2

# Run test assertions via awesome-client
awesome-client '
  local fllowm_widget = package.loaded["fllowm"]
  if fllowm_widget then
    return "PASS: fllowm loaded"
  else
    return "FAIL: fllowm not loaded"
  end
' | grep -q "PASS" && echo "TEST PASS: fllowm loads in AwesomeWM" || (echo "TEST FAIL: fllowm did not load" && exit 1)

echo "All integration tests passed."
