#!/usr/bin/env bash
# spec/ai/integration/run_prompt.sh
# Integration tests for the simple prompt widget (widget.type = "simple").
# Verifies: vimado AI loads, _chat is a prompt_widget instance, and the
# registered keybinding (Super+g) activates the prompt.
set -e

# Always re-exec under a private D-Bus session (an inherited desktop bus would be shared).
[ -z "${VIMADO_TEST_BUS:-}" ] && VIMADO_TEST_BUS=1 exec dbus-run-session -- "$0" "$@"

MOCK_PORT=19999
AWESOME_CONF="$(pwd)/spec/ai/integration/rc_test_prompt.lua"

# Build Lua search path the same way the main integration tests do.
AWESOME=${AWESOME:-awesome}   # the build under test, e.g. one on LuaJIT
# the first Lua x.y it names: "Compiled against Lua 5.1.4 (running with LuaJIT 2.1...)" loads 5.1 rocks
LUA_VER=$("$AWESOME" --version 2>&1 | grep -oP -m 1 'Compiled against Lua \K[0-9]+\.[0-9]+') || true
LR_PATH=$(luarocks --lua-version "${LUA_VER:-5.3}" path --lr-path 2>/dev/null) || true
export LUA_PATH="$(pwd)/?.lua;$(pwd)/?/init.lua;${LR_PATH};;"

cleanup() {
  kill "$MOCK_PID" 2>/dev/null || true
  kill "$AWESOME_PID" 2>/dev/null || true
  rm -f "${AWESOME_LOG:-}"
}
trap cleanup EXIT

# Preflight: xdotool is required to simulate the keypress
command -v xdotool >/dev/null 2>&1 \
  || { echo "ERROR: xdotool not found — install it to run prompt widget tests"; exit 1; }

# Start mock Ollama (needed so setup() doesn't error on first request)
MOCK_RESPONSE='{"type":"answer","text":"hello from vimado AI"}' \
  python3 spec/ai/integration/mock_ollama.py $MOCK_PORT &
MOCK_PID=$!
sleep 0.5

# Start AwesomeWM with the simple-widget config
AWESOME_LOG=$(mktemp)
"$AWESOME" --config "$AWESOME_CONF" 2>"$AWESOME_LOG" &
AWESOME_PID=$!

# ── TEST 1: vimado AI loads ──────────────────────────────────────────────────────
# Poll until awesome answers over D-Bus (up to 10 s).
LOADED=""
for _ in $(seq 1 20); do
  kill -0 "$AWESOME_PID" 2>/dev/null || break   # awesome died: stop waiting
  LOADED=$(awesome-client '
    if package.loaded["vimado.ai"] then
      return "PASS: vimado AI loaded"
    else
      return "FAIL: vimado AI not loaded"
    end
  ' 2>&1) || true
  case "$LOADED" in *PASS*) break ;; esac
  sleep 0.5
done
case "$LOADED" in
  *PASS*) echo "TEST PASS: vimado AI loads with widget.type=simple" ;;
  *)
    echo "TEST FAIL: vimado AI did not load"
    echo "awesome-client: ${LOADED:-<no output>}"
    kill -0 "$AWESOME_PID" 2>/dev/null || echo "awesome exited early"
    echo "--- awesome stderr ---"; tail -n 30 "$AWESOME_LOG"
    exit 1
    ;;
esac

# ── TEST 2: _chat is a prompt_widget instance ─────────────────────────────────
# prompt_widget instances have a _prompting field; full widget instances do not.
awesome-client '
  local chat = package.loaded["vimado.ai"]._chat
  if chat and chat._prompting ~= nil then
    return "PASS: prompt_widget instance"
  else
    return "FAIL: not a prompt_widget instance"
  end
' | grep -q "PASS" \
  && echo "TEST PASS: _chat is a prompt_widget instance" \
  || { echo "TEST FAIL: _chat is not a prompt_widget instance"; exit 1; }

# ── TEST 3: prompt is inactive before any keypress ────────────────────────────
awesome-client '
  local chat = package.loaded["vimado.ai"]._chat
  if not chat._prompting then
    return "PASS: not prompting yet"
  else
    return "FAIL: already prompting before keypress"
  end
' | grep -q "PASS" \
  && echo "TEST PASS: prompt inactive before keypress" \
  || { echo "TEST FAIL: prompt was already active before keypress"; exit 1; }

# ── TEST 4: Super+g keypress activates the prompt ───────────────────────────
# Simulate the Mod4+g keybinding at the root window so AwesomeWM handles it.
xdotool key --clearmodifiers super+g
sleep 0.5   # allow awful.prompt.run to start and set _prompting = true

awesome-client '
  local chat = package.loaded["vimado.ai"]._chat
  if chat._prompting then
    return "PASS: prompting after keypress"
  else
    return "FAIL: not prompting after keypress"
  end
' | grep -q "PASS" \
  && echo "TEST PASS: Super+g keypress activates the prompt widget" \
  || { echo "TEST FAIL: Super+g did not activate the prompt widget"; exit 1; }

# ── TEST 5: type a message and submit — prompt restarts immediately ───────────
# The prompt is still active from TEST 4. Type and submit a message.
xdotool type --clearmodifiers "hello vimado AI"
xdotool key Return

# exe_callback sets _prompting = false then calls _start_prompt() synchronously,
# so _prompting should be true again before awesome-client even returns.
sleep 0.3

awesome-client '
  local chat = package.loaded["vimado.ai"]._chat
  if chat._prompting then
    return "PASS: prompt restarted after submit"
  else
    return "FAIL: prompt did not restart after submit"
  end
' | grep -q "PASS" \
  && echo "TEST PASS: prompt restarts after user input submitted" \
  || { echo "TEST FAIL: prompt did not restart after submit"; exit 1; }

# ── TEST 6: Ollama round-trip — assistant reply saved to history ──────────────
# Wait for the async Ollama call to complete (mock responds instantly; 1 s is ample).
sleep 1

awesome-client '
  local history = require("vimado.ai.history")
  local hist = history.load(history.default_path())
  local last = hist[#hist]
  if last and last.role == "assistant" and last.content:find("hello from vimado AI") then
    return "PASS: assistant reply in history"
  else
    local got = last and (last.role .. ": " .. tostring(last.content)) or "no entries"
    return "FAIL: expected assistant reply, got: " .. got
  end
' | grep -q "PASS" \
  && echo "TEST PASS: prompt input round-trip — assistant reply saved to history" \
  || { echo "TEST FAIL: prompt input round-trip did not produce expected history entry"; exit 1; }

echo "All prompt widget integration tests passed."
