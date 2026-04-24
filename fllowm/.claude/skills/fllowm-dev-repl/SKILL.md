---
name: fllowm-dev-repl
description: Use when make dev is running and you need to inspect or control the live AwesomeWM fllowm instance - for debugging, testing Lua expressions, checking state, triggering actions, or driving the prompt via xdotool in the running session
---

# fllowm Dev REPL via awesome-client + xdotool

## Overview

`make dev` launches AwesomeWM under xpra on display `:2000` with its own D-Bus session. `awesome-client` requires both `DISPLAY` and `DBUS_SESSION_BUS_ADDRESS` to reach it. xdotool sends X11 input events to drive the fllowm prompt interactively.

## Setup: One-Time Session Block

Paste this once per terminal session. It extracts the D-Bus address and defines all helper functions in the current shell:

```bash
AWESOME_PID=$(pgrep -x awesome)
export DBUS_ADDR=$(cat /proc/$AWESOME_PID/environ | tr '\0' '\n' | grep DBUS_SESSION_BUS_ADDRESS | cut -d= -f2-)
export FLLOWM_DISPLAY=:2000

fllowm_client() { DISPLAY=$FLLOWM_DISPLAY DBUS_SESSION_BUS_ADDRESS="$DBUS_ADDR" awesome-client "$1"; }
fllowm_show()   { fllowm_client 'package.loaded["fllowm"]._chat:show()'; sleep 0.15; }
fllowm_type()   { DISPLAY=$FLLOWM_DISPLAY xdotool type --clearmodifiers --delay 20 "$1"; }
fllowm_key()    { DISPLAY=$FLLOWM_DISPLAY xdotool key "$1"; }
fllowm_submit() { fllowm_show; fllowm_type "$1"; fllowm_key Return; }
fllowm_click()  { DISPLAY=$FLLOWM_DISPLAY xdotool mousemove "$1" "$2" click 1; }
```

### Function Reference

| Function | Args | Effect |
|---|---|---|
| `fllowm_client` | `'<lua>'` | Run Lua in live AwesomeWM via D-Bus |
| `fllowm_show` | - | Call `_chat:show()`, wait 150ms for keygrabber to activate |
| `fllowm_type` | `"text"` | Send keystrokes to the active prompt via xdotool |
| `fllowm_key` | `Key` | Send one X11 key (Return, Escape, ctrl+c, etc.) |
| `fllowm_submit` | `"text"` | show + type + Return in sequence |
| `fllowm_click` | `X Y` | Move mouse to screen coords on `FLLOWM_DISPLAY` and left-click |

## Sending Raw Lua Commands

```bash
fllowm_client '<lua code>'
```

`fllowm_client` returns `string "value"` for returned values. Exit code is non-zero on D-Bus errors.

## xdotool Cookbook

| Goal | Command |
|---|---|
| Show fllowm prompt | `fllowm_show` |
| Type and submit a query | `fllowm_submit "what clients are open?"` |
| Dismiss the prompt | `fllowm_key Escape` |
| Send a slash command | `fllowm_submit "/clear"` |
| Send a special key | `fllowm_key ctrl+c` |
| Click a widget at coords | `fllowm_click 100 50` |

### Automated Test Pattern

Submit a query and poll for an assistant response:

```bash
fllowm_submit "ping"
for i in $(seq 1 20); do
  result=$(fllowm_client '
    local msgs = package.loaded["fllowm"]._chat._messages
    local last = msgs[#msgs]
    return last and last.role == "assistant" and last.text:sub(1,80) or "waiting"
  ' 2>/dev/null)
  echo "$result" | grep -qv "waiting" && { echo "$result"; break; }
  sleep 0.5
done
```

## Key Entry Points

| Expression | What it accesses |
|---|---|
| `package.loaded["fllowm"]` | The loaded fllowm module (nil if not loaded) |
| `package.loaded["fllowm"]._chat` | The live chat widget instance |
| `package.loaded["fllowm"]._chat:show()` | Show the chat widget |
| `package.loaded["fllowm"]._chat:hide()` | Hide the chat widget |
| `package.loaded["fllowm"]._chat._messages` | Message list table |
| `require("fllowm.context").snapshot_state()` | Current WM context snapshot |
| `client.get()` | All open X clients |
| `require("awful").spawn("xterm")` | Spawn a process |
| `awesome.restart()` | Hot-reload AwesomeWM config |

## Inspecting Messages

```bash
fllowm_client '
  local msgs = package.loaded["fllowm"]._chat._messages
  local last = msgs[#msgs]
  if last then
    return last.role .. ": " .. tostring(last.text):sub(1, 120)
  else
    return "no messages"
  end
'
```

## Polling Pattern

For async operations (Ollama responses, spawned clients), poll with a loop:

```bash
for i in $(seq 1 10); do
  result=$(fllowm_client '
    -- check condition, return "PASS" or "FAIL"
  ' 2>/dev/null)
  echo "$result" | grep -q "PASS" && break
  sleep 0.5
done
```

## Common Mistakes

- **Forgetting to run the setup block**: functions are only available in the shell where you pasted the setup block.
- **Forgetting DBUS_SESSION_BUS_ADDRESS**: `awesome-client` fails with `ServiceUnknown` without it - the current shell's D-Bus session is different from xpra's.
- **Using `require` for loaded modules**: Prefer `package.loaded["fllowm"]` over `require("fllowm")` to get the already-initialized instance, not a fresh load.
- **No return value**: `fllowm_client` only prints what Lua `return`s. Side effects are silent unless you `return` a status string.
- **xdotool fires before keygrabber is ready**: if keystrokes are dropped, increase the `sleep 0.15` in `fllowm_show` or add `sleep 0.1` between `fllowm_show` and `fllowm_type` in your script.
- **`fllowm_type` on special chars**: xdotool `type` can mangle `!`, `?`, and quotes on some locales. Use `fllowm_key` with X11 key names for those (e.g., `fllowm_key question`).
- **Prompt already active**: calling `fllowm_show` when the prompt is already open starts a second `awful.prompt` keygrab. Call `fllowm_key Escape` first to reset, then `fllowm_show`.
