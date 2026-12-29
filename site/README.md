# Documentation site

The source of vimado's documentation site: static pages in `site/out/`, made from the docs of the checkout this
directory sits in, published at https://vimado.org/ ("Publishing" below). `make install` and the packages leave this directory out.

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
  colour pair that does not read, a file or address the output loads but doesn't hold, a file or site over its size
  (`LIMIT` in `build.py`).
- A doc section or a `docs/*.md` on no page stops it too. Give it a page in `build.py`, or name it in `SKIP` or
  `SKIPDOC` with the reason.
- By eye, after a change to `src/`: the landing page, a guide, Config keys and a decision, in `manga-kami`,
  `nahui-midnight` and `nahui-paper`, on a desktop and a phone width. Nothing may scroll sideways.

## Publishing

`.github/workflows/site.yml` builds and checks the site on every pull request that touches what it reads. On `main` it
also publishes it with GitHub Pages.

- A maintainer turns publishing on once: Settings > Pages > Source "GitHub Actions", then the repository variable `PAGES`
  set to `on` (Settings > Secrets and variables > Actions > Variables). Without the variable the `publish` job is
  skipped and the run stays green. In a fork both jobs are skipped.
- A push to `docs/adr` or `docs/vimado-design` starts nothing: run the workflow by hand (Actions > site > Run workflow).
- The domain is set in Settings > Pages. A `CNAME` file does nothing in a deployment from a workflow, so there is none.
- The site is one page, and the part after `#` picks the view. A search engine sees one address, with the home page's
  text. Without JavaScript the page is a short description and links to the Markdown files. So there is no
  `sitemap.xml`, and no `robots.txt`: nothing is kept from robots.
- `404.html` uses absolute paths, so it needs the site at the root of its host.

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
- `src/`: the page, its style and its script; the 404 page; `social.png`, the preview picture of links to the site;
  `favicon.svg`, vimado's mark, and `favicon.ico` made from it:
  `magick -background none -density 768 favicon.svg -define icon:auto-resize=48,32,16 favicon.ico`.
- `fonts/`: Iosevka Charon 400 for prose, which vimado itself doesn't ship: v34.100 (OFL 1.1), unmodified from
  google/fonts `ofl/iosevkacharon/` at `3d418cc3ab7320c8493efebdb8048d24f3c65e25`.

## Where it departs from the design system

- manga's prose is weight 400, not 700: 700 is for text over halftone, and here halftone stays between the windows.
- Pieces are 24px and the bar 40px (48px on phones), so they can be clicked and tapped.
- One piece stands for all decisions: a piece each would bury the other pages of line 7.
- Issue numbers aren't links: older ones are in a private tracker.
