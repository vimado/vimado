# Changelog

## Unreleased

### Breaking
- Themes renamed to the vimado design system ids: `paper` is now `manga-kami`, `night` is now
  `manga-yoru` (no longer Solarized Dark). The old ids fail config validation with the new name;
  there is no alias. (#20)

### Added
- Six manga themes: `manga-kami` (default), `manga-yoru`, `manga-yami`, `manga-kuro`,
  `manga-shiro`, `manga-sakura`, generated from the design system's tokens.json into
  `vimado/tokens.lua` (`make gen-tokens`, `make check-tokens`). (#20)

### Changed
- `theme.lua` reads the spec's role tokens: e.g. empty tags, unfocused and minimized tasks take
  their spec shades, and marked clients get a violet border instead of red. (#20)
