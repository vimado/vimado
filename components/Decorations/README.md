# Decorations

What only manga draws: content layers over the shared shell, never part of the contract. nahui renders nothing for them (`halftone-ink` is transparent; SFX are not displayed).

**Provide** them inside a panel or client body:
- `wm-ht` screentone at `h15` / `h30` / `h50` / `h70`, with falloff masks `fade-down`, `fade-up`, `fade-left`, `fade-right`, `spot-tr`, `spot-bl`.
- `wm-speed` speed lines: radial (impact) or `h` (motion), masks `from-r`, `from-l`, `from-b`, `ring`.
- `wm-sfx` onomatopoeia: `sm` 32 · `md` 48 · `lg` 72 · `xl` 96, `outline` or `accent`, always a tilt (`wm-tilt-l-15` … `wm-tilt-r-25`) and a JP subtitle in `small`. Words and their uses: `assets/Canon/sfx.md`.
- `wm-kaomoji` from `assets/Canon/kaomoji.md` — one per panel, never three; never emoji.
- At least one screentone panel and one SFX per manga page, at most one SFX per screen in the WM shell.
