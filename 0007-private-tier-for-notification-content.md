---
status: accepted
extends: [4]
---

# 7. A private tier for notification content

Date: 2026-11-07

## Status

Accepted. Extends 0004. Amended 2026-11-09: the tier also covers fields (#118, #119).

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

## Amendment: the tier covers fields, not only tools

Issue #118 audited every default-on tool. Draft PR #119 acts on it.

### Context

The Consequences above left window titles and the player's track in `read`. The audit found
this too wide: titles hold mail subjects, URLs and typed command lines; the track says what the
user plays; vimado AI's parse warnings in `vimado_log` quote up to 200 chars of the LLM reply, which
echoes the user's chat. All reach an agent under the default `mcp.allow = { "read", "act" }`.
`vimado_widget_tree` also paints titles (manga tasklist, nahui bar, titlebar path), so gating
`list_windows` alone leaks them.

### Decision

- **Same tier, wider scope.** `private` is "what other programs wrote for the user's eyes";
  titles and the track fit. A tier per kind of private text is YAGNI.
- **Granted as a tier only:** `policy.reveals_private(config.mcp)` is true only with `private`
  itself in `mcp.allow`, as resources ride on `read`. Naming `list_notifications` grants that
  tool, not the fields (least privilege).
- **Withhold and flag, don't drop.** `list_windows` omits `title` and sets `withheld: ["title"]`;
  widget-tree nodes and the player cell get `withheld: true`. Agents tell hidden from empty, and
  ids, classes and geometry stay for the act tools, whose window replies lose the title too.
- **Widgets opt in:** `rawset(w, "vimado_private", true)` on the text widgets; watchers take
  `private = true`. An allow-list of widgets that may show text would need every label marked.
- **`logring.scrub` cuts the vimado AI reply excerpt**, keeping the reason, as it does for
  naughty's no-screen warning. Stderr keeps the full text.
- **Accepted as low risk, documented in `docs/mcp.md` (findings 5-8):** error text in
  `vimado_log` and `vimado_widgets_state` (withholding it defeats `vimado_log`'s job of debugging
  vimado; a Lua error can `tostring` a title, an MPD host may appear), wallpaper paths in
  `vimado_state` (the user's own config; `vimado_config_apply` can set them anyway), and window
  class/instance, tags, rules, key descriptions (what the act tools need). No tool reads the
  clipboard, environment, command lines or file contents, so nothing else to withhold.

### Consequences

- The default `read` view loses titles. Agents that need them (window matching by title) must be
  granted `private` knowingly.
- A new widget that shows third-party text must be marked `vimado_private`; an unmarked one leaks
  silently. Marks are untested in a live bar except the titlebar's (#119, Not verified).
- The scrub matches two exact message shapes in `vimado/ai/ollama.lua`; rewording them leaks again
  until `AI_REPLY` is updated, the same coupling as the naughty scrub.
- #116's `session_state` (command stderr clipped to 300 chars) needs the same check when it
  rebases.
