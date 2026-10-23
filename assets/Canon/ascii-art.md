# ASCII / Unicode reference

The system's primary iconography. Treat as text, color with `var(--ink-…)`.

## Box drawing

```
┌ ┬ ┐    ╔ ╦ ╗    ╭ ─ ╮
├ ┼ ┤    ╠ ╬ ╣    │   │
└ ┴ ┘    ╚ ╩ ╝    ╰ ─ ╯
─ │ ┊ ┆ ╎ ┄ ┅ ╌ ╍
```

Use single-line (`┌─┐`) by default. Double (`╔═╗`) for one emphatic frame
per page (usually inside a TUI block). Rounded (`╭─╮`) is too cute — avoid.

> Note: in Manga TUI, the **panel border itself is CSS** (3.5px solid ink),
> not ASCII. ASCII box-drawing is reserved for the contents of `.mt-tui`
> "screen-inside-a-panel" blocks, ASCII portraits, and project headers.

## Borders example

```
┌─ keepsake ─────────────────── [ active ] ─┐
│ a tiny static site generator. ~600 LOC.   │
│ tags  rust ┊ cli ┊ static-sites           │
│ stats ★ 142  ⤴ 18  ◷ updated 3d ago       │
└───────────────────────────────────────────┘
```

## Bars & progress

```
full   █████████████   100%
80     ████████████░    80%
half   ██████░░░░░░░    50%
sparse ▒░░░░░░░░░░░░    15%
empty  ░░░░░░░░░░░░░     0%
```

Characters: `█ ▓ ▒ ░ ▌ ▍ ▎ ▏`

## Arrows / disclosure

```
▶ ▼   collapsible
◀ ▲
→ ← ↑ ↓
↳ ↰ ↱ ↲
⇒ ⇐ ⇑ ⇓
```

## Status dots

```
● online      ○ offline    ◐ partial
◉ recording   ◌ pending    ⊙ focused
```

## Marks

```
☐ ☑ ☒   checkboxes
★ ☆ ♥ ♡ favorites
※ ¶ § † ‡ marginalia
≈ ~ ∴ ∵ approximation, logic
$ > _ prompt
```

## Ornaments (use sparingly)

```
✶ ✦ ✱ ✺ ❖ ◆ ◈ ❑ ❒
─── ✦ ───   section break
═══════════
```
