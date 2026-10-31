# Agent

The wibar cell that shows an MCP agent (an outside program such as Claude Code, connected over vimado's socket) can see and drive the session. It sits in the bar's right section: `systray · agent · vimado AI pill · clock`.

The agent is neither vimado nor vimado AI. Its chrome never uses `accent` (vimado's own marks) or `ai` (vimado AI), so whatever the agent does can't pass for either. Its role is `agent` (blue, alias of `info`) with `agent-soft` behind text, and `danger` when a call is refused. When `mcp` is off, nothing is drawn.

`wm-agent[data-state]` holds a `wm-agent-dot` (nahui) and a `wm-agent-chip` (manga: `wm-agent-glyph` `⇄` + `.label`). Emit both every time; the skin hides what it doesn't draw.

## States

| state | status | when | nahui | manga |
|---|---|---|---|---|
| off | shipped | `mcp` unset | no element (empty slot) | no element (empty slot) |
| connected | **shipped** (PR #90, main 15c3bd0) | 1+ sessions that sent `notifications/initialized` | `agent` dot + `Agent` (`Agent ×2`) in `wibar-fg` | chip `⇄ agent` (`agent ×2`): `wibar-fg` ground, `wibar-bg` text, 3px `agent` rule on the left |
| listening | proposed | socket up, no initialized session (bare connections such as health checks included) | 6px ring, 1px `fg-3`; no label | `⇄` in `tag-fg-empty`; no chip |
| acting | proposed | an act, screen or danger call; held 1.2s after the last | dot pulses (`wm-pulse` 1.4s; none under reduced motion); label = the verb | chip text = the verb; no animation |
| denied | proposed | a refused call (4s; hook: the `log("denied " .. name)` in `protocol.lua` `Session:call`), or the server failed to start (until restart; needs a new signal: `vimado/mcp/init.lua` only calls `print_warning` today) | `danger` dot + `Denied` / `MCP error` in `danger` | chip on `danger`, bold `wibar-fg` text `denied` / `mcp error` |

The proposed states, the tooltip, the acknowledgements below and the server hooks they need are tracked in #93.

Verbs: `move`, `resize`, `focus`, `tag`, `view`, `layout`, `ui`, `notify`, `config`, `shot`, `kill`, `spawn` (nahui capitalises the first letter). Read calls don't change the state.

**Hover** (proposed): a `Tooltip` reading `2 agents · allow read, act · last: move_window 3s ago`. It shows tool names, never argument values.

## Shipped (PR #90, merged into main as 15c3bd0)

`vimado/wibar.lua` `agent_slot` builds the `connected` state. When `config.mcp` is false the slot is an empty layout.

- **Count:** `server.agents()`, which counts only sessions that sent `notifications/initialized` (`protocol.lua` calls `on_ready`), announced by the signal `vimado::mcp_agents`. A health check that connects and leaves doesn't count. 2 or more agents add a ` ×N` suffix.
- **Label:** `skin.text(skin, "agent")`, nahui `Agent`, manga `agent` (manga prefixes `⇄ `). Font `mono_xs` (10px), coloured with a Pango span.
- **nahui:** a 6px `role.agent` dot drawn with cairo, a 5px gap, then the label in `wibar-fg`. Cell padding `pad(8)`.
- **manga:** an 18px-high chip on `wibar-fg` with the label in `wibar-bg`: a 3px `role.agent` rule, then the label with 6px left and 6px right margins, so the text starts 9px from the chip edge (PR #92, main 40c4b47; 15c3bd0 had a 9px margin after the rule, 12px in all). Cell padding `pad(6)`. The chip is centred vertically with `wibox.container.place`.
- **Scaling:** chip, dot, rule and gap sizes use `chrome_px` (`density.px` with `chrome_scale`); cell padding uses `pad()` (`density.px` with `pad_scale`). The px values above hold at normal density, 96 dpi.
- **Tokens:** `agent`, `wibar-fg`, `wibar-bg`, read from `vimado/tokens.lua` generated from `docs/vimado-design` bb93584.

**Earlier findings, resolved in PR #90:** the chip no longer wears the current ink (nahui label contrast, manga-kami contrast, accent budget), and the off-canon kaomoji is gone. `docs/mcp.md` describes the agent cell to match.

**Resolved, code side: manga label inset.** 15c3bd0 put a 9px margin after the 3px rule (text 12px in); PR #92 (main 40c4b47) cuts it to 6px, so the text starts 9px from the chip edge as on this card. On a manga-kami capture the first ink of `⇄` is at 11px: the 9px inset plus about 2px of glyph side bearing.

## Sizes (96 dpi, normal density)

Cell padding 8px (nahui) / 6px (manga), dot 6px, 5px gap, mono 10px. The manga chip is 18px high: a 3px rule inside a 9px left inset (rule + 6px), and 6px on the right. The cell spans the bar height. Scale every px with the mechanism on main: `chrome_px` / `pad()` today, `palette.px` if PR #89 lands first (whichever lands second adapts).

**Why the word carries the state in manga:** no hue reaches 3:1 on the manga bar (`agent` is 1.6–2.9:1, the same gap as the accent). So the hue is only a rule, and the inverted chip text is 13–21:1. In nahui the dot is the mark (`agent` 6.9:1 midnight, 4.5:1 paper) and the word stays `wibar-fg`. Known gap (proposed denied state): the manga-kami denied chip is 4.2:1, the same kami pair as paper on accent, so its label is bold.

## Acknowledging calls, by tier (proposed)

- **read** (`list_*`, `vimado_state`, `vimado_config_validate`): only the indicator.
- **act**: the indicator goes `acting`. A window the call moves, resizes, retags or focuses gets `is-agent` on its `Client` for 800ms (`agent` border). Focus still wins: the focused client keeps `border_focus`.
- **vimado_notify**: a `Notification` with the `agent` variant: `agent` border, `agent-soft` icon tile, meta ending `· agent`. Never `ai` or `is-urgent`.
- **danger** (`kill_window`, `spawn`): always a `Toast` `agent danger`, e.g. head `Agent` and line `Closed firefox (pid 4121).` (manga: `agent`, `` closed firefox. (´-﹏-`；) ``). Client class and title are set by other programs: clip and xml-escape them before they reach the screen, as `vimado_notify` does (`transport.clip` + `gears.string.xml_escape`).
- **denied**: a `Toast alert` (`Agent: kill_window was refused. It isn't in mcp.allow.`), and the indicator goes `denied`. Denials repeated within 10s merge into one toast with a count, so a looping agent can't flood the screen.

Keyhint, command palette and side bar show nothing for MCP. The bar indicator is the one place, and there is no MCP action a person runs by hand yet.

**Tokens:** `agent`, `agent-soft`, `danger`, `danger-soft`, `wibar-fg`, `wibar-bg`, `fg-3`, `tag-fg-empty`. After a change to `tokens.json`, regenerate `vimado/tokens.lua` with `make gen-tokens`.
