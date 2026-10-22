# vimado — agent notes

AwesomeWM v4.3 manga rice. Modular `vimado/*` library + standalone `rc.lua`.

## Layout
- `vimado/palette.lua` — design tokens (paper/ink, 8 ANSI inks, fonts). Pure.
- `vimado/defaults.lua` — built-in knobs + 9 tags. Pure data.
- `vimado/settings.lua` — resolve defaults < user `config.lua` < `setup{}` opts; validate. Pure.
- `vimado/config.lua` — the live resolved table (+ `root`, the checkout dir). Pure.
- `vimado/ink.lua` — active accent + subscriber bus (per-tag ink). Pure.
- `vimado/glyphs.lua`, `vimado/aux.lua`, `vimado/menus.lua`, `vimado/widgets/parse.lua` — pure helpers.
- `vimado/layouts.lua`, `theme.lua`, `vimado/wallpaper.lua`, `vimado/wibar.lua`,
  `vimado/sidebar.lua`, `vimado/widgets/*`, `vimado/launcher.lua`,
  `vimado/notifications.lua`, `vimado/titlebars.lua`, `vimado/decor.lua`, `vimado/deskmenu.lua`, `vimado/cmdpalette.lua`,
  `vimado/power.lua`, `vimado/ui.lua` — AwesomeWM runtime.
- `vimado/init.lua` — `setup(opts)`: wires it together. `rc.lua` just calls it. `rofi/manga.rasi`, `fonts/`, `bin/`, `install.sh`.

## Conventions
- Pure modules MUST NOT require awful/wibox/gears/beautiful (so busted can load them).
- Runtime modules keep all wibox/screen construction inside functions (parse-safe bodies).
- Colors are `#rrggbb`; fonts are Pango name strings.

## Verify
- Logic:    `busted`                      (pure modules; real assertions)
- Syntax:   `luac5.3 -p <file>.lua`        (any single module)
- Config:   `awesome -k -c "$PWD/rc.lua"`  (whole config; PARSE-ONLY, not a runtime test)
- Behavior: `bin/test-xephyr.sh [-d :N]`   (needs xorg-server-xephyr; the real functional test)
- Captures: `bin/capture-ui.sh`            (retakes docs/screenshot.png + docs/screens/; after UI changes)

`awesome -k` does NOT execute the config body — it only checks syntax. Use Xephyr for real testing.
Xephyr: runtime resize = resize the host window *and* `xrandr --fb WxH`; multi-head can't be tested
(awesome sees one RandR output). Kill only your own PIDs: other sessions run the same `awesome -c …/rc.lua`.

## AwesomeWM 4.3 gotchas
- Empty `wibox.container.background` paints nothing: give fill-only boxes a child (`wibox.widget.textbox()`).
- `wibox.container.place` with `fill_*` claims the whole area in fit(); use an `align` layout for edge bars.
- `rotate` and `align` lay children out full-size: wrap in `place` to keep a `forced_height` (e.g. one-line ellipsize).
- `rotate` direction `"east"` reads bottom-to-top (mockup `vertical-rl` + 180°).
- Template id `background_role` gets repainted with `bg_focus` by awful.widget.common; use a private id.
- `s.selected_tag` is the lowest selected index; use `aux.primary_tag(s)` for the "active" tag.
- `fair` = "fairv" (side-by-side columns), `fair.horizontal` = "fairh" (rows).
- RandR can replace the screen object: undo global signals / `ink.subscribe` / timers on `s` "removed".
- `awful.widget.watch` timers re-arm via `again()` after `stop()`; veto with a "start" handler.

## Design & forge
- Design source: orphan branch `docs/design` (worktree `.worktrees/docs-design`); diff a new handoff against it.
- Forgejo at `github.com` (SSH `github.com`): `fj -H github.com pr view 'vimado#2'`.

## Don't
- Don't add app/window content (jupyter/btop/vim/etc.) — those are real apps; we theme chrome only.
- Don't hardcode colors outside `palette.lua`.
