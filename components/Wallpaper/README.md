# Wallpaper

The desk behind the tiles. The manga shell has three modes; the fllowm shell has one (full bleed + grain), so nahui uses `full`.

**Provide** a `wm-wall` as the first child of `wm-stage`, with `data-mode` = `pattern` | `panel` | `full`. For `panel`, a `wm-wall-koma` holding a `wm-wall-img`, a `wm-wall-ht` and a `wm-wall-cap`; for `full`, the `wm-wall-img` and `wm-wall-ht` directly. Add `is-ink` to print the picture in ink. Optionally a `wm-wall-sfx` (`.main`, `.jp`, `.corner`).

- **pattern** (manga default): no image, just `paper` and the ht-15 screentone the stage already draws.
- **panel** (manga): the picture as one tilted koma on the desk, ink frame, a handwritten `fig. NN · tag` caption, screentone fading in from one corner.
- **full**: the picture bleeds under the tiles. nahui adds its 4% grain; manga adds stronger screentone and flips the wall SFX to paper with an ink drop shadow.
- **Wall SFX** (manga only): one huge outlined mood word (`zawa zawa`, `kata kata`, `kira kira`, `doon`, `shiin`), its kana, and a small accent corner tag `desk · <tag>`. Keep it near 10% opacity on `pattern`.
- **Print marks** (manga only): `wm-reg` `tl`/`tr`/`bl`/`br` corner registration marks, a `wm-pagemark` (`chapter 14` + `p. 047 → 048`), and `wm-margin-note` scribbles (`accent` for the one that names the tag). Put them in the stage after the tile.
- **Per-tag wallpaper:** The manga shell lets each tag carry its own picture and mode — swap the `wm-wall` with the tag.
- Images live in `assets/Wallpapers/`. Never put a wallpaper behind the bar or inside a client.
