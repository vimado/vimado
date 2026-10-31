# Toast

A small transient notice; `wm-toast-stack` columns them (`pinned` fixes the stack bottom-right of its container).

**Provide** a `wm-strip` head (title + dismiss `.x`) and a `wm-toast-body` with a mood slot (manga kaomoji, nahui glyph) and the line. `alert` is for failures only.

- For persistent, actionable messages use `Notification` instead.

**Agent variants** (proposed): `agent` (an `agent` border on an `agent-soft` head) confirms what an MCP agent did, and `agent danger` (a `danger` border on a `danger-soft` head) is always shown for the danger tier (`kill_window`, `spawn`). A refused agent call uses `alert`. See Agent.
