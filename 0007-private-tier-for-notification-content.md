# 7. A private tier for notification content

Date: 2026-11-07

## Status

Accepted. Extends 0004.

## Context

`list_notifications` (#115) landed in the default-on `read` tier. It returns the last 50
notifications, closed ones included, and those can hold chat messages, login codes and mail
previews. `mcp = true` would hand all of that to any connected agent. Unlike the rest of `read`,
this is content other programs wrote for the user to read, not the state of the session.

0004 already keeps one such source opt-in: `screen`, because screenshots can show secrets. Every
tool needs a tier (`vimado/mcp/registry.lua`).

## Decision

- **New tier `private`, outside `DEFAULT_ALLOW`,** holding `list_notifications`. Opt in with the
  tier or the tool's name.
- **Not `screen`:** that would also grant screenshots and imply gtk3 (least privilege).
- **Not an exception inside `read`:** the tier would stop meaning what it says, and resources ride
  on it.
- **No grant, no recording:** `notifylog.install(allow)` hooks naughty only if the tool is allowed,
  so bodies don't sit in memory when no tool may serve them.
- **`vimado_log` scrubs naughty's no-screen warning,** which quotes the title and text; otherwise a
  default-on tool could serve what `private` withholds.

## Consequences

- `read` no longer means "everything an agent can look at": a new tool that returns third-party
  content for the user's eyes goes in `private`.
- `daemon` (who owns the notification bus) goes default-off with the tool that carries it. A
  non-vimado owner still reaches `vimado_log` as a warning, unless `warn_notify_owner = false`.
- The scrub matches awesome 4.3's exact message: a newer awesome that rewords it would leak again
  until the prefix is updated.
- `read` still shows window titles, the player's track and error text, which can be sensitive too.
  They are documented in `docs/mcp.md`, not moved: `read` is little use without titles.
