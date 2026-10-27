# Changelog

## Unreleased

### Breaking
- Themes renamed to the vimado design system ids: `paper` is now `manga-kami`, `night` is now
  `manga-yoru` (no longer Solarized Dark). The old ids fail config validation with the new name;
  there is no alias. (#20)

### Added
- `mod+u` jumps to the urgent client. (#22)
- Urgent clients get a `border_urgent` border; the focused client keeps `border_focus`. (#22)
- Tags holding an urgent client are drawn in `danger` on `danger-soft` in the top bar and the
  aux side bar. (#22)
- Six manga themes: `manga-kami` (default), `manga-yoru`, `manga-yami`, `manga-kuro`,
  `manga-shiro`, `manga-sakura`, generated from the design system's tokens.json into
  `vimado/tokens.lua` (`make gen-tokens`, `make check-tokens`). (#20)

### Changed
- Keymap follows the vimado contract (muscle-memory change): (#22)
  - restart awesome: `mod+ctrl+r` → `mod+shift+r`
  - quit awesome: `mod+shift+q` → `mod+ctrl+q`
  - maximize: `mod+m` → `mod+ctrl+m`; `mod+m` now toggles the client's mark
- `theme.lua` reads the spec's role tokens: e.g. empty tags, unfocused and minimized tasks take
  their spec shades, and marked clients get a violet border instead of red. (#20)
