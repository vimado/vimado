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

# Preflight: xdotool is required for the prompt input test
command -v xdotool >/dev/null 2>&1 \
  || { echo "ERROR: xdotool not found — install it to run prompt input tests"; exit 1; }

# Start mock Ollama
# MOCK_RESPONSE must be a valid fllowm JSON envelope with at least a "type" field:
# mock_ollama.py places it verbatim into message.content, and ollama.parse_response()
# does a second json.decode on that field and checks the resulting "type" key.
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

# Guard: ensure _chat was initialised before interacting with it
awesome-client '
  if package.loaded["fllowm"]._chat then
    return "PASS: _chat ready"
  else
    return "FAIL: _chat is nil"
  end
' | grep -q "PASS" \
  && echo "TEST PASS: _chat initialised" \
  || { echo "TEST FAIL: _chat is nil after setup"; exit 1; }

# Show the widget — this starts awful.prompt and grabs keyboard focus
# Note: || only catches D-Bus transport failures; Lua runtime errors in :show()
# return exit 0 from awesome-client and are not caught here.
awesome-client 'package.loaded["fllowm"]._chat:show()' \
  || { echo "TEST FAIL: could not call _chat:show()"; exit 1; }
sleep 0.5   # allow X keygrab to establish

# Type a message and submit
xdotool type --clearmodifiers "hello fllowm"
xdotool key Return

# Wait for async Ollama round-trip (mock server responds instantly; 1 s has ample margin)
sleep 1

# Verify the assistant response appears in the message list
awesome-client '
  -- _messages is a semi-private field; accessed here intentionally for test observability.
  local msgs = package.loaded["fllowm"]._chat._messages
  local last = msgs[#msgs]
  if last and last.role == "assistant" and last.text:find("2 clients") then
    return "PASS: got assistant response"
  else
    local got = last and (last.role .. ": " .. tostring(last.text)) or "no messages"
    return "FAIL: expected assistant response, got: " .. got
  end
' | grep -q "PASS" \
  && echo "TEST PASS: prompt input round-trip" \
  || { echo "TEST FAIL: prompt input round-trip did not produce expected response"; exit 1; }

echo "All integration tests passed."
