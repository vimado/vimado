# vimado on awesome's development branch

Survey for #568, 2026-12-15: awesome master
`v4.3-1760-ge63e0dedf` (AUR `awesome-luajit-git`, LuaJIT 2.1, API level 4) against stock 4.3. It
extends #221, which tried an older master. Whether
vimado supports this branch is not decided here; since 2026-12-18 it is best effort
(INSTALL.md).

## Result

vimado starts and runs. Master keeps most of 4.3's API as deprecated wrappers, silent at API level 4.
Three breakages are fixed through `vimado/compat.lua`; D-Bus toasts needed real work, done in
#587.

| Suite on master | Before | After |
|---|---|---|
| `test-integration-mcp`: `run.sh` | 1 failed (`list_keys`) | pass |
| `run_tiers.sh` | 1 failed (D-Bus toast) | pass (#587) |
| `run_dev.sh` | 6 failed (`send_keys`) | pass |
| `run_palette.sh` | 3 failed (keybinding rows) | pass |
| `run_dmenu.sh`, `run_multihead.sh` | pass | pass |
| `run_longpress.sh` (#603, came after the survey) | 10/10 runs failed (desk menu) | 0/10 failed |
| `test-integration`, `-prompt`, `-tutor` | pass | pass |

Screenshots in nested Xephyr (manga-kami, nahui-midnight: tiled, palette, layout switcher, window
keys, zen, after a restart) match 4.3's but for the hotkeys popup's key labels; D-Bus toasts too
since #587.

## Why `list_keys` failed

4.3's `awful.key` adds `{ mod, key, press, description, group }` to `awful.key.hotkeys`. Master's
takes key groups too, so its record holds `keys = { { name, argument? }, ... }` and `on_press`;
`key` and `press` are nil. `list_keys` then built the combo from the modifiers alone (`Mod4`), found
no such root key, and called the scope `other`. The bindings themselves worked. The same nils
emptied the palette's keybinding rows and made `send_keys` refuse every combo. somewm has the same
records: `compat.hotkeys()` already covered `list_keys` there, but not the palette and the key hints,
which read `awful.key.hotkeys` directly. All readers go through `compat.hotkeys()` now.

## Why `run_longpress` failed

Not the hold timing: the long press fired on time, and the desk menu's `show` then threw
`bad argument #6 to 'drawin' (... got inf)`. The menu sizes itself by fitting its rows with a
`math.huge` width. 4.3's `fixed:fit` sums its children; master's returns `orig_width - width_left`,
`inf` or NaN for an infinite width. An `inf` width threw, so the hold opened nothing; a NaN one
slipped through `math.max` and the menu opened, which is why a different check failed on each run.
On master `compat.fit` now bounds an unbounded side at 65535 (X's largest drawable), so the rows
fit to their natural size: the menu is 362x386 on both builds.

## Changes and their effect

"Run" = exercised on master by a suite or the nested session; "read" = from the source diff only.

| Area | Change since 4.3 | Effect on vimado | Checked |
|---|---|---|---|
| Keys | `awful.key.hotkeys` records: `keys`, `on_press` | **compat line**, done: `compat.hotkeys` | run |
| Keys | `root.keys` is a property of `awful.key` objects | none: `root.keys()` / `root.keys(t)` still take and give key objects | run |
| Keys | `awful.keyboard`, `append_global_keybindings` | none: not used | read |
| Keys | keygrabber wants `awful.key` objects in `keybindings` | none: tables are converted (awesome's own hotkeys popup still passes them) | run |
| Wibar | `set_position` returns early on an unchanged position | **compat line**, done: `compat.reattach`. Without it the widened gutter kept its old strut and clients covered it | run |
| Notifications | D-Bus toasts are `naughty.notification` objects and skip `naughty.notify` | **real work**, done (#587), then replaced (#589): git takes somewm's `request::display` toast, not the legacy box restyled from `request::fallback`; `notifylog` takes `added` / `destroyed`, as on somewm | run |
| Notifications | `naughty.notify`, `destroy`, `replace_text` are wrappers; the legacy box keeps `box`, `textbox`, `size_info` | none: vimado's own toasts look the same | run |
| Notifications | the bus name is taken later in startup | **small work**, done (#588): an `unknown` owner is asked again after 1, 2 and 5 s (`notify_owner.retry_delay`), quietly, so the state settles to `vimado` | run |
| Rules | `awful.rules` is `ruled.client`; assigning `rules` appends | none: vimado assigns once, reading them back works | run |
| Screens | `request::desktop_decoration`, `request::wallpaper` | none: not used | read |
| Screens | `screen.fake_add`, `fake_remove` | none | run |
| Wallpaper | `awful.wallpaper`; `gears.wallpaper` deprecated | none | run |
| Widgets | `wibox.drawable`: `widget` is `_widget`, a metatable | none: `ignore_wallpaper` still holds the bar's repaint; `defer_draw` hooks the same `draw` | run; `defer_draw` read |
| Widgets | `fixed:fit` returns the width given less the width left: `inf` / NaN for `math.huge` | **compat line**, done (#603): `compat.fit` bounds `math.huge` at 65535. Without it the desk menu's size was infinite | run |
| Widgets | `fit_widget` asserts sizes are not negative | none: #221's one case went with `vimado/draw` | run |
| Widgets | `awful.widget.common`: new default template, shape borders by `border_width` | none: vimado has its own templates | run |
| Widgets | `place` floors its offsets; `background` can inset its border | none visible | run |
| Titlebars | redraw on `property::active` and `property::urgent` | none | run |
| Screenshot | `awful.screenshot` exists | none: vimado keeps maim on X11 | read |
| Signals | `request::manage`, `request::unmanage` | none: `manage` / `unmanage` are still emitted | run |
| Layouts | `awful.layout.layouts` set before `request::default_layouts` warns | none: one log line per start | run |
| `gears.timer` | `call_now` goes through the `timeout` signal; the timeout is rounded | none | read |
| `awful.spawn` | uses `GioUnix.InputStream` | none: master no longer needs `compat.unix_streams` (#454), and it does no harm | run |
| Version | `awesome.release` is still a codename; `awesome.api_level` is new | **compat line**, done: `compat.git` | run |

## At API level 5 (#589)

Master warns at `--api-level 5` for what 4.3 still does. vimado routes each through `vimado/compat.lua`,
so that a nested run on the git build logs no deprecation from `vimado/` (4.3 and somewm unchanged):

| Deprecated | vimado now |
|---|---|
| client `manage` / `unmanage` | `compat.signal` gives `request::manage` / `request::unmanage` on git, as on somewm |
| `naughty.notify`, `replace_text`, `text`, `destroy` | git takes the somewm path: `compat.notify` (`message`), `compat.destroy`, toasts built from `request::display`; the legacy-box restyle and `request::fallback` hook (#587) are 4.3 only. `compat.objects()` says which |
| `awful.rules` | `compat.client_rules` / `compat.rules` use `ruled.client` on git |
| `gears.wallpaper` | `compat.wallpaper` uses `awful.wallpaper` on git |
| `awful.autofocus` | `compat.autofocus` grants the same three autoactivate contexts through `awful.permissions` on git |
| `textbox.align` | the key is `compat.ALIGN` (`halign` on git; 4.3 has no `halign`) |
| `shape_border_width` / `_color` | the keys are `compat.BORDER_W` / `BORDER_C` (`border_*` on git) |
| `beautiful.border_normal` / `_focus` / `_marked` | `theme.lua` also sets `border_color_normal` / `_active` / `_marked`; 4.3 ignores them |
| `awful.layout.layouts =` before `request::default_layouts` | `compat.layouts` appends them as defaults on git |
| `textbox:get_preferred_size()` without a screen | `compat.preferred_size` passes the primary screen on git |

`forced_num_cols` is awesome's own (`wibox.widget.calendar`, which vimado does not load); anything
else in the log with a frame in `.../awesome/lib` only is awesome's too, and is left alone.
With `AWESOME` as the wrapper below plus `--api-level 5`, `bin/test-xephyr.sh` and the MCP suites
log no deprecation of vimado's.

## Running it without installing it

The package has `/usr/share/awesome` compiled in: without `--search`, its binary loads the host's
4.3 library. Extract it and wrap it:

```sh
root=~/.cache/awesome-git/root
mkdir -p "$root" && bsdtar -xf awesome-luajit-git-*.pkg.tar.zst -C "$root"
cat >~/.cache/awesome-git/awesome <<SH
#!/bin/sh
export AWESOME_THEMES_PATH=$root/usr/share/awesome/themes
exec $root/usr/bin/awesome --search $root/usr/share/awesome/lib "\$@"
SH
chmod +x ~/.cache/awesome-git/awesome
AWESOME=~/.cache/awesome-git/awesome make test-integration-mcp
```
