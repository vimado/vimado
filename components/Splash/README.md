# Splash

The page's opening statement: manga's cover, nahui's brand-voice header. One per page.

**Manga side follows manga (t)ui `MangaCover`.** Change the manga spec there first, then port it here; vimado owns the nahui side (nahui's brand-voice header).

**Provide** a `wm-splash-vol` line (an `<em>` for the accented number), the `wm-splash-title` (one `.lo` line, then an optional `.hi` line: solid and outlined in manga; nahui shows only `.lo`), a `wm-splash-strap`, optional decorations, and a `wm-splash-strip` along the bottom.

- nahui: Inter Tight 800 at 52px, tight tracking, a calm `text` strap; no border.
- manga: Darumadrop One at 132px with an 8px accent offset shadow, a handwritten strap (an `<em>` takes an `accent-soft` highlighter), a 5px `ink` frame and an inverted strip.
- manga values are MangaCover's: vol 14px; strap 22px / 720px / 1.05; strip 14px with 10px 36px padding. The box (40/40/64 padding, 380px min-height) is the one upstream's own preview uses, not its 60/56/70 and 540px defaults (ADR 0017).
