---
status: accepted
---

# 13. A component ownership manifest between vimado and manga (t)ui

Date: 2026-11-27

## Status

Accepted. Applies the vimado design system's "Upstream sync" rule ("new generic UI goes upstream;
never author the same component in both places").

## Context

vimado's design system (artifact, snapshot `docs/vimado-design`) draws its manga skin from manga (t)ui
(artifact, now snapshotted on `docs/manga-tui-design`, a private branch). Tokens are guarded:
`tools/sync_manga.py --check` derives every `manga-*` value from upstream. Components were not guarded.

An audit on 2026-11-27 found what that gap allowed:

- vimado drew the e-book group (BookPage … Library) on 2026-10-24. manga (t)ui v5.2 adopted it.
  vimado still tagged the group `[vimado]`, so it was authored in both places, and vimado's manga side
  had already drifted. Examples: ReaderSettings' pressed ring, the Reader footer, shelf progress
  and Toc weights.
- Kitty and Launcher were mis-tagged.
- Agent, OSD and Skins were missing from the README table.
- manga (t)ui v5.3's Songbook was missing with no note.

Nothing ran the token check either. It lived only inside the vimado artifact, outside make.

## Decision

1. The vimado artifact gains `tools/manga-components.json`: one entry per vimado card.
   - `owner`:
     - `manga`: manga (t)ui owns the spec, and vimado draws a matching manga side plus the nahui side.
     - `split`: each system owns a half (Kitty).
     - `vimado`: WM-only, or vimado's own.
   - `upstream`: the manga (t)ui cards the entry follows or borrows from.
   - `note`: required for a vimado-owned card that shares a manga (t)ui card's name.
   - A `notPorted` map lists upstream cards vimado deliberately doesn't draw, each with its reason.
2. vimado's `make check-components` (`bin/check-components.lua`) checks the manifest against both
   snapshots' `components/` and the vimado README's bracket tags. `make check-manga-tokens` runs
   the artifact's own `sync_manga.py --check` on the two snapshots' tokens.json.
   `make check-design` runs both.
3. `check-design` stays out of `make check`, for the same reason as `check-tokens`: a design change
   shouldn't fail unrelated work. It runs as a step of every artifact re-snapshot.
4. Card READMEs whose manga side follows upstream say so in their first lines, so a reader knows
   to change manga (t)ui first.

## Consequences

- Ownership drift is now caught mechanically: a duplicated component, an unmapped card on either
  side, or a README tag that disagrees with the manifest.
  Value drift inside a correctly owned card (a 170px vs 180px) is still caught only by review.
  The follow-up issue tracks a full value audit.
- The check depends on both snapshots being fresh. A stale `docs/manga-tui-design` passes silently.
  Re-snapshotting it is part of every upstream change.
- python3 joins the dev dependencies for `check-manga-tokens`. It is stdlib only and is the
  artifact's own tool, so there is no Lua port to keep in step (DRY of knowledge).
- The repo has no CI yet, so "gate" means run by hand until a pipeline exists.
