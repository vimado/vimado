#!/usr/bin/env bash
# spec/ai/integration/run_real.sh
# Integration tests against a REAL Ollama instance (port 11434).
# Run with: xvfb-run -a bash spec/ai/integration/run_real.sh
set -e

# Re-exec under a D-Bus session if not already in one.
[ -z "${VIMADO_TEST_BUS:-}" ] && VIMADO_TEST_BUS=1 exec dbus-run-session -- "$0" "$@"

AWESOME_CONF="$(pwd)/spec/ai/integration/rc_test_real.lua"

# Detect the Lua version awesome uses and build a complete Lua search path.
AWESOME=${AWESOME:-awesome}   # the build under test, e.g. one on LuaJIT
# the first Lua x.y it names: "Compiled against Lua 5.1.4 (running with LuaJIT 2.1...)" loads 5.1 rocks
LUA_VER=$("$AWESOME" --version 2>&1 | grep -oP -m 1 'Compiled against Lua \K[0-9]+\.[0-9]+') || true
LR_PATH=$(luarocks --lua-version "${LUA_VER:-5.3}" path --lr-path 2>/dev/null) || true
export LUA_PATH="$(pwd)/?.lua;$(pwd)/?/init.lua;${LR_PATH};;"

cleanup() {
  kill "$AWESOME_PID" 2>/dev/null || true
}
trap cleanup EXIT

# Preflight: xdotool is required for the prompt input test
command -v xdotool >/dev/null 2>&1 \
  || { echo "ERROR: xdotool not found — install it to run prompt input tests"; exit 1; }

# Preflight: xterm is required for the client context test
command -v xterm >/dev/null 2>&1 \
  || { echo "ERROR: xterm not found — install it to run the client context test"; exit 1; }

# Preflight: verify Ollama is reachable
curl -sf http://127.0.0.1:11434/api/tags >/dev/null \
  || { echo "ERROR: Ollama not reachable at 127.0.0.1:11434 — start Ollama first"; exit 1; }

echo "Using real Ollama at 127.0.0.1:11434 (model: llama3.2:3b)"

# Start AwesomeWM. $DISPLAY is already set by the outer xvfb-run.
"$AWESOME" --config "$AWESOME_CONF" &
AWESOME_PID=$!
sleep 2

# Run test assertions via awesome-client
awesome-client '
  local vimado_ai_widget = package.loaded["vimado.ai"]
  if vimado_ai_widget then
    return "PASS: vimado AI loaded"
  else
    return "FAIL: vimado AI not loaded"
  end
' | grep -q "PASS" && echo "TEST PASS: vimado AI loads in AwesomeWM" || (echo "TEST FAIL: vimado AI did not load" && exit 1)

# Guard: ensure _chat was initialised before interacting with it
awesome-client '
  if package.loaded["vimado.ai"]._chat then
    return "PASS: _chat ready"
  else
    return "FAIL: _chat is nil"
  end
' | grep -q "PASS" \
  && echo "TEST PASS: _chat initialised" \
  || { echo "TEST FAIL: _chat is nil after setup"; exit 1; }

# Show the widget — this starts awful.prompt and grabs keyboard focus
awesome-client 'package.loaded["vimado.ai"]._chat:show()' \
  || { echo "TEST FAIL: could not call _chat:show()"; exit 1; }
sleep 0.5   # allow X keygrab to establish

# Type a message and submit — ask something the LLM can answer simply
xdotool type --clearmodifiers "how many clients are open right now"
xdotool key Return

# Wait for real Ollama round-trip (llama3.2:3b is fast; 15 s has ample margin)
echo "Waiting for Ollama response..."
sleep 15

# Verify the assistant response appears in the message list (any non-empty response)
awesome-client '
  local msgs = package.loaded["vimado.ai"]._chat._messages
  local last = msgs[#msgs]
  if last and last.role == "assistant" and last.text and last.text ~= "" then
    return "PASS: got assistant response: " .. last.text:sub(1, 80)
  else
    local got = last and (last.role .. ": " .. tostring(last.text)) or "no messages"
    return "FAIL: expected assistant response, got: " .. got
  end
' | grep -q "PASS" \
  && echo "TEST PASS: prompt input round-trip" \
  || { echo "TEST FAIL: prompt input round-trip did not produce expected response"; exit 1; }

# Spawn an xterm inside AwesomeWM and verify it appears in the context snapshot.
awesome-client 'require("awful").spawn("xterm")' \
  || { echo "TEST FAIL: could not spawn xterm"; exit 1; }

# Poll until xterm is registered as a client (up to 5 s)
XTERM_FOUND=0
for i in $(seq 1 10); do
  result=$(awesome-client '
    local ctx = require("vimado.ai.context")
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
# Directly inject an action envelope into _dispatch to test the confirm→execute
# flow without relying on LLM format compliance.
echo "--- Testing action dispatch (directly injected action envelope) ---"

# Show the widget first so prompt_confirm can establish a keygrab
awesome-client 'package.loaded["vimado.ai"]._chat:show()' \
  || { echo "TEST FAIL: could not show widget for dispatch test"; exit 1; }
sleep 0.5   # allow X keygrab to establish

# Inject action envelope directly — bypasses LLM, tests _dispatch + confirm flow
awesome-client '
  local vimado_ai = require("vimado.ai")
  local chat = vimado_ai._chat
  local envelope = {type="action", name="spawn", params={cmd="xterm -name vimado_ai_dispatch_test"}}
  -- cfg is not used by _dispatch for action type; hist_path uses /tmp for test isolation
  vimado_ai._dispatch(chat, {}, {}, "/tmp/vimado_ai_test_hist.json", envelope)
  return "PASS: _dispatch called"
' | grep -q "PASS" \
  || { echo "TEST FAIL: could not call _dispatch"; exit 1; }
sleep 0.5   # allow prompt_confirm to establish keygrab

# Assert _confirming == true
awesome-client '
  local chat = package.loaded["vimado.ai"]._chat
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

# Confirm the action by typing "y"
xdotool type --clearmodifiers "y"
xdotool key Return
sleep 3   # allow action to execute and xterm to start

DISPATCH_XTERM_FOUND=0
for i in $(seq 1 10); do
  result=$(awesome-client '
    for _, c in ipairs(client.get()) do
      if c.instance and c.instance:find("vimado_ai_dispatch_test") then
        return "PASS_DISPATCH"
      end
    end
    return "FAIL_DISPATCH"
  ' 2>/dev/null)
  if echo "$result" | grep -q "PASS_DISPATCH"; then
    DISPATCH_XTERM_FOUND=1
    break
  fi
  sleep 0.5
done

if [ "$DISPATCH_XTERM_FOUND" -eq 1 ]; then
  echo "TEST PASS: spawn action executed — xterm with instance vimado_ai_dispatch_test appeared"
else
  echo "TEST FAIL: spawn action not executed — xterm not found after 5 s"
  exit 1
fi

echo "All real-Ollama integration tests passed."
