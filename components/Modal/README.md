# Modal

The vim-like modal layer from vivid: `mod+;` enters normal mode, and keys then act without a modifier until Escape. Everything on this card is proposed and tracked in #154.

**Provide** a `wm-mode[data-mode]` cell on the bar, right after `wm-bar-layout`. Inside it go a `.name` (the mode) and an optional `.pending` (keys typed so far: a count, a submap prefix). `data-mode` is one of `normal`, `visual`, `client`, `media` or `pointer`, and it sets `--wm-mode` to the matching `mode-*` token. When no mode is active there is no cell.

- **nahui:** the name in `fg-1`, mono 10px, sentence case (`Normal`), with a 2px `mode-*` rule under it. Pending keys are in `fg-3`.
- **manga:** an inverted 18px chip (`wibar-fg` ground, `wibar-bg` text) with a 3px `mode-*` rule on the left, lowercase (`normal`). This is the same construction as the Agent chip, because no hue reaches 3:1 on the manga bar.
- **Focused client:** while a mode holds, the focused client gets `data-mode` and its border takes `--wm-mode` instead of `client-border-focus`. That shows where the keys go.
- **Bar edge** (proposed, #516 V2): the focused screen's top bar also takes `data-mode`, and its edge takes `--wm-mode` (nahui the top-edge gradient, manga a 3px bottom rule; see Bar). The gutter does not.
- **Keyhint:** the strip shows the mode's keys, without `Mod` (see Keyhint).
- Mode colours sit outside the accent budget, the way `ai` and `agent` do. `mode-visual` is the marked-client violet on purpose: what visual mode picks gets that border.

## Modes

| mode | token | keys (abridged) | issue |
|---|---|---|---|
| normal | `mode-normal` | `hjkl` focus · counts (`3j`) · `gg` / `G` · `g<n>` tag · `dd` close · `t…` tag submap · `s…` screen submap · `/` palette · `o` launcher · `ZZ` leave · `ZQ` session | #157 |
| visual | `mode-visual` | `space` mark · `x` unmark · `p` / `P` move marked here · `y` copy to tag | #160 |
| client | `mode-client` | `hjkl` move or swap · `HJKL` resize · `f` float · `m` maximize · `o` on top | #161 |
| media | `mode-media` | `h` / `l` seek · `j` / `k` volume · `r` / `R` random / repeat · `space` play · `/` search | #165 |
| pointer | `mode-pointer` | `u i o / j k l / m , .` narrow the 3x3 grid · `space` click · `r` right-click | #166 |

**Pointer grid.** A `wm-pointer-grid` over the screen or a cell: 3x3, outlined in `mode-pointer`. Each cell's key sits on a `surface-4` pill with `fg-1` text and a 1px `mode-pointer` ring, so it reads over any window.

**Letter marks.** `m<a>` marks the focused client with a letter, and `'<a>` jumps to it. The letter shows as a `wm-task-mark` bubble on the task and in the nahui titlebar (see Client, #164).

**Tags are fixed slots.** vivid could delete, yank and create tags from normal mode. vimado drops that, because the tag index carries the ink.

**Contrast.** Each `mode-*` is a mark, so it needs 3:1 on `surface-0`. It meets that in every nahui theme: nahui-paper uses deepened values (3.1:1), forest light is 3.0–5.4:1 and forest 3.1–5.4:1. Text never takes a mode colour.

**Tokens:** `mode-normal`, `mode-visual`, `mode-client`, `mode-media`, `mode-pointer`, `task-mark`, `wibar-fg`, `wibar-bg`, `fg-1`, `fg-3`, `surface-4`.
