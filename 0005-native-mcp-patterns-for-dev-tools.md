---
status: accepted
extends: [4]
---

# 5. Native MCP patterns for tools that develop vimado

Date: 2026-11-01

## Status

Accepted. Extends 0004.

## Context

Issue #91 proposes about 20 MCP tools that help an agent develop and maintain vimado, not only use
it: read vimado's log, inspect widgets, tokens and contrast, list keys and rules, and test
restart-only settings, screen sizes, rules and input in a throwaway session. Each tool would
otherwise rebuild the same plumbing, and the 0004 rules (a tier per tool, no eval, no config
write) were enforced by review only. What was missing:

- vimado's errors and warnings went to naughty and stderr; nothing in-process could read them;
- the design data (tokens, density x skin metrics) had no tool, and WCAG contrast lived inside one
  spec;
- no tier meant "only in a test session", and no way to tell a nested session from the real one;
- the protocol served tools only: no resources, no logging, no server-initiated messages, and a
  session never learnt that its connection had closed.

## Decision

- **Log ring.** A pure bounded ring (`vimado/mcp/logring.lua`, 500 lines, clipped text, levels
  debug/info/warning/error, subscribers) fed by `vimado/mcp/log.lua`: `awesome.startup_errors`,
  `debug::error`, a wrapper around `gears.debug.print_warning` (the original still runs) and the
  MCP audit lines. Installed early in `vimado.setup`, only with `config.mcp`. Read by `vimado_log`.
- **Pure data sources.** A tool's logic lives in a pure module with a busted spec, and the tool is a
  thin handler: `vimado/contrast.lua` (shared with the #69 token spec) behind `vimado_contrast`;
  `vimado.tokens` and `vimado.palette` behind `vimado_tokens`.
- **Dev tier, nested only.** `policy.TIERS.dev`, never in the defaults. `policy.allowed_set(allow,
  {nested})` drops dev tools unless awesome runs with `VIMADO_NESTED=1`, which `bin/test-xephyr.sh`
  and the integration harness set. The same `config.lua` serves the real and the nested sessions,
  so outside a nested session the tools are dropped with a warning, not refused at config load.
  The environment is a sufficient marker because the threat is the agent, and the agent can't
  set awesome's environment (no eval, no config write).
- **Async work** yields a `start(done)` function from the handler (the 0004 protocol). The first dev
  tool, `set_screen_size`, runs `xrandr -s` this way. Measured: Xvfb's and Xephyr's `xrandr --fb`
  can't move past the output's mode, but Xephyr's `xrandr -s` to a listed mode resizes the screen
  and its host window. So the dev integration test runs Xephyr on the xvfb display.
- **Resources** at fixed `vimado://` URIs (docs/mcp.md, docs/CUSTOMIZING.md, tokens JSON), never a
  client-chosen path. Served only when `mcp.allow` names the `read` tier itself.
- **Logging notifications.** Ring lines at or above the client's level (default `error`,
  `logging/setLevel`) go out as `notifications/message`, under the same gate as `vimado_log`. The
  server closes the session on disconnect, which unsubscribes it.
- **Rules as tests.** `spec/mcp/rules_spec.lua` scans every tool and resource source for eval
  (`load`, `loadstring`, `dofile`), shells (`os.execute`, `io.popen`, string spawns) and file
  writes. `policy_spec` keeps banning eval-like names.
- **Not built yet:** the widget-tree helper. It has one consumer (`vimado_widget_tree`), so it comes
  with that tool: a pure serializer over a hierarchy-like interface (widget, children, matrix,
  size) with a node cap and clipped text.

## Consequences

- Most remaining #91 tools are a small handler over one of these patterns plus a tier and a spec.
- The ring costs memory and a signal handler only when MCP is on. Wrapping `print_warning` touches
  a gears function, but the original still runs first.
- Server-pushed messages can queue on a client that stops reading. Notifications are lossy:
  dropped past 64 unsent lines, so a burst never closes a client that reads. A connection whose
  replies reach 256 unsent lines is closed before the closing is logged, since that log line is
  itself pushed to subscribers.
- The dev integration test needs `xorg-server-xephyr`, like `bin/test-xephyr.sh` already does.
- `VIMADO_NESTED=1` is a convention between the launchers and vimado: another launcher that sets it
  marks its session throwaway.
- The `policy_spec` name ban includes `keys`, so #91's `list_keys` will need that rule narrowed.
