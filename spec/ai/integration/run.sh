#!/usr/bin/env bash
# spec/ai/integration/run.sh
set -e

# Always re-exec under a private D-Bus session. Testing $DBUS_SESSION_BUS_ADDRESS is not
# enough: a desktop session exports it, so the test awesome would share the user's bus
# and awesome-client would talk to the wrong (or no) awesome.
[ -z "${VIMADO_TEST_BUS:-}" ] && VIMADO_TEST_BUS=1 exec dbus-run-session -- "$0" "$@"

MOCK_PORT=19999
AWESOME_CONF="$(pwd)/spec/ai/integration/rc_test.lua"

# Detect the Lua version awesome uses and build a complete Lua search path.
# $(pwd)/?.lua  — finds vimado AI in the project root (not installed)
# luarocks path — finds dkjson (and any other user-installed rocks)
# ;; at the end  — keeps awesome's own built-in search paths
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

# Preflight: xdotool is required for the prompt input test
command -v xdotool >/dev/null 2>&1 \
  || { echo "ERROR: xdotool not found — install it to run prompt input tests"; exit 1; }

# Preflight: xterm is required for the client context test
command -v xterm >/dev/null 2>&1 \
  || { echo "ERROR: xterm not found — install it to run the client context test"; exit 1; }

# Start mock Ollama
# MOCK_RESPONSE must be a valid vimado AI JSON envelope with at least a "type" field:
# mock_ollama.py places it verbatim into message.content, and ollama.parse_response()
# does a second json.decode on that field and checks the resulting "type" key.
MOCK_RESPONSE='{"type":"answer","text":"2 clients: Terminal, Firefox"}' \
  python3 spec/ai/integration/mock_ollama.py $MOCK_PORT &
MOCK_PID=$!
sleep 0.5

# Start AwesomeWM. $DISPLAY is already set by the outer xvfb-run in the Makefile.
AWESOME_LOG=$(mktemp)
"$AWESOME" --config "$AWESOME_CONF" 2>"$AWESOME_LOG" &
AWESOME_PID=$!

# Poll until awesome has finished loading the config and answers over D-Bus (up to 10 s).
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
  *PASS*) echo "TEST PASS: vimado AI loads in AwesomeWM" ;;
  *)
    echo "TEST FAIL: vimado AI did not load"
    echo "awesome-client: ${LOADED:-<no output>}"
    kill -0 "$AWESOME_PID" 2>/dev/null || echo "awesome exited early"
    echo "--- awesome stderr ---"; tail -n 30 "$AWESOME_LOG"
    exit 1
    ;;
esac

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
# Note: || only catches D-Bus transport failures; Lua runtime errors in :show()
# return exit 0 from awesome-client and are not caught here.
awesome-client 'package.loaded["vimado.ai"]._chat:show()' \
  || { echo "TEST FAIL: could not call _chat:show()"; exit 1; }
sleep 0.5   # allow X keygrab to establish

# Type a message and submit
xdotool type --clearmodifiers "hello vimado AI"
xdotool key Return

# Wait for async Ollama round-trip (mock server responds instantly; 1 s has ample margin)
sleep 1

# Verify the assistant response appears in the message list
awesome-client '
  -- _messages is a semi-private field; accessed here intentionally for test observability.
  local msgs = package.loaded["vimado.ai"]._chat._messages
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

# The palette's ask / ai row (#31) calls vimado.ai.ask: it opens a hidden chat
# and sends the text as if typed.
awesome-client 'local ai = package.loaded["vimado.ai"]; ai._chat:hide(); ai.ask("asked from the palette")' \
  || { echo "TEST FAIL: could not call vimado.ai.ask"; exit 1; }
sleep 1
awesome-client '
  local chat = package.loaded["vimado.ai"]._chat
  local msgs = chat._messages
  local q, last = msgs[#msgs - 1], msgs[#msgs]
  if chat._visible and q and q.role == "user" and q.text == "asked from the palette"
      and last and last.role == "assistant" and last.text:find("2 clients") then
    return "PASS: ask opened the chat and got a reply"
  end
  return "FAIL: visible=" .. tostring(chat._visible) .. " last=" .. (last and (last.role .. ": " .. tostring(last.text)) or "none")
' | grep -q "PASS" \
  && echo "TEST PASS: vimado.ai.ask opens the chat and round-trips" \
  || { echo "TEST FAIL: vimado.ai.ask did not open the chat or round-trip"; exit 1; }

# #383: the chat body and input row must get height in the laid-out wibox; a
# separator that fits to everything it is offered squeezed both to 0 px.
awesome-client '
  local chat = package.loaded["vimado.ai"]._chat
  local h = {}
  local function walk(n)
    local _, _, _, hh = n:get_matrix_to_device():transform_rectangle(0, 0, n:get_size())
    h[n:get_widget()] = hh
    for _, ch in ipairs(n:get_children()) do walk(ch) end
  end
  walk(chat._wibox._drawable._widget_hierarchy)
  local body, input = h[chat._chat_layout] or 0, h[chat._prompt_box] or 0
  if body >= 20 and input >= 12 then return "PASS" end
  return "FAIL: body=" .. body .. " input=" .. input
' | tee /dev/stderr | grep -q "PASS" \
  && echo "TEST PASS: chat body and input are laid out with height" \
  || { echo "TEST FAIL: chat body or input has no height (#383)"; exit 1; }

# Spawn an xterm inside AwesomeWM and verify it appears in the context snapshot.
# This confirms that live client state is included in the system prompt sent to Ollama.
# awful is not a global in awesome-client; require it explicitly.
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
# Restart mock Ollama with an action envelope so _dispatch is exercised.
echo "--- Testing action dispatch (spawn via LLM response) ---"

kill "$MOCK_PID" 2>/dev/null || true
sleep 0.5   # allow port to be released

MOCK_RESPONSE='{"type":"action","name":"spawn","params":{"cmd":"xterm -name vimado_ai_dispatch_test"}}' \
  python3 spec/ai/integration/mock_ollama.py $MOCK_PORT &
MOCK_PID=$!
sleep 0.5   # wait for server to be ready (same as initial startup wait)

# Ensure widget is visible and prompt is running
awesome-client 'package.loaded["vimado.ai"]._chat:show()' \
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
sleep 2   # allow action to execute and xterm to start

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

echo "All integration tests passed."
