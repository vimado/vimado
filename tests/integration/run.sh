#!/usr/bin/env bash
# tests/integration/run.sh
set -e

MOCK_PORT=19999
DISPLAY_NUM=:99
AWESOME_CONF="$(pwd)/tests/integration/rc_test.lua"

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

# Start AwesomeWM under Xvfb
DISPLAY=$DISPLAY_NUM xvfb-run -n 99 -s "-screen 0 1920x1080x24" \
  awesome --config "$AWESOME_CONF" &
AWESOME_PID=$!
sleep 2

# Run test assertions via awesome-client
DISPLAY=$DISPLAY_NUM awesome-client '
  local fllowm_widget = package.loaded["fllowm"]
  if fllowm_widget then
    return "PASS: fllowm loaded"
  else
    return "FAIL: fllowm not loaded"
  end
' | grep -q "PASS" && echo "TEST PASS: fllowm loads in AwesomeWM" || (echo "TEST FAIL: fllowm did not load" && exit 1)

echo "All integration tests passed."
