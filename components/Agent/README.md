# Agent

The wibar cell that shows an MCP agent (an outside program such as Claude Code, connected over vimado's socket) can see and drive the session. It sits in the bar's right section: `systray · agent · vimado AI pill · clock`.

The agent is neither vimado nor vimado AI. Its chrome never uses `accent` (vimado's own marks) or `ai` (vimado AI), so whatever the agent does can't pass for either. Its role is `agent` (blue, alias of `info`) with `agent-soft` behind text, and `danger` when a call is refused. When `mcp` is off, nothing is drawn.

## Shipped (PR #90, feat/mcp-control)

`vimado/wibar.lua` `agent_slot`. One state, shown while at least one socket connection is open (`server.agents() > 0`, signal `vimado::mcp_agents`). That counts connections, not initialized MCP sessions, so a bridge health check (`claude mcp list`) makes the chip blink. When `config.mcp` is false the slot is an empty layout.

- Markup here: `wm-agent-v1`. In awesome it's a `wibox.container.background`: bg `ink.current().color` (the per-tag ink, follows `ink.subscribe`), fg `launch-fg`.
- Label `skin.text(skin, "agent")`: nahui `Agent`, manga `agent (・_・)`. Font `mono_xs` (10px).
- At 96 dpi and normal density: 8px left and right padding, full bar height (26px nahui, 28px manga). Like every bar cell it scales with density: `pad(8)` is `density.px(8, palette.metrics.pad_scale)`, and `mono_xs` goes through `palette.scale_fonts`. No glyph, dot or tooltip.

**Findings (open, for the maintainer).** None of these is fixed in the shipped chip yet.
1. nahui: `launch-fg` is the amber accent, painted on an ANSI ink. The label is 1.0–1.8:1 on every ink but black, and 1.5:1 (midnight) / 1.3:1 (paper) on the default `global_ink = "red"`.
2. manga-kami: paper on the yellow, white, cyan, green and red inks is 3.1–4.2:1, under 4.5:1 for 10px text. The other manga themes hold 4.8:1 or more.
3. The chip wears the current ink, like the clock and the focused tag, so it reads as vimado's own chrome. That breaks the Bar's accent budget and `docs/mcp.md` (agent output must not pass as vimado's). The fix must also change `docs/mcp.md:44`, which says the chip is "in the current ink".
4. `(・_・)` is not in the kaomoji canon (`assets/Canon/kaomoji.md`).

The proposal below fixes 1–3. For 4, choose a canon kaomoji or add this one to the canon.

## Proposed (not built)

`wm-agent[data-state]` holds a `wm-agent-dot` (nahui) and a `wm-agent-chip` (manga: `wm-agent-glyph` `⇄` + `.label`). Emit both every time; the skin hides what it doesn't draw.

| state | when | nahui | manga |
|---|---|---|---|
| off | `mcp` unset | no element | no element |
| listening | socket up, no initialized session (bare connections such as health checks included) | 6px ring, 1px `fg-3`; no label | `⇄` in `tag-fg-empty`; no chip |
| connected | 1+ sessions that sent `notifications/initialized` (`protocol.lua` state `ready`; the server must emit it) | `agent` dot + `Agent` (`Agent ×2`) in `wibar-fg` | chip `⇄ agent` (`agent ×2`): `wibar-fg` ground, `wibar-bg` text, 3px `agent` rule on the left |
| acting | an act, screen or danger call; held 1.2s after the last | dot pulses (`wm-pulse` 1.4s; none under reduced motion); label = the verb | chip text = the verb; no animation |
| denied | a refused call (4s; hook: the `log("denied " .. name)` in `protocol.lua` `Session:call`), or the server failed to start (until restart; needs a new signal: `vimado/mcp/init.lua` only calls `print_warning` today) | `danger` dot + `Denied` / `MCP error` in `danger` | chip on `danger`, bold `wibar-fg` text `denied` / `mcp error` |

Verbs: `move`, `resize`, `focus`, `tag`, `view`, `layout`, `ui`, `notify`, `config`, `shot`, `kill`, `spawn` (nahui capitalises the first letter). Read calls don't change the state.

**Hover:** a `Tooltip` reading `2 agents · allow read, act · last: move_window 3s ago`. It shows tool names, never argument values.

**Sizes at 96 dpi (desktop density):** cell padding `wibar-pad` 8px (manga 6px), dot 6px, 5px gap, mono 10px. The manga chip is 18px high with 0 6px 0 9px padding and a 3px rule. The cell spans the bar height. These hold at normal density; scale every px with the mechanism on main: `pad()` / `density.px` today, `palette.px` if PR #89 lands first (whichever lands second adapts).

**Why the word carries the state in manga:** no hue reaches 3:1 on the manga bar (`agent` is 1.6–2.9:1, the same gap as the accent). So the hue is only a rule, and the inverted chip text is 13–21:1. In nahui the dot is the mark (`agent` 6.9:1 midnight, 4.5:1 paper) and the word stays `wibar-fg`. Known gap: the manga-kami denied chip is 4.2:1, the same kami pair as paper on accent, so its label is bold.

### Acknowledging calls, by tier

- **read** (`list_*`, `vimado_state`, `vimado_config_validate`): only the indicator.
- **act**: the indicator goes `acting`. A window the call moves, resizes, retags or focuses gets `is-agent` on its `Client` for 800ms (`agent` border). Focus still wins: the focused client keeps `border_focus`.
- **vimado_notify**: a `Notification` with the `agent` variant: `agent` border, `agent-soft` icon tile, meta ending `· agent`. Never `ai` or `is-urgent`.
- **danger** (`kill_window`, `spawn`): always a `Toast` `agent danger`, e.g. head `Agent` and line `Closed firefox (pid 4121).` (manga: `agent`, `` closed firefox. (´-﹏-`；) ``). Client class and title are set by other programs: clip and xml-escape them before they reach the screen, as `vimado_notify` does (`transport.clip` + `gears.string.xml_escape`).
- **denied**: a `Toast alert` (`Agent: kill_window was refused. It isn't in mcp.allow.`), and the indicator goes `denied`. Denials repeated within 10s merge into one toast with a count, so a looping agent can't flood the screen.

Keyhint, command palette and side bar show nothing for MCP. The bar indicator is the one place, and there is no MCP action a person runs by hand yet.

**Tokens:** `agent`, `agent-soft` (new), `danger`, `danger-soft`, `wibar-fg`, `wibar-bg`, `fg-3`, `tag-fg-empty`. After a change to `tokens.json`, regenerate `vimado/tokens.lua` with `make gen-tokens`.
