---
status: accepted
extends: [5]
---

# 6. A watcher registry and a widget-tree adapter for chrome introspection

Date: 2026-11-01

## Status

Accepted. Extends 0005.

## Context

#91 asks for read tools that show what vimado's chrome holds in memory: the widget tree of a bar,
the state of each polling cell, the keymap and the client rules. The data lived nowhere an MCP
handler could reach:

- the sidebar cells (`awful.widget.watch`, `easy_async`) dropped their output, stderr and exit
  code in a closure;
- awesome 4.3 has no public way to get a wibox's `wibox.hierarchy`, a textbox's font or a
  container's colours, and declarative ids live only in the root's `by_id` map;
- `awful.titlebar(c, args)` on an existing bar re-applies its size, so a tool can't ask for one;
- `awful.key.hotkeys` doesn't say whether a binding is global or per client, and the app_tags
  rules route through closures.

## Decision

- **Watcher registry.** `vimado/widgets/watchers.lua` is pure and always on, not only with
  `config.mcp`: one record per live cell (command, interval, runs, last time, output, error),
  with text cut to 1 KiB. A cell calls `add` and then `report(stdout, stderr, reason, code)` from
  its callback, and removes itself on rebuild. `vimado_widgets_state` reads it. Future cells
  (battery #84, keyboard layout #82) use the same two calls.
- **Widget tree.** The pure `vimado/mcp/widgettree.lua` walks a duck-typed hierarchy (node cap,
  clipped text, ids inverted from `by_id` in preorder). The runtime adapter in
  `vimado/mcp/tools/chrome.lua` alone touches 4.3 privates: `_drawable._widget_hierarchy`,
  `_private.{layout,background,foreground,by_id}`. When a private is missing, the tool returns an
  error ("not drawn yet") rather than crash.
- **Titlebars** are kept by `vimado/titlebars.lua` in a weak map (client -> top/bottom drawable)
  when it builds them.
- **Keys and rules.** Scope comes from matching each `hotkeys` record against `root.keys()` and
  the rules' `properties.keys` (ignored modifiers stripped). vimado marks each routing rule with
  `vimado_app_tag`, which awful.rules ignores, so `list_rules` reads routing from the live rules and
  doesn't re-derive the class convention.

## Consequences

- An awesome upgrade can rename the privates. The adapter fails soft, and the integration test
  (`vimado_widget_tree` on wibar, sidebar and titlebar) catches the break.
- The registry costs a table write per poll even without MCP: negligible, and it lets an agent see
  runs from before it connected.
- The MCP integration run needs a 1280x800 xvfb screen: at 640x480 the aux bar has no sys cells.
- `policy_spec` keeps its `keys` name ban, with `list_keys` as the one exception. `send_keys`
  still needs its own review.
