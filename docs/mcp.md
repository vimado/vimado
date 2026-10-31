# MCP: let an agent see and drive your vimado session

vimado can serve [MCP](https://modelcontextprotocol.io) tools to an agent such as Claude Code: list
windows, tags and screens, read vimado's state (theme, inks, layouts, wallpapers) and check config
changes. Off by default. Design and trade-offs: ADR 0004 on branch `docs/adr`.

## Setup

1. Install `socat` (the stdio bridge).
2. Enable it in `~/.config/vimado/config.lua` and restart awesome:
   ```lua
   return { mcp = true }
   ```
3. Register the bridge with your MCP client, e.g. Claude Code:
   ```sh
   claude mcp add vimado -- /path/to/vimado/bin/vimado-mcp
   ```

`bin/vimado-mcp` connects to the socket of `$DISPLAY` (or `-d :N` for a nested Xephyr session).
The socket is `$XDG_RUNTIME_DIR/vimado/mcp-<display>.sock`; awesome's stderr (your session log)
gets one line per call: `vimado: mcp: call list_windows` (tool and argument names, never values).

## What the agent may do

Tools come in tiers; `mcp.allow` lists tiers and/or single tool names:

```lua
mcp = { allow = { "read", "act" } }            -- what `mcp = true` means
mcp = { allow = { "read" } }                    -- look, don't touch
mcp = { allow = { "read", "act", "screen" } }   -- plus screenshots
```

| tier | tools | default |
|------|-------|---------|
| `read` | `list_windows`, `list_tags`, `list_screens`, `vimado_state`, `vimado_config_validate` | on |
| `act` | focus/move/resize windows, view tags, layouts, vimado UI, notifications, live config (in progress) | on |
| `screen` | `screenshot` (in progress) | off: the screen can show secrets |
| `danger` | `kill_window`, `spawn` (in progress) | off: data loss, arbitrary programs |

There is no eval tool in any tier. An unknown tier or tool name makes the config fail to load,
like any other bad key.

## Threat model

- **The agent** is what this guards against: a mistaken or prompt-injected agent can only use the
  allowed tools, with arguments checked against each tool's schema, and can't persist anything.
  Window titles, classes and notification text are set by other programs: results clip them and the
  server tells the agent to treat them as untrusted data.
- **Other users and the network** can't connect: the socket is `0600` in a `0700` directory, the
  peer's uid is checked, and there is no TCP listener.
- **Your own processes** are not kept out, and can't be: any X client of yours can already move
  windows, read keystrokes and grab the screen (xdotool, xinput, xwd).
- A client that stalls or floods can't freeze the WM: I/O is async, lines are capped at 1 MiB and
  at most 4 agents connect at once.

## Testing

`make test-integration-mcp` runs vimado in awesome under xvfb with a private D-Bus and runtime
dir, and drives the socket through `bin/vimado-mcp`.
