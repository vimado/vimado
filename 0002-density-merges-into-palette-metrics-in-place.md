---
status: accepted
---

# 2. Density merges into palette.metrics in place

Date: 2026-10-28

## Status

Accepted

## Context

Many modules (wallpaper, decor, keyhint, layoutswitcher, `s.padding`, `theme.lua`) read
`palette.metrics` once, at load time. Fonts are Pango strings baked into `theme.lua`, so they
are fixed at the same moment. PR #65 (`feat(density)`, closes #26) adds a density setting that
scales the chrome. The question was where the scaling is applied.

## Decision

`vimado/density.lua` `apply()` mutates `palette.metrics` in place, called from `setup()` before
`theme.lua` and the bars load. The chrome fonts are rescaled alongside (`palette.scale_fonts`).

Applying a density takes a restart, like theme.

## Consequences

- Readers need no density-specific code: they keep reading `palette.metrics` and get the scaled
  values.
- It depends on load order: `apply()` must run before any `require` of `theme` or the bars.
- `palette.metrics` is no longer a constant; it holds the density-adjusted values after `setup()`.
- Rejected alternative: a per-reader density lookup. It touches every module that reads
  `palette.metrics` and duplicates the density table.
