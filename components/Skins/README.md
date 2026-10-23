# Skins

The same client markup in all four themes: nothing in the tree changes, only `data-theme`.

- A theme id is `<skin>-<mode>`. `nahui-midnight` and `nahui-paper` draw the nahui skin; `manga-kami`, `manga-yoru`, `manga-yami`, `manga-kuro`, `manga-shiro` and `manga-sakura` draw manga.
- Set `data-theme` on `<html>` for a whole session, or on any element to scope a skin. Skins nest: the nearest `data-theme` wins, because every skin difference is a `--wm-*` variable, never an ancestor selector.
- Use this card to review a token change across every theme before shipping it.
