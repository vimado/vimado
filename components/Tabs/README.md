# Tabs

A strip of tabs over an optional panel.

**Provide** `wm-tab` buttons (`data-tab` id; `is-active`, `is-disabled`; a `.x` to make one closable) inside `wm-tabs`, and `wm-tab-panel`s with matching `data-tab` in the same `[data-tabs]` scope. `compact` is the window tab strip; `dark` puts it on the bar colours.

- Active tab: `fg-1` with the 2px `accent` underline — the same mark as the focused task on the bar, in both skins.
- nahui: sentence case `ui` 12px on a hairline. manga: uppercase mono with dashed separators and a `paper-2` active tab.
- `Vimado.mount()` switches panels; without it the markup is static.
