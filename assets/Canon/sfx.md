# SFX canon (onomatopoeia)

The new iconography layer in Manga TUI. SFX communicate state and energy
the way an icon would in a conventional system. Pair every SFX with its
JP subtitle and tilt it 8–15°.

Render with `--font-sfx` (Permanent Marker). The JP subtitle uses
`--font-jp` (Yusei Magic).

## Canon

| Romaji      | JP        | Meaning           | Where to use                       |
|-------------|-----------|-------------------|-------------------------------------|
| `KATA KATA` | `カタカタ` | typing            | hero, "i'm working" panel           |
| `DOH!`      | `ドッ`     | impact / blow     | git push, the moment of commit      |
| `DOON`      | `ドーン`   | boom              | shipped, deployed, release          |
| `ZAWA ZAWA` | `ザワザワ` | buzz / unease     | CI churning, "the long minute"      |
| `SHIIN`     | `シーン`   | silence           | empty state, 404                    |
| `KIRA KIRA` | `キラキラ` | sparkle           | new / popular project, achievement  |
| `PIIN`      | `ピーン`   | ding              | notification, "new message"         |
| `OOOI`      | `おーい`   | yell, call out    | contact CTA "say hi"                |
| `GAKO`      | `ガコ`     | clunk / mechanical | error, build broke                  |
| `SUUUU`     | `スーッ`   | flow / smoothly   | hover transition, page reveal       |
| `SHUUU`     | `シューッ` | release / steam   | static-site build done, ship trail  |

## Sizing

```
.sfx.xl  96px    splash / cover only
.sfx.lg  72px    spread-level moment, one per spread
.sfx.md  48px    in-panel reaction
.sfx.sm  32px    small accent, badge-sized
```

## Variants

- `.sfx` — solid black, with paper-halo text-shadow so it lifts off halftone.
- `.sfx.red` — solid red. Reserve for the page's biggest moment.
- `.sfx.outline` — paper fill with thick ink stroke and offset shadow.
  The biggest, most "drawn over the panel" feel.

## Composition rules

- Always **absolutely positioned** inside a panel with `overflow: hidden`,
  so the SFX clips against the panel border (makes it read as drawn-on-top).
- Always **tilted** (`.tilt-l-15`, `.tilt-l-8`, `.tilt-r-8`, `.tilt-r-15`).
- Never more than 3 SFX per panel. Almost always 1.
- The JP subtitle is part of the SFX, not optional.
- SFX **never** sit inside a TUI block. They belong to the panel layer.

## Examples in context

**Hero panel — typing:**
```
.sfx.lg.tilt-l-15  → KATA KATA / カタカタ  (black, offset to top-right)
```

**4-koma · deploy panel 4 — shipped:**
```
.sfx.lg.red.tilt-r-8  → DOON / ドーン  (red, dominant)
```

**Empty guestbook:**
```
.sfx.md.tilt-r-15  → SHIIN / シーン  (outline, faded halftone behind)
```
