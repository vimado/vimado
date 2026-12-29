# Documentation site

The source of vimado's documentation site: static pages in `site/out/`, made from the docs of the checkout this
directory sits in. It isn't deployed yet. `make install` and the packages leave this directory out.

## Build

```bash
uv run --no-project --with-requirements site/requirements.txt python site/build.py
python3 -m http.server 8765 --bind 127.0.0.1 -d site/out
```

The second command serves it on http://127.0.0.1:8765/.

- Needs Python 3.14 or newer and `git`. Without `uv`, install `requirements.txt` in a venv.
- Needs a full clone: some of the text comes from other branches of `origin` (below).
- The output has no timestamps: the same commits and package versions give the same files. It loads nothing from other
  hosts.

## Check

- These stop the build: a broken internal link, a doc link without a target, a config bullet or capture on no page, a
  colour pair that does not read. Doc sections on no page are only listed; `SKIP` in `build.py` names those left out on
  purpose.
- By eye, after a change to `src/`: the landing page, a guide, Config keys and a decision, in `manga-kami`,
  `nahui-midnight` and `nahui-paper`, on a desktop and a phone width. Nothing may scroll sideways.

## What it reads

| from | what |
|---|---|
| `README.md`, `INSTALL.md`, `CONTRIBUTING.md`, `docs/*.md` | the guides, and the generated tables (config keys, keys, MCP tools, API signals) |
| `CHANGELOG.md` | whether a version is out: the "not released yet" notices go away with the first `## X.Y.Z` |
| `vimado/api.lua`, `bin/vimado` | function descriptions, the command's usage text |
| `docs/screenshot.png`, `docs/screens/`, `docs/demo.gif`, `fonts/` | captures and the recording, as WebP; fonts, cut to the characters in use |
| `origin/docs/adr` | the decisions |
| `origin/docs/vimado-design` | `tokens.json`: the theme colours |

To refresh the text: merge `origin/main`, build, and read what the build lists. The landing page is written by hand, in
`src/site.js`.

## Files

- `build.py`: which doc section goes on which page, the reference pages, the checks, the output.
- `contrast.py`: the colour pairs of `src/site.css`, checked in every theme (4.5:1 for text, 3:1 for large text and
  controls), and the pairs of vimado's the site has to adjust. A new pair in the CSS needs a line there.
- `md.py`, `adrs.py`: Markdown to HTML, the decision records.
- `src/`: the page, its style and its script.
- `fonts/`: Iosevka Charon 400 for prose, which vimado itself doesn't ship: v34.100 (OFL 1.1), unmodified from
  google/fonts `ofl/iosevkacharon/` at `3d418cc3ab7320c8493efebdb8048d24f3c65e25`.

## Where it departs from the design system

- manga's prose is weight 400, not 700: 700 is for text over halftone, and here halftone stays between the windows.
- Pieces are 24px and the bar 40px (48px on phones), so they can be clicked and tapped.
- One piece stands for all decisions: a piece each would bury the other pages of line 7.
- Issue numbers aren't links: older ones are in a private tracker.
