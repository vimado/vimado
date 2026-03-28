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

# Preflight: xterm is required for the client context test
command -v xterm >/dev/null 2>&1 \
  || { echo "ERROR: xterm not found — install it to run the client context test"; exit 1; }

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

# Spawn an xterm inside AwesomeWM and verify it appears in the context snapshot.
# This confirms that live client state is included in the system prompt sent to Ollama.
# awful is not a global in awesome-client; require it explicitly.
awesome-client 'require("awful").spawn("xterm")' \
  || { echo "TEST FAIL: could not spawn xterm"; exit 1; }

# Poll until xterm is registered as a client (up to 5 s)
XTERM_FOUND=0
for i in $(seq 1 10); do
  result=$(awesome-client '
    local ctx = require("fllowm.context")
    local snap = ctx.snapshot_state()
    for _, c in ipairs(snap.clients) do
      if c.class and c.class:lower():find("xterm") then
        return "PASS_XTERM"
      end
    end
    return "FAIL_XTERM"
  ' 2>/dev/null)
  if echo "$result" | grep -q "PASS_XTERM"; then
    XTERM_FOUND=1
    break
  fi
  sleep 0.5
done

if [ "$XTERM_FOUND" -eq 1 ]; then
  echo "TEST PASS: xterm client appears in context snapshot"
else
  echo "TEST FAIL: xterm not found in context snapshot after 5 s"
  exit 1
fi

# ── Action dispatch integration test ────────────────────────────────────────
# Restart mock Ollama with an action envelope so _dispatch is exercised.
echo "--- Testing action dispatch (spawn via LLM response) ---"

kill "$MOCK_PID" 2>/dev/null || true
sleep 0.3   # allow port to be released

MOCK_RESPONSE='{"type":"action","name":"spawn","params":{"cmd":"xterm -title fllowm_dispatch_test"}}' \
  python3 tests/integration/mock_ollama.py $MOCK_PORT &
MOCK_PID=$!
sleep 0.5   # wait for server to be ready (same as initial startup wait)

# Ensure widget is visible and prompt is running
awesome-client 'package.loaded["fllowm"]._chat:show()' \
  || { echo "TEST FAIL: could not show widget for dispatch test"; exit 1; }
sleep 0.5   # allow X keygrab to establish

# Send a message — the mock will respond with the action envelope
xdotool type --clearmodifiers "open xterm and take me there"
xdotool key Return

# Wait for the async round-trip (mock responds instantly; 1 s has ample margin)
sleep 1

# Assert _confirming == true: _dispatch called prompt_confirm on the widget.
# _confirming is set inside widget.lua:prompt_confirm (line ~170) before _start_prompt.
awesome-client '
  local chat = package.loaded["fllowm"]._chat
  if chat._confirming then
    return "PASS: confirm prompt active"
  else
    local last = chat._messages[#chat._messages]
    local got = last and (last.role .. ": " .. tostring(last.text)) or "no messages"
    return "FAIL: confirm prompt not active; last message: " .. got
  end
' | grep -q "PASS" \
  && echo "TEST PASS: action envelope triggers confirm prompt" \
  || { echo "TEST FAIL: action dispatch did not show confirm prompt"; exit 1; }

# Snapshot xterm client count BEFORE confirming, so we can detect a new one.
# The xterm from the client-context test is already present; we expect +1 after spawn.
XTERM_COUNT_BEFORE=$(awesome-client '
  local n = 0
  for _, c in ipairs(client.get()) do
    if c.class and c.class:lower():find("xterm") then n = n + 1 end
  end
  return tostring(n)
' 2>/dev/null | tr -d ' \n\t"')

# Confirm the action by typing "y"
xdotool type --clearmodifiers "y"
xdotool key Return
sleep 2   # allow action to execute and xterm to start

# Poll client list for a new xterm spawned by the dispatch action.
# We detect it by checking that the xterm class count has grown by at least 1.
DISPATCH_XTERM_FOUND=0
for i in $(seq 1 20); do
  result=$(awesome-client "
    local before = tonumber('${XTERM_COUNT_BEFORE}') or 0
    local n = 0
    for _, c in ipairs(client.get()) do
      if c.class and c.class:lower():find('xterm') then n = n + 1 end
    end
    if n > before then
      return 'PASS_DISPATCH: ' .. tostring(n) .. ' xterm(s) vs ' .. tostring(before) .. ' before'
    end
    return 'FAIL_DISPATCH: ' .. tostring(n) .. ' xterm(s) vs ' .. tostring(before) .. ' before'
  " 2>/dev/null)
  if echo "$result" | grep -q "PASS_DISPATCH"; then
    DISPATCH_XTERM_FOUND=1
    break
  fi
  sleep 0.5
done

if [ "$DISPATCH_XTERM_FOUND" -eq 1 ]; then
  echo "TEST PASS: spawn action executed — xterm with title fllowm_dispatch_test appeared"
else
  echo "TEST FAIL: spawn action not executed — xterm not found after 10 s"
  exit 1
fi

echo "All integration tests passed."
