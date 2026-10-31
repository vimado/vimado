# MCP: let an agent see and drive your vimado session

vimado can serve [MCP](https://modelcontextprotocol.io) tools to an agent such as Claude Code: list
windows, tags and screens, read vimado's state (theme, inks, layouts, wallpapers), focus, move and
retag windows, switch tags and layouts, open vimado's chrome, and change live config. Off by
default. Design and trade-offs: ADR 0004 on branch `docs/adr`.

## Setup

1. Install `socat` (the stdio bridge); `gtk3` too for screenshots (the `screen` tier).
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
| `act` | `focus_window`, `move_window`, `resize_window`, `move_to_tag`, `view_tag`, `set_layout`, `vimado_ui`, `vimado_notify`, `vimado_config_apply` | on |
| `screen` | `screenshot` (screen, wibar, sidebar or one window, PNG) | off: the screen can show secrets |
| `danger` | `kill_window`, `spawn` (an argv list, no shell) | off: data loss, arbitrary programs |

There is no eval tool in any tier. An unknown tier or tool name makes the config fail to load,
like any other bad key.

While an agent is connected the top bar shows an **agent** cell (manga: an inverted `⇄ agent`
chip; nahui: a blue dot and `Agent`; `×2` with two), so control of your session is never invisible.
It uses its own `agent` colour, never the ink, accent or vimado AI's colour, so it can't pass for
vimado's own chrome. A client that connects without finishing the MCP handshake (a health check)
doesn't count.

## Live config

`vimado_config_apply` takes the same keys as `config.lua` and runs them through the same validation,
but only keys that can change without a restart (`settings.LIVE`): `global_ink`, `tag_inks`,
`tags` (the whole list, same count and names; ink, layout and wallpaper may change),
`wallpaper_mode`, `wallpaper_images`, `wallpaper_sfx`, `titlebars_on_tiled`. Anything else
(theme, density, keys, `mcp` itself) is refused with "needs a restart". Changes live in memory
only: the agent can't write your `config.lua`, and a restart reverts them. `vimado_notify`
notifications are labelled `agent`, so they can't pass as vimado's own.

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
