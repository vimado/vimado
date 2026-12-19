# Skins

The same client markup in every theme: nothing in the tree changes, only `data-theme`. The preview follows the selected theme.

- A theme id is `<skin>-<mode>`. `nahui-midnight`, `nahui-paper`, `nahui-forest` and `nahui-forest-light` draw the nahui skin; `manga-kami`, `manga-yoru`, `manga-yami`, `manga-kuro`, `manga-shiro` and `manga-sakura` draw manga.
- Set `data-theme` on `<html>` for a whole session, or on any element to scope a skin. Skins nest: the nearest `data-theme` wins, because every skin difference is a `--wm-*` variable, never an ancestor selector.
- To review a token change, step the theme selector through all ten themes on this card before shipping it.
- **nahui-forest / nahui-forest-light** come from vivid's vital theme. They use the Atelier Forest base16 palette by Bram de Haan (MIT) with a blue accent (base0D). Same skin, other colours: the shapes, type and rules are nahui's.
- **Renamed (decided, #516 V4; ids change in #520):** `nahui-forest` becomes `nahui-vivid` (picker: "nahui · Vivid") and `nahui-forest-light` becomes `nahui-vivid-light` ("nahui · Vivid Light"), after vivid, the setup they come from. Colours and the Atelier Forest credit stay; #520 renames the ids in tokens.json, keeps the old ids as aliases and regenerates vimado's files.
