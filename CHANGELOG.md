# Changelog

vimado and `vimado.api` have separate versions: the headings here are vimado's, each *API* part names `vimado.api`'s.

## Unreleased

### API
- `vimado.api` 1.0.0 (#649, ADR 0029): the one module promised to user code, semver'd by `api.version`. Entries:
  `version`, `on`, `ink.current`, `ink.subscribe`, `client.focused`, `client.move`, `line.active`, `line.new`,
  `toast`, `pick`, `spawn`, `draw.canvas`, `draw.row`, `draw.spark`, `draw.label`. Public signals through `api.on`:
  `vimado::modal`, `vimado::lines`, `vimado::line_moved`, `vimado::zen`, `vimado::battery`, `vimado::registers`, each handler
  called with one ctx table. Every user function vimado calls runs guarded. See [docs/API.md](docs/API.md).
- `notifications.template`'s ctx (#654): `look` (`skin`, `accent`, `bg`, `fg`, `edge`, `critical`, `width`) and
  `notification` (`app`, `title`, `message`, `icon`, `urgency`, `actions`). Part of 1.0.0, which is unreleased.
- The gutter's ctx (#652): `gutter_sections` builders get `screen`, `orient`, `skin`, `size`; `minimap.labels`
  functions `client`; `minimap.marks` functions `client`, `mark`. Part of 1.0.0, which is unreleased.

- The bar's ctx (#650): `wibar.left` / `center` / `right` builders get `screen`, `skin`, `side`, `size`. Part of
  1.0.0, which is unreleased.
- The cells' ctx (#655): a `cells` entry's `fn` gets `name`, `report`; its `parse` gets `name`, `output` and returns
  text or `{ text, alert, level }`. Part of 1.0.0, which is unreleased.

### Added
- Desk menu: a "toggle gutter" row (`Zb`), so the gutter shows and hides with the mouse alone, in both skins. Its
  keycaps follow the `keys` knob.
- Packages: `vimado` in the AUR, and a `.deb` for Ubuntu 24.04 and 26.04 on each GitHub release. INSTALL.md "Arch
  (AUR)" and "Ubuntu (.deb)"; `make test-package` builds and tests both in clean containers.
- `make install` and `make uninstall` (#824): vimado system-wide, with `PREFIX`, `DESTDIR` and `WITHOUT_FONTS`, from a
  tarball too. It adds "vimado" login entries beside awesome's, starts the session daemons with vimado only, and
  neither reads nor writes `~/.config/awesome`. `install.sh` stays the way to run a checkout. INSTALL.md "System-wide".
- `bin/vimado-awesome` (#824) starts awesome on its own tree's `rc.lua` with the session env, beside whatever is in
  `~/.config/awesome`. `bin/vimado <setup|tutor|theme|mcp|dmenu>` runs those scripts under one name, and
  `bin/vimado --version` prints the version. The scripts work through a symlink.
- vimado has a version, `0.1.0-dev` (#824): MCP reports it as `vimado_state.version` and `serverInfo.version`. How it
  relates to `vimado.api`'s own, and what a release needs: CONTRIBUTING.md "Releases".
- `help ai` and `help adr [n|words]` (#821): `docs/ai.md` joins the docs, and the palette opens the
  architecture decision records on the orphan `docs/adr` branch (local first, then `origin/docs/adr`) by number
  (`12`, `0012`) or title words; `help adr` lists them with their front-matter status. git runs async, as argv,
  no shell; a checkout without the branch, without git or without a repo lists none, no error. Opens in the
  `docs` viewer. The docs spec now fails on a `docs/*.md` file that is neither listed nor excluded.
- The config reference, [docs/CONFIG.md](docs/CONFIG.md) (#815): every `config.lua` key with its type, accepted
  values, default and guide link, generated from the code and checked by `make check`. `help config [key]` opens it
  from the palette, agents read it as `vimado://docs/CONFIG.md`; `docs/CUSTOMIZING.md` stays the guide.
- `install.sh --undo` (#824): removes what it installed and what vimado generated, only while it is still vimado's; what you
  edited is kept and listed. The per-user part is a command of its own, `bin/vimado-setup [--undo] [-n]`.
- `:delmarks` (#807): the palette's `delm` / `delmarks` drops letter marks, as vim's (`delm a`, `delm a-d`,
  `delm abc`, a mix, and `delm!` for every mark); a bare `delm` lists the set letters with their line to pick
  from, the `'` list drops a deleted one, and a deleted mark stays gone across a restart.
- Letter marks and the marked flag survive a restart (#806): `m{a-z}` and `c.marked` (client mode `m`) are
  kept in the document (`vimado/docstate`, optional fields, so older files still read) and restored at startup;
  a letter or flag whose client went during the restart is dropped. `list_windows` reports each window's
  `mark` (its letter marks) and `marked`.
- The gutter runs the full height (#790, design FullGutter 1A): while the side gutter shows, the top-left corner
  (top-right with `gutter_side = "right"`) is its head, gutter-wide and bar-high, in the gutter's ground with the
  launcher's 22px mark (click: the launcher), a line's rule under it and the gutter's keyline from the screen's top.
  The bar starts at the gutter's edge, its edge rules and gradient with it. With the gutter hidden (`Zb`,
  `gutter = "auto"` with one line, `false`) and on a portrait screen the bar runs full width, the launcher its
  first cell. In zen a hover on the top edge, the side edge or the corner reveals bar and gutter together. Both skins.
- Compact layout cell and mode chip (#791, design FullGutter 3B / 4B): the bar's layout cell is the glyph alone (6px pads,
  at least `hit_min` wide; the tooltip names the layout and its key); clicks step as before. The mode chip reserves its
  word plus four pending keys (longer: `…` and the last three) on tighter pads, and a macro recording is an `@a` badge
  in the urgent ink instead of `rec @a`.
- Crowded line (#768, design BarSpace 3A): past their 56px floor the bar tabs' chips go glyph-only from the tail
  (the app glyph and the minimap label, the name in a tooltip, mark and urgent kept) before any fold into `+n`. A
  click on `+n` opens a drop list of the folded clients under the bar (glyph, name, mark; click focuses), `+n`
  filled in the ink while open; it used to focus the next folded client. 12 clients on a line read at 1280 px.
- nahui's bar while the gutter shows (#769, epic #762): no `sys` cell (the gutter's section is the one monitor, and
  the bar's stops polling), the `Mod+r launcher` hint is one launcher glyph (click: the launcher; tooltip `Mod+r`),
  side padding 8 -> 6px on the cells it covers. Gutter hidden, or no `sys` in the gutter: today's bar.
- Bar minimap (#767, epic #762): while the gutter hides, the bar's taglist is a deck of cards, the viewed line on
  top with its clients as 13px pieces, earlier lines peeking out on its left and later ones on its right as
  numbered slivers (a closed fold its range). Paragraph ink on the top edge (manga; nahui a gap between paragraphs),
  urgent lines in the urgent border colour, a mark's badge on its sliver. Click a card to view its line, scroll to
  step lines. With one line it is one card.
- The bar's launcher, clock, tray and palette / osk / keyboard-layout buttons move into the side gutter while it
  shows (#766, epic #762): the launcher above line 1, the rest in a foot block (the tray one column of 16px icons,
  the clock `%H` over `%M` with the day under them), back in the bar when the gutter hides (`Zb`, `gutter = "auto"`). An item moves only
  while both `wibar.*` and `gutter_sections` list it; the default `gutter_sections` now lists them. Both skins.
- Auto gutter (#765, epic #762): `gutter = "auto"` shows the gutter on a screen with two or more lines that hold
  clients (an empty line does not count) and hides it with one, per screen. `Zb` (or the bar's `▮` cell) flips it
  on that screen and pins the choice (the cell in the theme accent); the next `Zb` goes back to auto when auto
  disagrees with the pin, else flips and pins again. `true` / `false` keep today's every-screen toggle.
- TUI first docs (#713, ADR 0031, epic #714): a README paragraph and a "TUI first" section in
  docs/CUSTOMIZING.md naming the knobs and keys that serve it.
- Line titles from terminals (#730, ADR 0031): a line not named with `t r` or `line_rules` whose master is a
  `terminal` reads its program (`1 nvim`, `1 ssh garden`) or its prompt's cwd (`1 ~/src/x`) in the bar, the
  palette and the MCP tools, not `1 kitty`; named lines stay. `terminal_names = false` keeps the class.
- Raised cells (#735): a floating client's minimap cell is lifted like the client on screen, manga a 2px
  ink offset, nahui a hairline echo in the cell's ink, at its mod+j place. Docked, maximized and fullscreen clients stay flat;
  `layers = false` turns it off. The MCP widget tree marks them `^`.
- Ghost cells (#738): a line's minimized clients keep a dashed, faded minimap cell at their place in the
  gutter, both skins; a click restores one, a middle-click or long press opens its actions. `t r` with
  several minimized clients picks one in the palette instead of restoring one blindly. Cut clients stay in
  registers, unchanged.
- GUI clients as insets (#712, ADR 0031): a 5px tone mat round every client that is not a terminal
  (manga screentone, nahui hatch), a hairline border unfocused, a toned bar chip and minimap cell;
  fullscreen and maximized clients drop it. `insets = false` turns it off; `insets.terminals` names
  the terminal classes. See [docs/THEMES.md](docs/THEMES.md#insets).
- Client layers (#733, epic #731): floating clients lifted (manga a hard ink offset, nahui a hairline echo;
  deeper ontop) with a rule under the title, sticky clients pinned with a folded top-right corner and the
  sticky glyph on their bar chip; fullscreen and maximized clients drop both. On somewm the lift is a
  notchless block (no client shapes there). `layers = false` turns it off. See
  [docs/THEMES.md](docs/THEMES.md#layers).
- Float layer keys (#736, epic #731): `^H` `^J` `^K` `^L` move and `M-h` `M-j` `M-k` `M-l` resize the focused
  floating client without client mode (globals `mod+ctrl+hjkl`, `mod+alt+hjkl`); `^W tab` focuses the other layer
  (tiled / floating), `^W f` / `F` cycle the floating clients, `^W s` / `S` the sticky ones, `^W g` / `G` gather
  strayed floating clients into the workarea (`G`: from every screen), `^W z` hides or shows the line's floating
  clients, kept across a restart. The vanilla preset drops the four moves (its `mod+ctrl+hjkl` stay).
- Pin and unpin as verbs (#737, epic #731): `^W P{motion}` pins the clients a motion or text object covers
  (`^W P iw` the focused one), `^W PP` the cursor line: they leave the line's words for the pin board (sticky).
  `^W U` unpins the focused sticky client after the cursor's word on the line, as `a` places a launch; `u` undoes
  both, `.` repeats them. Client mode's `s` and the client menu's sticky toggle unpin the same way, and moving a
  pinned client with the insert keys' picker unpins it. The palette's windows list marks sticky clients (`▪`,
  hint `sticky · class`) and drops their `mod+n` keys.
- The pin board (#734, epic #731): sticky clients get one row above line 1 in the gutter's minimap, the same
  on every line and gone while nothing is pinned, both skins: a dog-ear heads it, each cell carries one. A click
  focuses the client, a middle-click or long press opens its actions, marks show as on any cell, and dragging a
  cell onto a line unpins it there, after the line's last focused client (`u` undoes). Scratchpads stay off it.
- Terminals named by their program (#710, ADR 0031): a `terminal` window's title (kitty's command line or
  cwd) names it in the minimap (`vi`, `ht`, `@g` for `ssh garden`, `$` at a prompt), the focus tab
  (`nvim · file.lua`), chips and the palette's windows list, with the program's glyph. `minimap.labels` takes
  `{ program, label }` rules; `terminal_names = false` turns it off.
- `terminal_cwd` (#711, default `true`): `mod+enter` and the launch `t` role open the terminal in the focused terminal's foreground process's directory (`/proc`), in `$HOME` over anything else. The directory goes as argv (`:term cmd` too; `--directory` for kitty, `--working-directory` for foot and alacritty, a `cd` wrapper otherwise).
- Shell ex commands in the command palette (#709, ADR 0031): `!<command>` runs a line by `sh -c`, detached,
  and toasts its first lines and exit status; `term <command>` runs it in a new `terminal` placed after the
  cursor's word. `tab` completes from `$PATH` and a command history. Knobs: `palette.shell` (on),
  `palette.launcher_run` (off: `mod+r` runs text that matches nothing, as awesome's prompt did).
- `minimap.cols` knob (#704): the gutter minimap's cells per row (1 to 8, default 3, so nothing changes by
  default). The slot cap, the cell rects and hit test, and the gutter's width follow it, both skins.
  With `line_names = "named"` a wider gutter shows longer names (#704).
- `gutter_side = "left" | "right"` (#706): the side gutter on the screen's right edge, both skins, every head; the
  strut, ink edge, zen's edge hover, edge tabs, docks, registration marks and wallpaper desk follow. Portrait keeps
  it at the bottom.
- Bar tabs (#701, ADR 0030), both skins: tiled clients drop their titlebars and the bar's middle is a row of
  tabs. The focused client's tab takes the rest of the bar as its inlaid titlebar (glyph, property glyphs,
  `app · title`, mark, `– □ ×`); the others are chips (name, `×` on hover) that shrink, then fold into `+n`. A
  click on a chip focuses it, the focused tab ignores one; long press or middle-click opens the actions. Each
  tab is one vimado/draw canvas (#697). Floating clients keep their titlebar.
- vimado's on-screen keyboard on somewm (#467): `Zk`, the palette's `osk` row and the bar button show it there too; its
  keys type into the focused Wayland client and a mode's grabber (`compat.fake_key`). wvkbd 0.21 loops on somewm.
- `cells` knob (#655): polled cells of your own, `{ name, command = argv | fn = function(ctx), interval, parse }`,
  placed by name in `wibar.left` / `center` / `right` and `gutter_sections` and drawn with vimado's look on both skins
  (a level sparkline in the bar). Each run shows in MCP's `vimado_widgets_state`; a raising `fn` or `parse` keeps the
  last value, toasted once.
- Bar slots (#650): `wibar.left`, `wibar.center` and `wibar.right` list the top bar's cells in order, one set for
  both skins: built-in ids (`launcher`, `aux`, `taglist`, `layout`, `mode`, `reg`, `hint`, `tasks`, `ctls`, `sys`,
  `tray`, `palette`, `osk`, `kbd`, `agent`, `ai`, `clock`) or your own `function(ctx)` returning a widget. Add,
  drop and reorder cells; the defaults draw the bars as before. An unknown or repeated id refuses the config; a
  raising builder leaves its slot empty, toasted once.
- `gutter_sections` knob (#652): the gutter's sections in order, `"taglist"`, `"sys"`, `"player"` or your own
  `function(ctx)` returning a widget (`ctx`: `screen`, `orient`, `skin`, `size`), in the left column and the portrait
  bottom bar. `minimap.labels` takes `function(ctx)` entries among its rules and `minimap.marks` a `function(ctx)`
  (`ctx.client`, and `ctx.mark` for marks). A raising builder leaves its section out; a raising label or mark
  falls back to vimado's; each toasted once. `gutter` stays the boolean it was.
- `notifications` knob (#654): per-app `rules` (match `app`, `title` pattern, `urgency`; first match sets
  `preset`, `ink`, `timeout` or `ignore`) and a `template` per skin, `fn(ctx)` returning the toast's widget or `nil`
  for vimado's own. On awesome 4.3 and somewm; a raising template falls back to vimado's toast, toasted once.
- `modes` knob (#656): whole user modes. A name maps to `{ label, enter, timeout, keys }`: a keytable of your
  `{ label, run [, exit] }` actions, entered from a combo or a key path under normal mode, with the keyhint, the
  mode chip and the palette's `modes` section like vimado's own; Escape and `timeout` leave it. A clashing `enter`
  is skipped and toasted (ADR 0016).
- `init` knob (#649): a list of functions, each `fn(ctx)` run after setup on every start and restart; where a
  module's subscriptions go. A raising one is logged and toasted once, the rest still run.
- `rules` knob (#657): raw awful rules appended after vimado's own and `client_rules`, for callbacks and properties
  `client_rules` refuses. Unvalidated beyond their shape; every function in them runs through the new `vimado/guard.lua`
  (a raising one is skipped, toasted once per site).
- A modular config (#648): `config.lua` can `require` its own modules from the config dir
  (`require("mine.bar")` loads `~/.config/vimado/mine/bar.lua`), and `reload_on_save` restarts on a save to
  any module it required. `vimado.*` always resolves to vimado's own modules (ADR 0029).
- Themes `nahui-aero` (light, Frutiger Aero glass) and `nahui-vaporwave` (dark, sunset pink and cyan) (#512),
  from the Cool Chess design system, each with its own wallpaper: the meadow and the sunset. Text holds 4.5:1;
  kitty, GTK, Qt and Onboard themes come with them. `{ day = "nahui-aero", night = "nahui-vaporwave" }` pairs them.
- Close several clients at once (#595): visual `^W c` closes the selection (clients or lines), the operator
  `^W C{motion}` the clients a motion or text object covers (`^W C ip`, `^W C j`, `3^W CC`, `.` repeats it), and
  the palette's `g/pat/close` the matched lines' clients. More than one asks "close N clients?" first: `enter` or
  the same key again closes them, `esc` backs out; `^W c` on one client stays instant. Frozen clients are thawed
  first; `u` restores only the lines that went.
- Window controls on the bar (#517): the focused client's maximize and close (`□ ×`; nahui a square and an ×
  pictogram) after the tasklist (nahui: after the title), on the focused client's screen only. Their width is set
  aside before the tasklist's overflow plan, so they never shrink or fold; each is at least the density's hit width.
  A titlebar-less focused task drops its own `×`. Right-click or a long press: the client's action list.
- `long_press = "auto"` (#575): a held button 1 (500 ms) on the chrome acts as its right click, so a finger
  reaches the desk menu, a tag's toggle, the previous layout, a client's action list and the titlebar resize.
  On by default for `density = "touch"` and `"tv"` only; there a tap acts on release. `true` / `false` force it.
- `keyhint = { show = "palette", timeout = 600 }` (#511, opt-in): a mode or sub-state that holds with no key for
  `timeout` ms opens the command line on its keys, as `?` does. Enter runs the key in the mode, Escape returns to it.
- A docked client (`z p`, ADR 0028) shows the `docked` property glyph (#651) in place of `floating`: manga `⊏`,
  nahui a panel-left pictogram, in the titlebar and a titlebar-less task. Its gutter piece has a wall on its left
  side. `titlebar.props` lists `docked` after `floating`; a `props` list of your own needs it added to show it.

### Changed
- The palette finds the power dialog by `power`; before, only the desk menu and `ZQ` led to it.
- `bin/capture-ui.sh` loads the checkout's own `fonts/`, so captures look right before `install.sh`, and it names
  `hostname` (Arch: `inetutils`) when that is missing.
- The Ubuntu package names are checked against 24.04 and 26.04; the README's trial has an `apt` line.
- `install.sh` also names `nvim`, `less` and `xset` when they are missing: the default keys and the idle lock use them.
  INSTALL.md has one `pacman` line for all core programs.
- `bin/vimado-somewm` loads its own tree's `rc.lua` (#824); `-c <file>`, first, names another. `install.sh`'s entry
  passes `-c ~/.config/awesome/rc.lua`: rerun `install.sh` if you keep an `rc.lua` of your own on somewm.
- A focus change on a framed inset no longer moves it (#812): the frame keeps its size and the wider focused
  border grows inward, the content shifting 1px as a client's own border does; the strips reuse their last
  rasters, so a focus change on a mat client is no longer about twice a plain one.
- The launcher mark is a drawn ビ (#848, design FullGutter 6), the first kana of ビマド, replacing manga's `▣`
  glyph and nahui's compass (and the panel-frame mark #799 drew in between) in the corner, the hidden-gutter
  bar launcher, nahui's compact launcher glyph and the portrait row. It is drawn, never set in a font (the mono
  faces have no katakana): manga strokes the body 3.5u (butt caps, miter joins, whole px at the drawn size) and
  fills the two ticks, in `launch-fg` on the viewed line's ink block; nahui draws four accent hairlines (1.75u
  round) from `vimado/lineicons.lua`. Both at `palette.px(22)`, scaling with density.
- A line switch that changes the ink no longer re-renders the wallpaper (#787): the SFX word's Japanese line, in
  the ink, is drawn in its own desktop wibox like the corner stamp (its antialiased edges can differ by up to
  3/255; the full mode, where it is paper, keeps it on the wallpaper). kitty's `vimado.conf` write and `SIGUSR1`
  are debounced like GTK and Qt (150 ms): a burst of switches reloads every kitty once, after the switch.
- The bar's taglist cell (the viewed line, while the gutter shows) keeps the width of the widest line title, capped at 24 characters and ellipsized inside, so a line switch no longer shifts the cells after it (#781).
- `gutter` now defaults to `"auto"` (#778, epic #762): a one-line session starts without the gutter, which shows once a second line
  holds a client. `gutter = true` keeps the old always-on gutter, `false` the always-off one.
- Mark letters are easier to see (#705). The gutter's minimap draws each one as a solid `task-mark` badge with a bold
  `task-mark-fg` letter, 11x12 px at normal density and scaled with it, cut off the cell it overhangs by a 1px
  `aux-bg` halo. The bar tabs, chips and the mark bubble (nahui titlebar, old tasklist) draw the same badge.
  New `task-mark-fg` token (paper; `fg-1` on nahui Paper and Vivid); `task-mark` on nahui Vivid and Vivid Light
  darkens to `#5c5cd3` so the letter passes 4.5:1, from design snapshot 1798009879-751c.

### Fixed
- nahui, rechecked against its design: the launcher mark shows once while the gutter is up; the layout cell has a
  tooltip; the focused tab's bracket and hatch run over its window controls; the palette's placeholder is readable,
  its rows have line pictograms and sentence case; the desk menu draws nahui's keycaps; the gutter's clock and folded
  widgets no longer wrap or clip at 32px; the tutor's panel is a raised card.
- nahui's small text on raised surfaces is readable in all six themes (5.1:1 or more, was 2.5:1 in nahui-midnight):
  desk menu headings, icons and line numbers, the toasts' time and source, the power dialog's head.
- manga's focused bar tab carries its underline, screentone and divider over the window controls.
- The palette's modes section, the key hint strip and the key help print punctuation keys as characters: `mod+;`, not
  `MOD4+SEMICOLON`, and `mod+:` for the palette, not `Mod+Shift+;`: the character shift types on your layout. Naming an unnamed line no longer shows an empty hint.
- The vivid themes no longer log a missing wallpaper at every start; they draw a plain ground.
- The empty line's card shows its whole hint at any DPI: at 100 dpi, among others, it was one pixel too narrow and cut
  "mod+r to launch" short.
- Toasts opened before the bars exist (the welcome, a config or startup error) appear below the top bar instead of over
  it. On awesome 4.3 every open toast now follows a change of the workarea.
- Closing the window of `bin/test-xephyr.sh` or the tutor thaws the programs that were frozen in it. Before, they stayed
  stopped until the next trial on the same display.
- A nested run (`bin/test-xephyr.sh`, the tutor) no longer acts on the machine around it. The power dialog's lock,
  suspend, reboot and shutdown name their command in a toast, a `power.*` of your own too (logout still quits the
  nested awesome). `kill <name>` lists and ends only the window's own processes, freeze refuses any other, and
  starting one no longer thaws what your real session has frozen.
- `Ctrl+Shift` on a nested window works while the vimado around it is in normal mode: that mode ends, so Xephyr gets the
  keyboard. Before, nothing happened and the next letters acted on your real windows.
- vimado tutor hides the step again whenever you release the keyboard in mid-lesson; the scores at the end stay.
- A nested run opens xterm where the `terminal` (kitty) isn't installed.
- `install.sh --undo` removes the fonts without diffutils, which Arch's base lacks (`sha256sum`, not `cmp`).
- vimado tutor asks for Ctrl+Shift first, Xephyr's own keyboard grab: without it the window manager around the
  window takes the keys it grabs (`mod+;`, `mod+j`), and the lesson's next ones (`x`, `dd`) act on your real windows.
  The step shows once the grab is held, and the line comes back when it is released (seen with `xprop`; without it
  the line stays). `bin/test-xephyr.sh` says the same in the terminal.
- A nested run (`bin/test-xephyr.sh`, the tutor) leaves your home alone: it no longer writes
  `~/.config/kitty/vimado.conf` or signals your kittys (only the ones inside it), sets no color-scheme with `-s`, and
  keeps its cache (launch counts, ex history) and vimado AI's history in a throwaway directory.
- A nested run loads the checkout's `fonts/` through a private fontconfig, so vimado looks right before `install.sh`.
- vimado starts on a system without a single font: awesome's missing-font warning fails on fractional point sizes, so
  they are rounded there, and the log says what to install.
- `bin/test-xephyr.sh` prints its smoke checklist, now up to date, only with the new `-c`.
- The integration suites no longer fail on a home that has none of vimado's files.
- A tap on the on-screen keyboard no longer closes the command palette (#805): a press over vimado's own keyboard
  (#464) is fed to it by hand, hold-to-repeat and the sticky mods intact, an external one (`osk.cmd`, wvkbd /
  Onboard, #466) has the grab dropped and the click replayed to its client, and the palette stays up. #763's close
  everywhere else is unchanged; external hold-to-repeat is not replayed.
- somewm builds a shell ex command's toast (`:!`) once its output is read, or a second after the exit if a
  child holds the pipe (`:!sleep 30 &`), never from the exit alone (#803): somewm reports the exit before the
  pipe's lines, so a fast `echo` toasted no output and lost its exit status.
- manga's corner launcher follows the line's ink again (#797): the gutter's 22px mark takes the ink like the
  bar's launcher and repaints on the ink bus, dropping its subscriber when a screen rebuild replaces the corner.
  nahui's compass is unchanged.
- Line switches with a framed (floating or sticky) GUI client are fast again (#770, #771): focus no longer
  rebuilds its four titlebars, a hidden client's resize and shape mask wait until it shows, and the lift's mask
  is rastered once per real change instead of once per resize.
- Line switches cost less again (#776): bar tabs (and every `draw.label`) measure a text once instead of on
  every relayout and paint, and a lifted client's frame strips keep their raster, so a line switch away and back
  copies them instead of drawing the frame again. Nothing looks different.
- A click or tap outside the command palette closes it without reaching what is under it (desktop, bar, gutter, clients), and the bar's palette button toggles (#763).
- nahui-paper's mark badge is visible on the gutter (#727): its `task-mark` fill darkens from violet `#b488e8`
  (2.42:1 on `aux-bg`) to `#9b75c8` (3.2:1); the `fg-1` letter on it stays above 4.5:1.
- Client mode's `K` / `J` on a tiled client (#753) no longer raise in `awful.client.incwfact` (arithmetic on nil):
  in fair, fairh, bsp, spiral, dwindle, max and scroll (no column factors) they do nothing; in the tile layouts a
  column tile has not seeded yet (a client just re-tiled or opened) is seeded as tile would, and a counted step
  stops at a 5 % share instead of driving a factor negative.
- A long press no longer logs awesome's "timer not started": the hold timer is stopped once, by gears (#752).
- somewm: tiled clients stop at a docked client and above an external on-screen keyboard (`osk.cmd`, wvkbd's
  exclusive zone) (#742). somewm reads no client struts: a dock holds its strip with an invisible reserving bar
  (`compat.client_strut`), and the gutter leaves every bottom reserve free (`compat.edge_reserve`), so a bottom
  dock or the external keyboard is no longer pushed off the screen. See [docs/THEMES.md](docs/THEMES.md#somewm-wayland).
- somewm: tiled clients stop above vimado's on-screen keyboard (#729). somewm reads no drawin struts, only bars in
  its frame, so the keyboard is a reserving bottom bar there (`compat.edge_strut`), and the somewm gutter (#435)
  leaves its band free instead of pushing it off the screen.
- nahui's bar gives the focus tab the room it wasted (#707): the `Mod+r launcher` hint shortens to `Mod+r`, then
  hides, while the tabs want more; an empty tray takes no cell; a chip centres its name in the room its hover `×`
  keeps (both skins), so its sides match.

### Breaking
- `titlebars_on_tiled` defaults to `false` (#701): bar tabs out of the box. `titlebars_on_tiled = true` brings
  back the titlebars on tiled clients, the old tasklist (nahui: the focused title) and the `ctls` cell.
- Themes `nahui-forest` and `nahui-forest-light` are `nahui-vivid` and `nahui-vivid-light` now (#520), "nahui ·
  Vivid" and "nahui · Vivid Light" in the pickers; the palette (Atelier Forest) is unchanged. An old id in `theme` or
  a day/night pair still loads, with a startup toast naming the new one; it goes in a later release. The kitty,
  GTK and Qt files are renamed to match: re-run `install.sh` to relink the kitty themes.
- The aux bar is the gutter now (#324): the `aux_bar` knob is `gutter`, `vimado_ui` takes `gutter`, `list_screens`
  reports `gutter`. An old `aux_bar` in `config.lua` or `setup{}` still works, with a startup toast naming `gutter`.
- rofi is no longer a dependency (#248). `mod+r`, the bar button and the desk menu open the
  installed apps in the command palette, ranked fuzzily and by launches (awesome's
  `menu_count_file`), in both skins; `shift+enter` runs the pick in the terminal; media `/` searches
  the mpd library there too. Keep rofi with `launcher_cmd = "rofi -show drun"`. The insert keys
  place the window of the process vimado spawned, and Escape is a plain cancel.
- One action, one key; a global is `mod` + its normal-mode key (ADR 0016, #220). `mod+<key>` runs
  `<key>` once from insert and goes back: `mod+j` / `mod+k` move a line, `mod+w h` focuses left,
  `mod+t` opens the tag leader, `mod+z` client mode. The `space` leader is gone and its actions
  have one home each: client mode moves to `z` (and gains `m` mark, `n` minimize, `z` freeze;
  maximize stays on `^W o`), `t r` / `t n` / `t{n}` restore, make a new line and view one
  alongside, `>{n}` / `>o` move a client, `r`, `enter`, `space`, `tab` and `backspace` are root
  keys, and `Z` holds `Zb` `Zi` `Zs` `Zn` `ZR` `Z^Q`. Dropped duplicates: `^W q` (`^W c` closes),
  `^W f` (client `f`), `^W space`, `^W m`, client `m` maximize, and `` ` `` (`'` jumps to
  marks and back). Old global → new key:

  | old | new | old | new |
  |---|---|---|---|
  | `mod+p` palette | `mod+:` | `mod+j` / `mod+k` focus | `mod+w w` |
  | `mod+shift+j/k` swap | `mod+w x` / `X` | `mod+h/l` master | `mod+w <` / `>` |
  | `mod+left/right` | `mod+k` / `mod+j` | `mod+esc` last line | `mod+backspace` |
  | `mod+u` urgent | `mod+g u` | `mod+ctrl+n` restore | `mod+t r` |
  | `mod+ctrl+o` new line | `mod+t n` | `mod+shift+o` to a new line | `mod+> o` |
  | `mod+f` fullscreen | `mod+z y` | `mod+m` mark | `mod+z m` |
  | `mod+n` minimize | `mod+z n` | `mod+t` on top | `mod+z t` |
  | `mod+shift+z` freeze | `mod+z z` | `mod+ctrl+space` float | `mod+z f` |
  | `mod+shift+c` close | `mod+w c` | `mod+ctrl+m` maximize | `mod+w o` |
  | `mod+o` next screen | `mod+w T` | `mod+ctrl+j/k` screens | `mod+g t` / `T` |
  | `mod+shift+p` pointer | `mod+w p` | `mod+b` gutter | `mod+shift+z b` |
  | `mod+i` keyboard layout | `mod+shift+z i` | `mod+s` help | `mod+shift+z s` |
  | `mod+shift+n` dismiss | `mod+shift+z n` | `mod+shift+r` / `mod+ctrl+q` | `mod+shift+z R` / `^Q` |

  Unchanged: `mod+r`, `mod+enter`, `mod+space`, `mod+tab`, `mod+1..9` (and with `ctrl` / `shift`),
  `mod+shift+m`, `mod+;`, the XF86 and Print keys. `modal = false` binds only the globals that
  complete an action. `keys` ids whose global is gone warn "no action"; `keys` now also maps a combo
  to a key path (`["mod+shift+c"] = { "Control+w", "c" }`) to bring one back
  ([CUSTOMIZING.md](docs/CUSTOMIZING.md#migrating-adr-0016)).
- Lines (tags) are dynamic and unnamed (ADR 0015, #222 #223 #224): a screen starts with one line;
  new line (`mod+ctrl+o`), send to a new line (`mod+shift+o`), `o` / `O`, a linewise put and
  `mod+shift+n` past the end add lines, and a line goes when its last client leaves (never the
  last one). A line is labelled by its master's class unless `:rename` named it. `dd` takes the
  line, `p` / `P` put lines back as new lines, `J` removes the joined lines, undo restores them.
  One ink for every line (`global_ink`). `tags`, `app_tags` and `tag_inks` are retired: a config
  that sets them loads, they are ignored with a notification. New knob `max_lines` (20). MCP
  `add_tag` / `delete_tag` act on one screen's lines; `list_tags` / `vimado_state` carry labels.
  `awesome.restart()` keeps the lines, their names, layouts and clients (#225). The gutter is the
  document's minimap: a row per line, a cell per client (master marked, focus lit, `+n` past
  three); click a cell to focus it. It widens by cells only (#226).
- The modal layer is on by default (ADR 0014): with `modal` unset, `mod+;` enters normal mode and
  `mod+shift+m` / `mod+shift+p` enter media / pointer mode. `modal = false` restores the previous
  keymap exactly.
- Themes renamed to the vimado design system ids: `paper` is now `manga-kami`, `night` is now
  `manga-yoru` (no longer Solarized Dark). The old ids fail config validation with the new name;
  there is no alias. (#20)

### Added
- LuaJIT gate (#450): `make check-luajit` (`syntax-luajit`, `lint-luajit`, `test-luajit`) lists what keeps vimado off
  LuaJIT; not part of `make check` yet.
- vimado runs on awesome 4.3 built on LuaJIT (#454): every integration suite passes there. `AWESOME=path` picks the
  build for `make test-integration*` and `make xephyr`. An unpatched 4.3 whose `awful.spawn` breaks on current GLib
  (`Gio.UnixInputStream` is gone) works too, on any Lua. Closed clients no longer stay in memory on LuaJIT.
- vimado starts on somewm built on LuaJIT (#455), such as the AUR `somewm-git`: somewm's raising `utf8` stub is no
  longer taken for the library, and `bin/vimado-somewm` refuses only plain Lua 5.1 / 5.2.
- Wallpaper rotation takes `recursive = true` (#460): images in subfolders, symlinked ones included, join the
  rotation; hidden files and folders are skipped. Off by default.
- Autostart (#458): XDG autostart entries (`~/.config/autostart`, `/etc/xdg/autostart`) start with the session
  through the new `vimado-autostart.target` (re-run `install.sh` to link it), and the `autostart` knob runs your
  own commands. Both start once per session, not again on a restart. On by default; opting out is in
  INSTALL.md. picom, nm-applet and the polkit agent still come from vimado's own units, not their XDG entries. The user manager's `XDG_CURRENT_DESKTOP` now
  ends in `:vimado`.
- somewm screenshots (#405): the Print keys capture with somewm's `awful.screenshot` (its own region
  picker: drag to select, `Escape` or right-click cancels) and copy with `wl-copy`. Needs `wl-clipboard`
  there. awesome 4.3 is unchanged.
- somewm lock (#404): the power menu's lock runs swaylock in the theme's colours (`vimado/lock.lua`
  `argv`), and `vimado-xss-lock.service` stays off on a Wayland session. Needs `swaylock` there. awesome
  4.3 is unchanged.
- somewm boot (#216): `vimado/compat.lua` routes notify, text sizing, the wallpaper and client rules to
  somewm's APIs (awesome 4.3 unchanged), and `make test-somewm` boots vimado to an empty desktop on its
  headless host and lists the widgets Clay refuses. Widgets themselves are not ported yet.
- vimado/draw (#387, ADR 0023 A): the drawing layer vimado's self-drawn widgets port onto. Each primitive (canvas,
  box, dot, rule, pictogram, spark) is a fit/draw widget on awesome 4.3, an imagebox over a surface vimado paints
  or Clay containers on somewm. The hard shadow under the palette, desk menu, OSD, power dialog and toasts
  draws through it; `make test-somewm` checks that Clay keeps every primitive.
- The top bar draws through vimado/draw (#391): the tasklist row (`row`, a new primitive), the agent dot, the
  nahui compass, tag marks and cpu sparkline. awesome 4.3 draws the same; under somewm both skins' bars
  draw whole, but there the manga tasklist has no `+n` fold (Clay offers the row no width to plan against:
  its tasks shrink, the overflow is cut). `make test-somewm` checks both skins' bars.
- The titlebars draw through vimado/draw (#392): the centred title (`centred`, a new primitive) and nahui's focus
  dot. awesome 4.3 draws the same; under somewm a real client's bars draw whole in both skins, but a title too
  long for its room is cut at a word on its first line, with no ellipsis (Clay wraps every text at words).
- The layout pictograms, line glyphs, sysmon values and the power scrim's screentone draw through vimado/draw (#394):
  `pictogram` for the layout switcher's, bar's and titlebar foot's pictograms and the tasklist / foot glyphs, `text`
  (a new primitive: a textbox that a new value only repaints, #255) for the gutter's cell values, a `canvas` under
  the power dialog for the screentone. awesome 4.3 draws the same; under somewm the nahui titlebar foot, the
  sysmon cells and the power dialog draw whole, but a folded cell's letter spacing is not drawn (Clay has no
  field for it).
- Under somewm the forest themes' gradient bars take clicks again (#420): Clay's hit test stops at a gradient
  fill, so vimado/draw's `bg` paints the gutter's and the nahui top bar's gradient into an image there (the bar's
  bgimage, which Clay hits through); minimap cells, tags and bar buttons answer clicks. awesome 4.3 keeps the
  gradient bg and draws the same.
- Toasts and the MCP notification log work under somewm (#398): a `request::display` handler builds vimado's toast
  (head, meta, ✦ title, ☛ actions, frame and vimado/draw shadow) as a `naughty.layout.box`, inset below the wibar;
  `list_notifications` fills from naughty's `added` / `destroyed` signals, D-Bus toasts included. Callers of
  `naughty.notify` (agent toasts, macros, scratchpads, tutor, day/night) go through `compat.notify`. awesome 4.3
  draws the same toasts, pixel for pixel; under somewm a coloured run is its own textbox (Clay draws one run per
  textbox) and the head's letter spacing is not drawn.
- vimado AI's chat (status dot, message avatars, auto-tag dots) and bar pill draw through vimado/draw (#396): dots
  are `dot`s, an avatar a `canvas`, and the pill measures its label with `compat.preferred_size`. awesome 4.3
  draws the same; under somewm the chat and the pill draw whole in both skins, the dots centred in their rows.
- The sidebar's minimap cells and player draw through vimado/draw (#393): the cells are a `canvas` whose labels paint
  through `label` (a new primitive: a one-line text in a canvas, which somewm's textbox can't draw), the rotated
  player a `row` as tall as its track. awesome 4.3 draws the same; under somewm the sidebar draws whole in both
  skins and a click on a cell reaches its client, except over a forest theme's gradient gutter, which Clay's hit
  test stops at.
- The command palette and the desk menu draw through vimado/draw (#395): their rules and the desk menu's dashed
  separators are `rule`s (a new `offset` starts the dash pattern), the desk menu's notch a `canvas` stacked over
  its frame, and the palette's query takes its columns from the measured search row instead of a layout of its
  own. The mark bubble and the keyhint panel measure through `compat.fit` (#412). awesome 4.3 draws the same;
  under somewm the palette (with its pick list), the desk menu, the mark bubble and the keyhint panel open and
  draw whole.
- somewm clients (#389): `make test-somewm` also runs `spec/somewm/clients.sh`: Wayland clients (kitty,
  gtk3-demo), MCP's read and act tools against them, and modal keys typed with `wtype`, checking that a
  global combo goes to a running mode's grabber (passthrough) and nothing typed in a mode reaches the client.
- Paragraphs with ink (#229, ADR 0020): a run of adjacent lines in one ink is a paragraph. `t p` starts one at
  the cursor line in a fresh ink (on a paragraph's first line it joins the one above), `t a{ink}` inks it, new lines
  join the cursor's paragraph, and viewing a line takes its paragraph's ink as the accent. `{` / `}` go to a
  paragraph's first / last line (linewise, so `d}` takes the rest of it) and `ip` / `ap` take paragraphs instead of
  runs between empty lines; `yap` `p` puts a paragraph back in its own ink. Inks survive a restart; MCP's tags
  report each line's.
- Line reorder (#230): `t i t` / `t i z` / `t i b` move the cursor line to the top / middle / bottom (vivid's
  `zt` / `zz` / `zb`), and the palette's `m <address>` is vim's `:m` (`m0`, `m$`, `m+1`, `m-2`). `u` undoes both.
- Line rules (#228): `line_rules` routes a new client to a named line by class, instance or role,
  making the line when it is missing (in the rules' order); `pinned` keeps it, `follow` views it.
  They replace the retired `app_tags` and `tags` (see docs/CUSTOMIZING.md, "Lines").
- Zen mode (#331): `Zz` (`mod+shift+z z`) hides the wibar, the gutter, the idle keyhint and the wallpaper stamp;
  clients keep one slim title strip. A hover on the screen edge or any modal mode reveals the bars over the clients.
  Global or per line, top or bottom strip: the `zen` knob ([CUSTOMIZING.md](docs/CUSTOMIZING.md)); kept across a
  restart.
- `docs/KEYBINDINGS.md`'s key tables are generated from the keytables (#272): `make gen-keys` rewrites them,
  `make check-keys` (in `make check`) fails on drift. Entries take optional data-only `doc` / `row` fields.
- vimado AI's chat key is a normal-mode key now (#213): `ga` toggles it and `ai.keybinding` (`mod+g`) is its global, so
  it reaches the `keys` knob, the keyhint and `list_keys`, and works while a mode holds the keyboard.
- Middle-click on a tasklist task or a gutter minimap cell lists that client's actions in the palette (#323): toggle
  floating, sticky, on top, maximized; move to a line (or a new one); freeze / thaw; mark; client mode; close. On a
  `+n` task or cell it lists the folded clients first. The `client_actions` knob picks and orders them, or `false`.
- Vim command-line editing in the palette's search box (#250): a caret (the design's blinking ink
  `▌`) moves by char and by word (kana, kanji and punctuation are words of their own), and
  `ctrl+w` / `ctrl+u` / `ctrl+k` / `alt+d` delete mid-query; `ctrl+r {reg}` inserts a register's
  window titles, `shift+insert` the primary selection. Also in the launcher, `/` and `t c`.
- Closer to vanilla awesome (#269): `^W enter` (`mod+w enter`) swaps the focused client with the
  master; desktop scroll steps through lines (down: next); `keys = require("vimado.keys.vanilla")`
  brings back awesome's stock client and layout keys; KEYBINDINGS lists the combos that differ.
- vivid's tag mode, part 2 (#219): the line's own edits under `t`: `t c` rename (the palette's
  `rename` row), `t i{n}` / `t i j` / `t i k` move the line (vim's `:m`; the jumplist follows),
  `t v` pin a line against volatility (kept across restart), `t e c` / `t e n` / `t e w` explode
  it by class / title / client. Moves and explodes undo with `u`.
- Key hints (#220): `keyhint = { show = "timeout", timeout = 600 }` shows a panel of every key of
  the mode or sub-state, in columns, when no key follows (which-key style); `{ show = "key",
  key = "F1" }` toggles it. `?` in any mode opens the command palette on that mode's keys, as
  runnable rows. MCP `vimado_state.modal` gains `once`.
- vivid's tag, screen and client modes, part 1 (#218): a `t` tag leader in normal mode (layouts by
  letter, gap, master fill policy, tag / other tags to the next screen), `g>` / `g<` swap every tag
  with the next / previous screen, and client mode gains a `g1`-`g9` grid, maximized horizontal /
  vertical, fullscreen, ontop, below, sticky, opacity, titlebar, re-apply rules and an info toast.

- One keybinding source (ADR 0014): the global keys are derived from the mode keytables
  (`vimado/bindings.lua`); every former global also has a mode key, most under normal mode's `space`
  leader (`vimado/modes/normal/desktop.lua`). The global keys keep working while a mode holds the
  keyboard. The new `keys` knob rebinds an action's global or drops it (`false`) by its description.
  MCP `list_keys` records gain `modal` (the mode keys of the same action), and `vimado_state.modal`
  help rows gain `global`.
- Visual mode (#160): `v` selects clients, `V` lines (viewed together), as `c.marked`; motions, text objects and
  `space` shape it, `d` / `x` / `y` / `c` act on it through `cmd.operate`.
- Client search in normal mode (#193): `/` opens the palette scoped to windows and jumps to the pick;
  `n` / `N` repeat the last query forward / backward, wrapping across lines.
- Letter marks in normal mode (#164): `m{a-z}` marks the focused client, `'{a}` / `` `{a} `` jump to it across
  tags; the letters show as a `task-mark` bubble on its task and in the nahui titlebar.
- `vimado_state.modal` (MCP read tier, #163): the running mode, pending keys, count and the keys on offer;
  absent when no mode runs. MCP `kill_window` thaws a frozen client before closing it.
- Pointer mode on the modal layer (`mod+shift+p`): a recursive 3x3 grid in `mode-pointer`, `u i o / j k l / m , .`
  narrow into a cell, `space`/`enter` left-click, `r` right-click, `esc` restores the pointer (#166).
- Media mode on the modal layer (`mod+shift+m`): seek, volume, random/repeat, play, next/prev and a rofi library
  search over mpd, through argv builders in `vimado/media.lua` (#165).
- Freeze/thaw a client (#169): `mod+shift+z` (and its palette row) SIGSTOPs/SIGCONTs the client's process, to
  park a heavy app. Frozen clients get a dashed `client-border-frozen` border and the word `frozen` in the
  titlebar. Clients sharing a pid freeze together; awesome and the session daemons are refused. Thawed on
  unmanage (last window of the pid) and on awesome exit and restart. Not offered to MCP `send_keys`.
- Themes `nahui-forest` and `nahui-forest-light` (vivid's vital, Atelier Forest) and the `mode-*`,
  `client-border-frozen` and `task-mark` tokens, from design snapshot 1795752821-9bbc; kitty, GTK and
  Qt files generated for both. The forest bars get vital's top-edge gradient (`wibar-edge` token)
  while a client on the screen has focus. (#158)
- The forest side bar gets the same edge gradient from the screen edge (`wibar-edge` into `aux-bg`). (#180)
- Qt theming (#137), opt-in: `qt = true` themes Qt 6 apps through qt6ct from the theme and the tag ink
  (`vimado/qt.lua`): a colour scheme with all 21 QPalette roles per group, so item views keep the
  theme's surface instead of turning black, and `qt6ct.conf` (Fusion, `Inter 10`). Needs qt6ct and
  `QT_QPA_PLATFORMTHEME=qt6ct` uncommented in `~/.config/environment.d/90-vimado.conf`. Open Qt windows
  repaint about 3 s after a tag switch (qt6ct's debounce). Your own qt6ct files are kept. See
  docs/CUSTOMIZING.md#qt.
- GTK theming (#41): `gtk = true` (default) themes GTK 3 and libadwaita apps from the theme and the
  tag ink. GTK 3 uses two theme slots (`vimado-a`/`vimado-b`) flipped through the new
  `vimado-xsettingsd.service`, enabled by install.sh, so open windows follow the ink live. libadwaita
  reads `~/.config/gtk-4.0/gtk.css` at start only. vimado writes `~/.config/gtk-{3,4}.0/settings.ini`
  and `gtk-4.0/gtk.css` only while they carry its marker line; your own files are kept. See
  docs/CUSTOMIZING.md#gtk.
- Power after idle (#141): `power.blank` turns the screen off with DPMS (default 900 s; skipped
  on a server without DPMS), `power.suspend_after` runs `power.suspend` that long after the idle
  lock (default 0 = never; needs vimado-xss-lock.service), and `power.critical_action` acts at the
  critical battery crossing after a 60 s grace. **Its default is `"suspend"`: before, a critical
  battery only toasted**; set `false` to keep that. Nested vimado never acts. See docs/CUSTOMIZING.md.
- Screenshot keys: Print = region, `shift+Print` = focused window, `mod+Print` = whole screen. Each
  saves a PNG to `Screenshots/` in the pictures dir (`$XDG_PICTURES_DIR`, else `~/.config/user-dirs.dirs`,
  else `~/Pictures`), copies it to the clipboard and toasts the path. `screenshot_cmd` is now unset by
  default and replaces Print's action only: a config that still sets it keeps its command on Print and
  skips the save and the toast; remove it to get the new behaviour. (#140)
- `file_manager` knob (default `thunar`): a "Files" entry in the desk menu, the command palette and
  the launcher fallback; `install.sh` prints the `xdg-mime` line for `inode/directory`. (#138)
- MCP control of the live session (`config.mcp`, off by default): a per-user socket that
  `bin/vimado-mcp` bridges to stdio, with tools in tiers (`read`, `act`, `screen`, `danger`) that
  `mcp.allow` grants; only `read` and `act` are on by default. The `read` tools withhold window
  titles and the player's track (they say `withheld`) unless the `private` tier is granted.
  See docs/mcp.md. (#90, #118)
- An agent cell before the clock shows when an agent can drive the session and what it is
  doing (listening, connected, acting, denied, error); act calls flash the window's border,
  danger calls and refusals toast. (#93)
- MCP tools for developing vimado: `vimado_log`, `vimado_tokens`, `vimado_contrast`,
  `vimado_widget_tree`, `vimado_widgets_state`, `list_keys`, `list_rules`, `session_state`
  (`read`), `list_notifications` (a default-off `private` tier), `set_screen_size` (a `dev`
  tier served only in a nested session), docs and tokens as MCP resources, and error log lines
  pushed to connected agents (`logging/setLevel`). (#91)
- MCP `add_tag` / `delete_tag` (`act`): add a tag or delete an empty one live, on every screen;
  later tags and `app_tags` routing move down an index. Restart reverts. (#91)
- MCP `vimado_ui` opens the layout switcher and the OSD card; `vimado_notify` takes a preset
  (low, normal, critical), up to 3 actions and an icon name. (#91)
- MCP `vimado_restart {overlay?}` (`dev`): restart a nested session with theme, density, tags
  and other restart-only looks layered over `config.lua`, which is never written. (#91)
- MCP `spawn_test_client` and `send_keys` (`dev`): dummy windows with a chosen class, and
  keybindings run by combo through their callbacks (no X input; launcher, media and quit
  refused). (#91)
- MCP `screenshot_diff` (`dev`): compare a capture with a `docs/screens` baseline or an
  earlier snapshot; returns the changed fraction, and the diff image when `screen` is granted
  too. (#91)
- The **nahui** skin: the themes `nahui-midnight` and `nahui-paper` (the id prefix picks the
  skin) bring its own top bar (no tasklist), titlebars, one accent instead of per-tag inks, and an
  8px screen edge. (#32)
- Battery: a `bat` cell (side bar in manga, the bar in nahui) on machines with a battery, and a
  toast at `battery.low` (15 %) and a critical one at `battery.critical` (5 %), once per
  crossing, while discharging. Read from sysfs; no upower. (#84)
- Keyboard layout: with more than one xkb layout loaded (`setxkbmap -layout us,es`) the bar names
  the active one before the clock; click it or press `mod+i` for the next. (#82)
- Power dialog: a **suspend** button (`power.suspend`, default `systemctl suspend`), also in the
  native launcher's power menu. (#86)
- Lock after idle: `power.idle` (default 600 s) sets the X screensaver timeout, which
  vimado-xss-lock locks on; `0` turns it off. (#85)
- A notification at startup when another daemon (dunst, mako) owns
  `org.freedesktop.Notifications`; `warn_notify_owner = false` silences it. (#78)
- `density` (`normal`, `touch`, `tv`): bar height, hit targets, chrome font, gaps and borders. (#26)
- Keys: `mod+ctrl+n` restores a minimized client, `mod+tab` focuses the previous client,
  `mod+left/right` and `mod+esc` view the previous/next and the last tag, `mod+ctrl+j/k` focus the
  next/previous screen, `mod+o` moves the client to the next screen, `mod+t` keeps it on top.
- Floating rules for prompts and small tools (pinentry, `pop-up` windows, Arandr, Blueman,
  nm-connection-editor, sxiv, xmessage); dialogs and pinentry open centred.
- manga: a 3px ink frame around the desktop, and screentone on the power dialog's scrim. (#30)
- nahui: its own wallpaper (the theme's gradient under a 4 % grain, or your image full bleed in
  colour) with no SFX, screentone or print marks; an empty tag reads "Nothing here yet."; the
  power scrim is 45 % black. (#32)
- Media, brightness and Print keys: volume up/down/mute share the vol cell's pamixer/amixer path
  (`vimado.widgets.volume.change`) and refresh it; play/next/prev drive mpc or playerctl;
  brightness uses brightnessctl; Print runs the new `screenshot_cmd` (default maim + xclip).
  They show in the keybinding help and the command palette under `media`. (#80)
- Volume and brightness OSD: the volume and brightness keys show the new level (or mute) in a
  skin-styled box at the bottom centre of the focused screen for 1.5 s; nothing shows without
  brightnessctl or a backlight device. (#83)
- Session daemons as systemd user units in `systemd/user/`: polkit agent, xss-lock + i3lock (the
  lock button now locks, #77), udiskie, opt-in picom (#81) and nm-applet, under
  `vimado-session.target`. vimado imports the X env into the user manager via `bin/vimado-session.sh`;
  `install.sh` links and enables them (`--no-units` to skip). (#40)
- Vendored Inter Tight, Inter and JetBrains Mono (nahui fonts) with licence texts; licence texts for
  Darumadrop One, Yusei Magic and Iosevka Charon; `docs/ASSETS.md`; `make check-assets`;
  `install.sh` installs all shipped faces and prints package hints for missing programs. (#39)
- `mod+u` jumps to the urgent client. (#22)
- Urgent clients get a `border_urgent` border; the focused client keeps `border_focus`. (#22)
- Tags holding an urgent client are drawn in `danger` on `danger-soft` in the top bar and the
  gutter. (#22)
- Six manga themes: `manga-kami` (default), `manga-yoru`, `manga-yami`, `manga-kuro`,
  `manga-shiro`, `manga-sakura`, generated from the design system's tokens.json into
  `vimado/tokens.lua` (`make gen-tokens`, `make check-tokens`). (#20)
- kitty theming: one colour-only `kitty/vimado-<theme>.conf` per theme (`make gen-kitty`, `make check-kitty`,
  part of `make check`), and a WM-written `~/.config/kitty/vimado.conf` whose cursor follows the tag ink
  (reloaded with SIGUSR1; `kitty = false` turns it off). install.sh links the themes into
  `~/.config/kitty/themes/` and seeds `vimado.conf`. (#38)
- `vimado/tokens.lua` also keeps the unblended `rgba` of translucent tokens, for consumers that blend over
  another ground than `bg`. (#38)
- The manga bar tasklist follows the design's Tasklist card (#322): text centred; the focused task shows the class
  only (its titlebar has the title) and no longer fills the bar; other tasks show the window name, or the class, cut to
  `tasklist.max_chars` (new knob, default 12). A crowded line shrinks tasks to a minimum width, then folds the rest into
  a `+n` task (click: focus the next folded client). A client with its titlebar hidden carries its property glyphs and
  a close button on its task.
- Client titlebars follow the design's Client card (#321), in both skins: the top bar shows only the window title,
  centred (manga keeps `– □ ×`; nahui its focus dot and `Mod+N`), and the foot shows class · layout and the property
  glyphs (`★`/crown for the tiled master, then floating, sticky, on top, maximized, fullscreen, frozen, marked,
  scratchpad, agent). nahui gains the foot. `titlebar.props` (new knob, default all) picks which glyphs show.

### Changed
- The bar's layout cell (manga) is as wide as the widest layout's glyph and name, its own centred (#674), so a
  layout change repaints that cell only; its natural width moved the mode chip and the tasklist, and the whole bar
  was relaid out and repainted (`layout_toggle` / `layout_cycle` 18 -> 6.6 ms in `make bench`).
- A tag switch repaints the top bar, the gutter and one titlebar once each; the gutter and every client's titlebar
  used to repaint in full (#524): the wallpaper is set again only when it changes (its "DESK" stamp is a window of its
  own now), hidden clients' titlebars wait until they are shown, and the new line's client gets the focus first.
  A wallpaper another program sets (`feh`) now stays until vimado's own changes.
- A client has one titlebar (#522): the property glyphs sit on the left of the top bar and the foot is gone, with its
  class and layout (the top bar shows the layout). `titlebar.foot = true` brings the foot back, glyphs included. The
  bar repaints only when its title, focus, ink or glyphs change, so a layout switch no longer redraws every client's.
- The titlebar's `M` badge, its frozen word and the foot's `● master · <layout>` and title are gone: the foot's glyphs
  replace them. A maximized or fullscreen client no longer also shows the floating glyph. (#321)
- The gutter's minimap no longer grows wide (#325): a line's cells wrap to 2 rows of 3, then five
  cells and `+n` (`minimap.rows`; `1` is the old single row); a one-character label or class
  initial is set larger; a client's mark letter shows on its cell's corner (`minimap.marks`).
- The gutter's cells cost less idle CPU (#255): cpu, mem and net read `/proc` in-process on one
  shared tick instead of spawning `cat`, `free` and `bin/net-rate.sh` (removed); a hidden gutter
  (`Zb`, `gutter = false`) stops its cells and the player polling; an unchanged track no longer
  redraws the bar; a new side bar value repaints its cell instead of laying out the whole bar; vol
  re-reads every 5 s (was 3; vimado's own volume keys still re-read at once).
- Keymap follows the vimado contract (muscle-memory change): (#22)
  - restart awesome: `mod+ctrl+r` → `mod+shift+r`
  - quit awesome: `mod+shift+q` → `mod+ctrl+q`
  - maximize: `mod+m` → `mod+ctrl+m`; `mod+m` now toggles the client's mark
- `theme.lua` reads the spec's role tokens: e.g. empty tags, unfocused and minimized tasks take
  their spec shades, and marked clients get a violet border instead of red. (#20)
- kitty in manga themes uses the bundled Iosevka Charon Mono: the WM-written `vimado.conf` now sets
  all four font keys, overriding a `font_family` set before `include vimado.conf`. To keep another
  face, set `font_family`, `bold_font`, `italic_font` and `bold_italic_font` after the include. (#42)
- Chrome sizes follow the display DPI (`Xft.dpi`) as well as the density, so vimado stays legible
  on HiDPI screens. (#79)

### Fixed
- The marks list (`'`) is readable in every theme (#490): `fg-1` text and `fg-2` line numbers on `surface-3`, 4.5:1 or
  better, in a drawn `task-mark` ring. The mark bubble follows the design card: a bold `fg-1` letter, square in nahui too.
- nahui type faces beyond the bar and titlebars (#477): `palette.fonts` resolves per skin in `palette.apply`; nahui's `mono*` roles are JetBrains Mono and the new `ui*` roles (toasts, `beautiful.font`) Inter Tight, manga is unchanged. Only the 400 weights are vendored.
- Enter on every command palette row does what the row says (#507). The `modes` rows ran nothing: they run their key
  once in that mode. `view tag n` and its like list their keys to pick from. `next layout` from the palette no longer
  leaves the layout switcher up, holding the keyboard; `focus previous client` works with nothing focused; `rename `,
  `kill `, `m <address>` and `g/pat/` are no longer outranked by an app that matches the text ("Bulk Rename"). A
  program that can't start (palette, launcher, desk menu, terminal key) shows a toast instead of nothing.
- `vimado-session.target` starts at login after `systemctl --user disable vimado-xss-lock.service`, which removes the
  linked unit: the missing unit ended `bin/vimado-session.sh` (#458).
- A hidden scratchpad (by its key or `hide_on_unfocus`) stays hidden across `awesome.restart()` (#476).
- Shell strings spawned through `vimado/spawn.lua` (user keys' `run`, `launcher_cmd`) no longer raise on somewm,
  which has no `awful.util` (#458).
- On somewm, vimado AI's simple prompt (`widget.type = "simple"`) toasts and closes its questions through
  `vimado.compat` instead of the dropped `naughty.notify` / `naughty.destroy` (#434).
- On somewm, clients no longer share one id (#409): `c.window` is 0 there, so the jumplist, marks, registers,
  the document's words, bsp's leaves, the lines kept across `awesome.restart()` and vimado AI mixed every client
  up. They key on `compat.client_id` (somewm's `c.id`, which its in-place reload keeps; the X window on awesome
  4.3, unchanged). `make test-somewm` checks two clients' ids and that a restart puts each back on its line.
- On somewm, the command palette, desk menu and OSD open (#390): `compat.fit` sizes them with `vimado/measure.lua`,
  a walk of the stock widgets, where somewm has no `wibox.widget.base.fit_widget`.
- On somewm, vimado's client manage / unmanage handlers run (#388): `compat.signal` routes them to
  somewm's `request::manage` / `request::unmanage`; `make test-somewm` maps and closes a real client.
- The vimado AI chat shows its conversation again (#383): the separator under its header took the whole body,
  and its text was drawn in `fg_focus`, which vimado's themes set to the background colour.
- A floating client no longer counts as the master (#355): the tasklist and bottom bar master glyph, a line's title and
  `mod+Ctrl+Return` use the tiled master (`vimado/master.lua`), as the titlebar foot already did.
- GTK 3 tree views (check and radio cells, e.g. file lists) take a new tag ink live too (#150).
  They kept the old ink until hovered: GTK 3 restyles a tree view's cells only when the tree
  view's own style changes, so the two theme slots now differ there by a rule that draws nothing.
- Each `mod+space` no longer leaves a signal handler behind: the layout switcher built an
  `awful.widget.layoutlist` per press, and awesome 4.3 connects one handler per list for good, each
  reloading every theme layout icon on any tag or layout change. A long session slowed down and
  grew; `make bench` grew awesome past 5 GB. The switcher draws its own grid now, and the bench
  kills a nested awesome past `-M` MiB RSS (default 1024) instead of leaving it to the OOM killer.
  (#305)
- A query wider than the palette's search box scrolls sideways around its caret, as vim's command
  line does, instead of wrapping the box onto a second line; both carets (insert and C-f normal
  mode) stay in view on mixed ASCII/kana text. (#279)
- A client unmarked while unfocused (visual mode's selection on exit) drops `border_marked`, and
  one marked while unfocused takes it: borders repaint on `property::marked`, which awesome 4.3
  emits after storing the value. (#212)
- A `keys` key path goes on into client and media mode: `{ "z", "y" }` toggles fullscreen, where
  it used to only enter client mode and drop the rest. A path into visual or pointer mode is
  warned, and so is a path with a key that does nothing or keys after its action, instead of
  running part of it. An id override no longer also moves a key path that runs the same action. (#269)
- The lock button and idle lock work without a logind session (i3lock runs directly). (#88)
- A nested boolean knob set to `false` in `config.lua` or `setup{}` stays `false` instead of
  being dropped. (#101)
