# PromptBar

The launcher with vimado AI results mixed in: app matches and AI actions in one list.

**A concept, not built.** The WM's launcher (`vimado/launcher.lua`, the palette's apps section) has no AI rows, and vimado AI asks through its own `awful.prompt` widget. Keep this card as the direction; don't treat it as a spec of what ships (ADR 0017).

**Provide** the `Launcher` markup, marking AI results with `ai-row` and a `wm-ai-badge`.

- An active AI row takes `ai-surface` with an `ai` left rule instead of the launcher's accent fill.
- Prefixing the query with `/` or `ask ` routes it to vimado.
