> One window manager, two skins. **nahui** is dense, calm and amber on near-black; **manga** is ink on newsprint with halftone, hard shadows and one drop of ANSI colour. They share one shell model, one keymap and one token contract. Only the skin changes.

**Name.** vimado: vi + 窓 *mado*, "window". This is the design system of **vimado**, a vim-like AwesomeWM shell, whose config lives in `~/.config/vimado/`. `#N` refers to vimado's private tracker, not to a GitHub issue.

**Sources.** Four designs feed it. The two design systems (nahui, manga (t)ui) supply tokens and components. The two WM designs built on them — the **fllowm awesomewm shell** (nahui) and the **manga shell** (manga (t)ui) — supply the shell ("fllowm shell" below is that source design's own title, kept as written): bar, side wibar, titlebars, key hints. Where a WM design and its design system disagree about the shell, the WM design wins. A fifth, older source, **vivid** (the author's earlier MoonScript AwesomeWM config), contributes the vim-like modal layer (Modal) and its vital palette (`nahui-vivid`). Its code is rewritten in Lua, not reused (vimado ADR 0011, #154).

## How the system is built

Three layers, top to bottom:

1. **The WM contract.** The shell vocabulary is the same in both skins: bar, taglist, tasklist, tray, clock, clients, titlebar controls, layouts, launcher, notifications. Its colour tokens are named for awesomewm `beautiful.*` keys (`wibar-bg` → `bg_normal`, `client-border-focus` → `border_focus`, `tag-bg-focus` → `taglist_bg_focus`), so a `theme.lua` per skin is a straight copy.
2. **Themes = skin × mode.** `tokens.json` has twelve themes: `nahui-midnight` (default), `nahui-paper`, `nahui-vivid`, `nahui-vivid-light`, `nahui-aero`, `nahui-vaporwave`, and manga (t)ui's six — `manga-kami`, `manga-yoru`, `manga-yami`, `manga-kuro`, `manga-shiro` and `manga-sakura`. Every colour and shadow token has a value in each. The manga values are generated from manga (t)ui's `tokens.json` by `tools/sync_manga.py` (see Upstream sync), so a new manga theme is one more column, not a redesign. Raw skin tokens (nahui's `s-*`, `r-*`, `wibar-h`; manga's `space-*`, `panel-bw`, `manga-bar-h`) keep their source names.
3. **The `--wm-*` layer** (`components/bundle.css`). This maps the active skin's raw tokens onto one set of semantic variables (`--wm-bar-h`, `--wm-client-bw`, `--wm-font-chrome`, `--wm-ctl-close` …). Components read only `--wm-*` and the shared colour names. They never test which skin is active.

Set the skin with `data-theme` on `<html>`. Any element can also carry its own `data-theme`, and the nearest one wins. That lets you put a manga panel inside a nahui page, or show all twelve themes on one review sheet.

```html
<html data-theme="manga-kami">
  <div class="wm-root wm-desktop" data-ink="red">
    <nav class="wm-bar">…</nav>            <!-- top wibar, both skins -->
    <aside class="wm-auxbar">…</aside>     <!-- optional side wibar (mod+b) -->
    <div class="wm-stage"><div class="wm-tile" data-layout="tile">…</div></div>
  </div>
</html>
```

To adopt it, load `tokens.css`, then `components/bundle.css`, and copy `fonts/`. Everything renders without JavaScript. The optional `components/bundle.js` (vanilla, no framework, no network) adds behaviour: tab switching, accordion toggles, split-pane drag, and select popovers and chip removal. Call `Vimado.mount(root)` once to wire them.

## Upstream sync

manga (t)ui is the upstream for the manga skin; vimado consumes it and never forks it. `tools/manga-sync.json` declares how each derived `manga-*` value comes from an upstream token:

- an alias (`"fg-1": "ink"`, 70 tokens),
- an 18% wash (`{"wash": "ansi-red", "alpha": 0.18}`, the `*-soft` fills),
- an ink↔paper mix (`{"mix": ["paper", "ink"], "toward": 0.45}`, the dim bar text),
- an exception (`grain` is transparent in shiro).

Shadows are templates (`"2px 2px 0 {ink}"`). Font families, `ts-*` type styles and same-named spacing, size and border tokens are copied as they are.

```sh
python3 tools/sync_manga.py --check ../manga-tui/tokens.json tokens.json   # CI gate: exit 1 on drift, 2 on error
python3 tools/sync_manga.py ../manga-tui/tokens.json tokens.json           # regenerate
```

- **Never hand-edit a value the map derives.** Change the upstream token or the rule, then regenerate. Tokens with no rule are vimado's own (their manga values are vimado aliases like `{fg-1}`), and those you edit here.
- **A new upstream theme** becomes a `manga-<id>` column automatically. A theme removed upstream stops the script; removing it from vimado is a deliberate edit.
- **New generic UI goes upstream.** Build it in manga (t)ui, then add the nahui side here. WM-only pieces (Bar, Client, Layouts, the WM half of Kitty) stay in vimado. Never author the same component in both places.
- **Components have an owner.** `tools/manga-components.json` names each card's `owner` (`manga`: manga (t)ui owns the spec and vimado draws its manga side to match; `split`: each owns a half, like Kitty; `vimado`: WM-only) and the upstream cards it follows. A card whose manga side follows manga (t)ui says so in its first lines; change the upstream card first, then port it here. The repo's `make check-design` fails when a card is missing from the map, an upstream card is neither followed nor listed as not ported, a vimado card shares an upstream card's name without a note, or this README's `[m]` tags disagree with the map.

## Rules for building with it

- **Write markup once.** Never fork a component per skin. If a skin needs to draw something different in the same place, add a `--wm-*` variable to both skin blocks. If it needs to draw something extra, use a slot.
- **Slots.** `.wm-only-nahui` and `.wm-only-manga` hold skin-specific content. A glyph slot `.wm-glyph` holds both a nahui line SVG and a manga ASCII glyph. Titlebars always emit every slot — focus dot, centred title, `Mod+N` key and all five controls — and each skin shows its own subset: nahui shows dot · title · key and no buttons; the manga shell shows title · `– □ ×`. The property glyphs sit on the left of a client's head; an opt-in foot carries class · layout · glyphs instead (see Client, PropGlyphs).
- **Never use ancestor skin selectors** (`[data-theme^="manga"] .x`). They break nesting. Use a variable.
- **Colour by role, not by hue.** Use `accent`, `primary`, `danger`, `client-border-focus`, `tag-bg-focus` and so on. Hex values and `ansi-*` belong only in terminal content and `data-ink` scopes.
- **One accent per surface** in both skins. On the bar, accent appears only in the launch cell, the focused tag, the task rule and the clock day.
- **`primary` ≠ `accent`.** In nahui, primary is amber. In manga, primary is solid `ink`, and the accent is reserved for danger and focus.
- **Re-ink a scope** with `data-ink="cyan"` (or `red`, `green`, `yellow`, `blue`, `magenta`). This works in both skins.

## Components

Every family from both source systems is here as of manga (t)ui v5.2, drawn from one markup tree (v5.3's Songbook is not ported: see below the shell table). The source of each is in brackets: m = manga (t)ui, n = nahui (its components or its desktop_shell apps), vimado = vimado's own. `tools/manga-components.json` is the same table for machines: who owns each card and which upstream cards it follows.

| Group | Components |
|---|---|
| Shell | Bar [manga shell wibar, fllowm shell wibar + densities + AI pill] · Gutter side wibar, the minimap (was AuxBar) + Portrait bottom bar [manga shell] · Wallpaper modes, wall SFX, print marks [manga shell, fllowm shell] · Palette `mod+p` [manga shell] · Session power dialog [manga shell] · Keyhint [fllowm shell] · Modal modes, mode chip, pointer grid [vivid] · Client [manga shell window, fllowm shell client] · Titlebar standalone [m] · Layouts [m Tile] · Desktop [m Shell] · Launcher palette apps list [n launcher, m `>` prompt] · LayoutSwitcher [n] · Notification + AI variant [n] · Menu [m, n] · OSD volume / brightness [vimado] · Keyboard on-screen keyboard, vimado row [vimado] · Agent MCP agent cell [vimado] · PropGlyphs client property glyphs [vimado] · Tasklist centred tasks, `+n` overflow [vimado] BarTabs window tabs, the focused one an inlaid titlebar (#701) [vimado] · Insets GUI clients as insets in a terminal page, a tone mat (#712) [vimado] · Layers floating clients lifted, sticky ones pinned (#733) [vimado] · BarSpace bar & gutter space: gutter items, bar minimap, crowded line (#764) [vimado] · FullGutter full-height gutter, the launcher in the corner, compact layout cell (#789) [vimado] · Widgets folded monitors, stacked now playing [vimado] · Zen shell hidden, slim title strips [vimado] |
| Layout | Sidebar [m, n Files/Settings] · SplitPane [m] · Tabs + window tabs [m] · Toolbar [m, n Files] · Statusbar [m] · Breadcrumb [m, n] · Panel [m] · Koma [m] · Card + stat/action/media [m] |
| Data | Table [m, n Files list] · Tree [m] · List [m List + n ListRow] · Accordion [m] · Progress + Meter [m, n meters] · EmptyState [m, n] · Pagination [m] · TuiBlock + terminal roles [m, n Terminal] · Kitty terminal theme [m palette + vimado WM half] |
| Form | Input [m, n] · Field + FieldRow + error [m] · Select / combo / multi [m] · Slider [m] · Segmented [n] · Settings rows + skin and ink pickers [n] · Toggle + Checkbox + Radio [m, n] |
| Core | Button + group, sizes, disabled [m, n] · Badge + count badge [n, m] · Chip + tag chips + AI badge [m, n] · Avatar [m, n] · Kbd [m, n] · Tooltip [m] · Note [m] |
| Overlay | Dialog + stage, alert/confirm/success/spike [m] · Toast + stack [m] · Bubble [m, n chat] · Caption [m] |
| vimado AI | AIChat (chat widget, thinking state, stream cursor, auto-tag strip) [n] · PromptBar (launcher with AI rows; a concept, not built) [n] |
| Brand / skin | Splash [m MangaCover, n BrandVoice] · Logo [m, n] · Icons [n + ASCII map] · Decorations: screentone, speed lines, SFX, kaomoji [m] · Skins theme review sheet [vimado] |
| Book | BookPage + spread, ribbon · BookProse (epigraph, quote, ruby, listing, break) · Footnote · Annotations (highlights, selection menu, reader notes) · Reader (bar, stage, scrubber) · Toc · ReaderSettings · Library [m, n] (vimado drew it first; manga (t)ui v5.2 adopted it and now owns the manga side) |

Where only one source had a component, the other skin's side is built from that skin's existing tokens and patterns (for example, manga's Table in nahui uses the Files list's header and rows). These additions are named in each component's guidelines.

**Density.** `data-density="touch"` or `"tv"` resizes the bar, gaps and client borders for coarse pointers and 10-ft screens, in both skins (nahui's wibar tiers).

## E-book

The Book group is a reading app's surfaces: pages, prose, notes, highlights, contents, type settings and a shelf. It works in all twelve themes.

- **Per skin, like the rest of the kit.** The `--wm-book-*`, `--wm-hl-*`, `--wm-rbar-*`, `--wm-scrub-*`, `--wm-toc-*` and `--wm-cover-*` variables sit in a nahui block and a manga block, and their colours are roles. midnight, yoru, yami, kuro, shiro and sakura get a dark or tinted page with no extra rules. nahui-paper and manga-kami are the reference pages the values were tuned on.
- **A reader can pin its own page**, like an e-reader's page colour: `data-theme` on `.wm-reader`, `.wm-book` or `.wm-shelf` nests inside any desktop theme. ReaderSettings' page picker offers the active skin's modes.
- **Book text is the author's.** Only chrome strings (kicker, labels, reader bar) switch per skin; the prose is never run through a string table.
- **Accent budget.** nahui spends its one accent per page on the chapter kicker's rule, the ribbon and the scrubber. Footnote references and highlights never use it. manga keeps the accent for focus and the scrubber's thumb; everything else is ink.
- Measured (WCAG 2.x) on the reference pages: body text 16.7:1 (paper) and 15.3:1 (kami); running heads 7.4:1 and 6.2:1; text on a yellow highlight 14.5:1 and 10.8:1. The other themes inherit their own `fg-*` pairs, which already hold 4.5:1 for body and meta text.

**vimado AI** always paints in `ai`: nahui violet, manga magenta ink. It never uses the system accent, so an AI suggestion can't be mistaken for a system alert. AI replies state what changed: the window, the tag number, the layout.

**MCP agents** (outside programs driving the session over vimado's socket) paint in `agent`, an alias of `info`. They never use `accent` or `ai`, so agent activity can't pass for vimado or vimado AI. Reads stay silent; changes, danger-tier calls and refusals are acknowledged, in rising order of prominence (see Agent).

## Content

The two skins speak differently. Keep a string table per skin rather than transforming one string into the other.

| | nahui | manga |
|---|---|---|
| Person / case | sentence case, second person | first person, lowercase |
| Tone | calm, precise, a little dry | self-deprecating, technical, one dry joke per screen |
| Numbers | concrete: "3 updates", "412 MB" | concrete: "14 commits", "412 mb" |
| Ornament | none; no emoji, no exclamation marks | one kaomoji per panel from the canon; SFX for moments; never emoji |
| Caps | proper nouns and acronyms | `SFX` and `[ STATUS ]` chips only |

Example (empty state): nahui says "Nothing here yet. Drop files in, or press `N` to create one." manga says "nothing here. (´-﹏-`；)" with "drop something in." as a handwritten note.

## Visual foundations

**Colour.** nahui uses a warm near-black/near-white neutral spine with four tonal surface steps and a single amber accent (`#f5a524`, darkened to `#b87516` on paper). **nahui-vivid** and **nahui-vivid-light** keep the nahui skin on vivid's vital palette, Atelier Forest (Bram de Haan, MIT, `licenses/AtelierSchemes-LICENSE.txt`): base00–07 make the neutral spine, the accent is the blue base0D (`#4b85e7`, deepened to `#3664b1` on light), and the state colours come from base08–0C. Each was lifted or deepened just far enough for 4.5:1 on `surface-1` / `surface-0`. **nahui-aero** (light) and **nahui-vaporwave** (dark) keep the nahui skin on the two skins of the Cool Chess design system (#512). Aero is Frutiger Aero glass: the `#eaf8ff` board-light ground, a `#0d3b66` text-shadow navy for `fg-1`, the `#2f9be0` glow as `accent-hover`, deepened to `#1769aa` for the accent, and a white `wibar-edge` sheen (the board gloss). Vaporwave is the sunset: a `#12051f` floor ground with surfaces climbing the violet sky bands, `#fff3ff` text, the `#ff71ce` glow as the accent and the bar's edge, `#21e6ff` frame cyan as `teal`, `#ffe66b` headline yellow as `warn`, and the `#ff2f5f` K.O. red lifted to `#ff5c80` for `danger`. Their tag inks and ANSI hues follow the same source; in aero every ink is deepened to 4.5:1 on `surface-1`. manga uses `paper` with `ink` and an ANSI spot-ink accent, default `ansi-red`, across six themes:

| id | ground | ink | for |
|---|---|---|---|
| `manga-kami` 紙 | `#efe7d2` aged newsprint | `#14110b` | the default manga theme |
| `manga-yoru` 夜 | `#161e33` indigo | `#ece4d0` cream | night: a page printed solid in indigo |
| `manga-yami` 闇 | `#16151b` sumi | `#e8e0cc` cream | a neutral night, kami in negative |
| `manga-kuro` 黒 | `#000000` | `#ececec` | OLED and dark rooms |
| `manga-shiro` 白 | `#ffffff` | `#000000` | printing: no paper noise, `print-color-adjust: exact` |
| `manga-sakura` 桜 | `#f8e7ea` blossom | `#2b1519` plum-black | a soft light theme; red becomes crimson *beni* |

kami and sakura keep "never `#fff` / `#000`"; kuro and shiro break it on purpose. In every manga theme `ansi-black` equals `ink`, so `data-ink="black"` never vanishes.

> **Renamed:** `manga-paper` is now `manga-kami`, and `manga-night` is now `manga-yoru` — redrawn off Solarized as an indigo-printed page, following manga (t)ui v5.1. There is no alias: an old id still gets the manga skin from its prefix but nahui colours, so update the `data-theme`.

Both skins share an eight-colour terminal palette (`ansi-*`). In nahui it aliases to the state colours, so terminals look right in either skin. A terminal needs sixteen: `term-black` (colour 0, which stays dark on dark themes), `ansi-red` … `ansi-white`, and `ansi-bright-*`, each `ansi-*` mixed 25% toward `fg-1`. In manga these sixteen come from upstream (manga (t)ui v5.2 defines them); vimado's Kitty component adds the WM half: cursor per tag ink, client borders, tab bar from the bar tokens.

**Type.**

| `--wm-*` role | nahui | manga |
|---|---|---|
| `--wm-font-ui`, chrome | Inter Tight, 400/500 | Iosevka Charon 700 |
| `--wm-font-display` | Inter Tight 700 | Darumadrop One |
| `--wm-font-text` | Inter | Iosevka Charon 700 |
| `--wm-font-mono` | JetBrains Mono | Iosevka Charon 700 |
| hints | Inter Tight 11px | Caveat Brush 17px |
| skin-only | — | Permanent Marker (SFX), Yusei Magic (JP subtitles) |

The type styles keep their source names: nahui `display`, `h1`–`h4`, `ui-*`, `body`; manga `ts-*`. Titlebar text is sentence case in nahui and uppercase tracked mono in manga (`--wm-case-chrome`).

**Shape.** The shell is square in both skins: no radius on the bar, clients, titlebars or menus. Inside content, nahui uses `r-1` 4px for controls and `r-2` 8px for cards, while manga uses `radius-1` 2px for controls and 0 for everything else. Lines are 1px hairlines in nahui (2px client borders) and 2–3.5px solid `ink` in manga (2.5px client borders, 3px desktop frame).

**Depth.** nahui uses soft shadows for floating things only, plus `inner-lift`. Tiled clients have no shadow. manga uses hard `ink` offsets: 2px (`shadow-sm`, the focused client), 4px (float), 6px (modal), and 1px on press. In manga, halftone replaces shadow. Never blur in manga.

**Focus model.** Both skins show focus in three places: the focused tag, a 2px task rule, and the focused client border. nahui never dims unfocused clients. manga "blurs" them: the border drops to `ink-4` and the titlebar to `ink-3`. The keyboard focus ring is `focus-ring` in both skins: 2px solid offset 2px in nahui, 2px dashed offset 3px in manga.

**Motion.** Both skins use one curve, `cubic-bezier(0.2, 0, 0, 1)`, with 120ms for colour changes. manga animates only the blinking cursor. nahui allows 200/320ms for popovers and tag switches. Both collapse under `prefers-reduced-motion`.

**Shell metrics** (`beautiful.*`):

| key | nahui | manga |
|---|---|---|
| `wibar_height` | `wibar-h` 26px, top (fllowm shell) | `manga-bar-h` 28px, top (manga shell) |
| side wibar width | `aux-w` 32px, left, optional | `aux-w` 32px, left, on by default |
| gap between clients | `gap` 8px (`useless_gap` 4) | `manga-gap` 8px (`useless_gap` 4) |
| screen edge | `gap-outer` 8px (+ `s.padding` 4) | `manga-gap-outer` 10px (+ `s.padding` 6) |
| `border_width` | `client-bw` 2px | `manga-client-bw` 2.5px |
| `titlebar_height` | `titlebar-h` 22px (fllowm shell) | `manga-titlebar-h` 26px |

The gap tokens are the gaps you see. awesomewm applies `useless_gap` on every side of every client, so two clients sit `2 × useless_gap` apart and the screen edge gets one `useless_gap` plus the screen's `padding`. Set `useless_gap` to half the gap token and make up the edge with `s.padding`.

## Iconography

nahui uses 24×24 line glyphs from [Lucide](https://lucide.dev) (ISC, some from Feather, MIT; `licenses/Lucide-LICENSE.txt`), some simplified or redrawn, at a 1.5–2px stroke in `currentColor`, inlined as SVG. manga uses ASCII and box-drawing glyphs only (`▣ ◐ ◇ ¶ ▷ ⌬`) and never icon fonts. The `.wm-glyph` slot carries both, so a component names one icon and gets the right drawing. Window controls are text in both skins. Neither skin uses emoji anywhere in chrome.

Logos are per skin: nahui's mark and wordmark, and manga's wordmark. The WM's own mark is its launcher mark, ビ (FullGutter 6), and its name is set in type. App icons are nahui's 14 pictograms in `assets/Icons/` (inline them on dark grounds), with an ASCII glyph per app for manga. manga's kaomoji, SFX and ASCII canons are in `assets/Canon/`. nahui's wallpapers are in `assets/Wallpapers/`.

## Keymap (shared)

`Mod` = Mod4 (Super). `Mod+1..9` view tag · `Mod+Shift+1..9` move client to tag · `Mod+J/K` next/previous client · `Mod+Shift+C` close · `Mod+U` urgent client · `Mod+M` mark · `Mod+Space` cycle layout · `Mod+R` launcher · `Mod+B` toggle the side wibar · `Mod+P` command palette · `Mod+Return` terminal · `Mod+Shift+R` reload · `Mod+Ctrl+Q` quit. Skins never rebind keys.

**Proposed, from vivid** (#154): `Mod+;` enters normal mode (see Modal) · `Mod+Shift+N` dismiss all notifications · `Mod+Shift+Z` freeze / thaw the focused window.

## Layouts

Layouts use awesomewm names: `tile`, `tileleft`, `tilebottom`, `fair`, `fairh` (`fair.horizontal`), `spiral`, `dwindle` (`spiral.dwindle`) and `max`. In config and code they replace manga's `master`, `cols-*`, `rows-*` and `mono`. The bar's layout cell keeps each skin's own label from its string table (manga shows `田 MASTER` for `tile`). manga's `bsp` is not in the contract: awesomewm has no BSP layout, so vimado maps it to `fairh` until a real one lands.

## The shell, per skin

| | nahui (fllowm awesomewm shell) | manga (manga shell) |
|---|---|---|
| Top bar | 26px glass strip, blurred | 28px `ink` strip |
| Launch | the ビ mark, a 1.75 u hairline on the 24 grid, in `accent` | the ビ mark, 3.5 u strokes in `launch-fg`, on a `launch-bg` block (FullGutter 6) |
| Tags | number + tiny name; focus = `accent-soft` + 2px top bracket; round occupied dot | `accent` numeral + name; focus inverts to `paper`; square occupied dot top-right |
| Middle | window tabs, the focused one an inlaid titlebar (see BarTabs); `Mod+r launcher` hint; with `titlebars_on_tiled` on: the focused client title, centred | window tabs, the focused one an inlaid titlebar (see BarTabs); with `titlebars_on_tiled` on: the tasklist, centred (see Tasklist) |
| Right | widgets (CPU sparkline, mem, net) · tray · AI pill · plain clock | widgets · tray · clock on an `accent` block with an `ink` day badge |
| Gutter (side wibar) | available, `surface-0` | on by default: minimap lines, folded cpu/mem/gpu/net/vol, stacked now playing |
| Titlebar | 22px `surface-0`, focus dot, property glyphs, centred title, `Mod+N`; no buttons; opt-in 18px foot: class · layout · glyphs | `ink`, uppercase, `★` and glyphs, centred title, `– □ ×`; opt-in foot: class · layout · glyphs |
| Window | 2px border, amber on focus, 2px corner | 2.5px `ink`, hard shadow |
| Accent per tag | — | `data-ink` on the desktop, per tag |
| Key hints | bottom-centre strip when nothing is focused | — (available) |
| Wallpaper | `full` + 4% grain (`wallpaper-midnight` / `-paper` / `-aero` / `-vaporwave`) | `pattern` (screentone), `panel` (tilted koma, caption) or `full` (inked, screentone); per tag |
| Desk decoration | none | wall SFX mood word + kana, print registration marks, page mark, margin notes |
| Portrait | — | `data-aux="bottom"`: the side wibar becomes a bottom bar |
| Palette / power | Launcher / Dialog | `mod+p` palette with sections and key chips; power dialog on a screentone scrim |

Not ported from the manga shell, on purpose: the **tablet / foldable device frames** and the tweaks panel. They are preview tooling around the design, not part of the window manager. Not ported from manga (t)ui: the v5.3 **Songbook** (LyricSheet, RubyLine, LayerToggles, JlptMeter, NavRail), which is language-study UI rather than WM chrome; use manga (t)ui directly. Its Taskbar and Window are replaced by Bar and Client, which follow the manga shell.

## Known contrast gaps

Measured on the generated tokens (WCAG 2.x; 4.5:1 for text, 3:1 for marks and borders). Fix them in the token, not in a component.

- **Accent marks on the manga bar.** The bar is an inverted `ink` strip, so in the light-ink themes it turns light and the accent (tag numerals, task rule, titlebar close) sits on it at: yoru 2.2:1, yami 2.3:1, kuro 2.6:1, sakura 2.6:1. kami (3.6:1) and shiro (3.1:1) pass. manga (t)ui's own audit never meets this pair — it checks paper type on ink fills — so the gap is vimado's. This is the most visible gap; it replaces the old manga-night's 1.5–1.7:1.
- **Dim bar text (manga).** Minimized tasks are 2.1–3.0:1 in every manga theme. Empty tags are 3.5:1 (yoru) and 3.7:1 (yami).
- **kami, carried from the source.** `paper` on the accent (clock block, accent fills) is 4.2:1; `success` text 4.4:1; `warn` text 3.5:1; the blurred client border (`ink-4`) 2.75:1. Use accent fills for bold or large labels only. The other five manga themes hold 4.5:1 for all of these.
- **nahui-paper focused tag.** The fllowm shell's amber-on-`accent-soft` focused tag (also used on the side wibar) is 3.2:1 on paper; 7.4:1 at midnight.
- **nahui text on the accent.** White on amber is 3.8:1 in nahui-paper — bold or large labels only.
- **nahui `fg-3` metadata** is 3.8:1. `success` text is 4.1–4.4:1 in nahui-paper.
- **Agent chrome.** `agent` is 4.5:1 on the nahui-paper bar only by rounding, so it marks (the dot, borders) and never sets text. On the manga bar it is 1.6–2.9:1, so manga carries agent state in words on an inverted chip. The manga-kami denied chip (paper on `danger`) is 4.2:1: bold label only.
- **nahui-vivid.** `rose` is 3.0:1 and `violet` 3.6:1 on `surface-1`: tag inks and marks only, never text. **nahui-vivid-light:** `fg-3` is 4.1:1 on `surface-0` (4.6:1 on `bg`), and `teal` and `lime` are 3.4:1 (marks only).
- **nahui-aero / nahui-vaporwave.** Every accent, state and tag ink is 4.5:1 or more on `surface-1` (aero 5.0–6.7:1, vaporwave 6.1–14.5:1), and `fg-3` on `surface-0` is 4.5:1 in aero, 7.0:1 in vaporwave. Aero's titlebar path (`titlebar-fg` at .7 over `surface-0`) is 3.8:1, the same kind of gap as paper's and vivid-light's; the white `wibar-edge` is a sheen, never a mark.
- **Mode colours** (`mode-*`) are marks, at 3:1 or more on `surface-0` in every nahui theme. In nahui-paper they are deepened per theme, because the tag-ink hues they alias have no Paper values. On the manga bar they are rules on an inverted chip, like `agent`.
- nahui's `violet`, `teal`, `rose` and `lime` have no Paper values in the source (about 2–2.6:1 on paper).
