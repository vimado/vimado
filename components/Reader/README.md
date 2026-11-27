# Reader

The reading app's chrome around the pages: a top bar (back, contents, title, search, type settings, bookmark), the page stage, and a footer with the position scrubber.

**Manga side follows manga (t)ui `Reader`.** Change the manga spec there first, then port it here; vimado owns the nahui side and the WM fit (client body, keys under `Mod`).

Set the page theme on `.wm-reader` or above. The reader runs as a normal vimado client; its own bars sit inside the client body, under the WM titlebar.

**Provide** `section.wm-reader` > `nav.wm-reader-bar` (`.wm-reader-btn` buttons with `.wm-glyph` slots, `.title` with a `.ch` part; the type-settings button is `.wm-reader-btn.aa`, which keeps its case), `.wm-reader-stage` (one `.wm-book` or a `.wm-book-spread`), and `footer.wm-reader-foot`: location text, `.wm-scrub[role="slider"]` with `.fill`, a `.tick` per chapter start (`left` in %) and `.thumb`, then time left.

| | nahui (paper shown; midnight follows the roles) | manga (kami shown; yoru … sakura follow the roles) |
|---|---|---|
| Top bar | 36px on `bg`, hairline under, `fg-2` line icons | 30px inverted `ink` strip, uppercase tracked mono, ASCII glyphs `‹ ≡ / Aa ◆` |
| Bookmark on | filled icon in `accent` | `◆` |
| Scrubber | 4px `surface-3` track, `accent` fill, round thumb ringed in `accent` | 10px ink-bordered box, solid ink fill, `accent` tab thumb |
| Chapter ticks | `fg-4` under the track | ink under the track |

- Time left is per chapter, not per book: "6 min left in chapter". Compute it from the reader's own pace; show nothing until there is one.
- Location is pages when the book has print pages, otherwise a percentage. Never both.
- Keys (reader scope only, not WM binds): `←/→` or `Space` turn, `Mod`-free `t` contents, `/` search, `b` bookmark. They sit under the WM keymap: `Mod+…` always reaches the WM.
