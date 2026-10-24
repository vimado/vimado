# Skins

The same client markup in every theme: nothing in the tree changes, only `data-theme`. The preview follows the selected theme.

- A theme id is `<skin>-<mode>`. `nahui-midnight` and `nahui-paper` draw the nahui skin; `manga-kami`, `manga-yoru`, `manga-yami`, `manga-kuro`, `manga-shiro` and `manga-sakura` draw manga.
- Set `data-theme` on `<html>` for a whole session, or on any element to scope a skin. Skins nest: the nearest `data-theme` wins, because every skin difference is a `--wm-*` variable, never an ancestor selector.
- To review a token change, step the theme selector through all eight themes on this card before shipping it.
