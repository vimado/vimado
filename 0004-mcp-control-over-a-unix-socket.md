---
status: accepted
---

# 4. MCP control of the live session over a Unix socket

Date: 2026-10-30

## Status

Accepted

## Context

Agents (Claude via MCP) should inspect and control the live vimado session: windows, tags, layouts,
vimado state (theme, inks, wallpaper), screenshots of the chrome. The maintainer's AwesomeCPWM
(MIT) already runs an MCP server inside awesome. What it taught:

- a stdio transport can't reach a live session: an MCP client spawns its server and owns its
  stdin, while awesome's stdin belongs to startx or the display manager;
- an HTTP transport opens the session to the network, so it stands or falls with its bind address and
  token check; a blocking read stalls the whole WM; and it needs luasocket, which vimado doesn't ship;
- a tool's `inputSchema` protects nothing unless the server enforces it, and a config tool must not
  write `beautiful`, rules or keys straight from JSON.

vimado already declines `awful.remote` (Lua eval over D-Bus) on least-privilege grounds.

## Decision

- Port AwesomeCPWM's pure core (dispatcher, registry, allowlist) into `vimado/mcp/`, credited; don't
  depend on it as a rock or submodule. Protocol state is per connection; arguments are checked
  against each tool's `inputSchema` before the handler runs.
- Transport: a per-display Unix socket `$XDG_RUNTIME_DIR/vimado/mcp-<display>.sock` (dir 0700,
  socket 0600, peer uid checked) served by Gio from lgi, which awesome already depends on; async
  reads on the GLib main loop. `bin/vimado-mcp` bridges it to stdio with socat for MCP clients. No
  TCP/HTTP transport.
- Off by default: `mcp = false`. `true` allows the tiers `read` and `act`; `mcp.allow` lists tiers
  and/or tool names. `screen` (screenshots can show secrets) and `danger` (`kill_window`,
  `spawn` with an argv list) are opt-in. No eval tool in any tier. The tool to tier map lives in
  the pure `vimado/mcp/policy.lua`, so an unknown name fails at config resolution.
- Config changes go through `vimado.settings` validation, only for keys that apply without a
  restart, in memory only: an agent can't persist anything or change theme, density or keys.
- vimado AI (Fennel, Ollama) stays separate: different contracts (typed JSON Schema + tiers vs
  untyped params + a generated prompt). Shared client/tag finders wait for a third user.
- Screenshots: `root.content()` doesn't exist in awesome 4.3; capture with
  `Gdk.pixbuf_get_from_window` on the root window, `c.content` for one client.

## Consequences

- No new Lua dependency and no network listener; a stalled client can't freeze the WM.
- What an agent may do is explicit in the user's config and checked before any handler runs.
- Same-uid processes are not kept out by the socket, but X11 already gives them more (xdotool,
  XInput, XGetImage). The boundary that matters is against the agent itself: tiers, no eval, no
  persistence, untrusted window titles flagged in the server instructions.
- socat becomes a runtime dependency of the bridge script.
- Upstream AwesomeCPWM fixes need porting by hand.
