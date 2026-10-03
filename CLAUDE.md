# vimado — agent notes

AwesomeWM v4.3 manga rice. Modular `vimado/*` library + standalone `rc.lua`.

## Layout
- `vimado/palette.lua` — design tokens (paper/ink, 8 ANSI inks, fonts). Pure.
- `vimado/config.lua` — user knobs + 9 tags. Pure. Edit this to customize.
- `vimado/ink.lua` — active accent + subscriber bus (per-tag ink). Pure.
- `vimado/glyphs.lua`, `vimado/aux.lua`, `vimado/widgets/parse.lua` — pure helpers.
- `vimado/layouts.lua`, `theme.lua`, `vimado/wallpaper.lua`, `vimado/wibar.lua`,
  `vimado/sidebar.lua`, `vimado/widgets/*`, `vimado/launcher.lua`,
  `vimado/notifications.lua`, `vimado/titlebars.lua`, `vimado/decor.lua` — AwesomeWM runtime.
- `rc.lua` — wires it together. `rofi/manga.rasi`, `fonts/`, `bin/`, `install.sh`.

## Conventions
- Pure modules MUST NOT require awful/wibox/gears/beautiful (so busted can load them).
- Runtime modules keep all wibox/screen construction inside functions (parse-safe bodies).
- Colors are `#rrggbb`; fonts are Pango name strings.

## Verify
- Logic:    `busted`                      (pure modules; real assertions)
- Syntax:   `luac5.3 -p <file>.lua`        (any single module)
- Config:   `awesome -k -c "$PWD/rc.lua"`  (whole config; PARSE-ONLY, not a runtime test)
- Behavior: `bin/test-xephyr.sh`           (needs xorg-server-xephyr; the real functional test)
- Captures: `bin/capture-ui.sh`            (retakes docs/screenshot.png + docs/screens/; after UI changes)

`awesome -k` does NOT execute the config body — it only checks syntax. Use Xephyr for real testing.

## Don't
- Don't add app/window content (jupyter/btop/vim/etc.) — those are real apps; we theme chrome only.
- Don't hardcode colors outside `palette.lua`.
