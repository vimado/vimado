# vimado — agent notes

AwesomeWM v4.3 WM, two skins (manga the default, nahui); design: the vimado design system,
branch `docs/vimado-design`. Modular `vimado/*` library + standalone `rc.lua`.
fllowm is merged in (vimado AI).

## Layout
- `vimado/palette.lua` — design tokens (themes, 8 ANSI inks, fonts). Pure.
- `vimado/tokens.lua` — GENERATED from docs/vimado-design tokens.json (`make gen-tokens`); never edit. Pure.
- `vimado/defaults.lua` — built-in knobs. Pure data.
- `vimado/settings.lua` — resolve defaults < user `config.lua` < `setup{}` opts; validate. Config-dir modules load through `settings.config_searcher` (#648; `vimado.*` skipped). Pure.
- `vimado/knobs.lua` — what each knob is, for `docs/CONFIG.md` (#815): text, type, values, bounds, guide anchor; defaults, value lists and key sets are
  `"vimado.zen#SCOPES"` pointers, never copies. Pure data; `vimado/knobref.lua` resolves it (pure) for `bin/gen-config.lua` and `spec/knobs_spec.lua`. A new knob needs an entry.
- `vimado/version.lua` — vimado's own version, the one place it is written (docs/MAINTAINING.md "Releases"). Pure.
- `vimado/config.lua` — the live resolved table (+ `root`, the checkout dir). Pure.
- `vimado/ink.lua` — active accent + subscriber bus (per-tag ink). Pure.
- `vimado/kitty.lua` — kitty colours from tokens (`render`/`conf`); `kitty/*.conf` GENERATED (`make gen-kitty`). Pure.
- `vimado/gtk.lua` — GTK3 and plain GTK4 slot CSS (Adwaita + selector rules, #149), libadwaita colours, settings.ini, xsettingsd conf;
  `gtk/*.css` GENERATED (`make gen-gtk`). Pure. `vimado/gtksync.lua` writes them + flips the slot (xsettingsd;
  somewm: `gsettings`, #406) (runtime).
- `vimado/qt.lua` — qt6ct colour scheme (21 QPalette roles x 3 groups) + qt6ct.conf; opt-in `qt`; `qt/*.conf` GENERATED
  (`make gen-qt`). Pure. `vimado/qtsync.lua` writes them with the live ink (runtime, #137).
- `vimado/onboard.lua` — Onboard's `.theme` / `.colors` from tokens; `onboard/*` GENERATED (`make gen-onboard`). Pure.
  `vimado/oskcmd.lua` — `osk = { cmd }` (#466, ADR 0026): check, program kind, wvkbd's argv (`--bg --fg --press --fn`),
  show / hide steps. Pure; `vimado/oskext.lua` starts it, signals / D-Bus show and hide, installs Onboard's theme (runtime).
- `vimado/rowsrc.lua` — palette query rows: windows/tags ranking, `ps` parsing, kill argv, rename (#167), `ask`/`ai` (#31);
  fuzzy `rank` with launch counts for pick lists and apps (#248). Pure.
- `vimado/excmd.lua` — the palette's shell ex commands (#709, ADR 0031): `!cmd` / `term cmd` parsing, `sh -c` argv, $PATH + history completion, rows, toast. Pure;
  `vimado/exrun.lua` runs them (toast, `:term` placed as `a`), scans $PATH, keeps the history (runtime).
- `vimado/termname.lua` — a `terminal` client named by its program from its title (#710): minimap label, chip text, glyph. Pure.
- `vimado/lineedit.lua` — vim command-line editing for one-line fields (the palette's query): `feed` -> state, action;
  UTF-8 word classes after vim's utf_class (#250); `view` scrolls a long line around its caret (#279). Pure.
- `vimado/linenormal.lua` — the query's normal mode (C-f, #251): a modal keytable over lineedit state, text into `vimado/registers.lua`. Pure;
  `vimado/cmdpalette.lua` runs it on its own grabber and signals `vimado::modal` as mode `cmdline`.
- `vimado/palettegrid.lua` — a pick list as a grid (#510): `palette.view` check, cell per density, columns, card width,
  grid lines, moves by cell, hit test; scroll / stack reuse palettebody. Pure.
- `vimado/palettebody.lua` — the palette body's lines (titles, rows, breaks): scroll, stack, hit test (#578). Pure;
  `vimado/cmdpalette.lua` paints them on one vimado/draw canvas and keeps the popup's widgets across renders.
- `vimado/pictograms.lua` — layout switcher pictogram geometry (28px box). Pure.
- `vimado/apps.lua` — installed apps (menubar's parsed .desktop entries) -> palette rows, launch counts (#248). Pure;
  `vimado/appscan.lua` scans them async through menubar.utils.parse_dir, caches, keeps menu_count_file (runtime).
- `vimado/client_rules.lua` — the `client_rules` knob (#639): matcher/property/placement
  whitelists, validation, lazy screen-index resolution. Pure; `vimado/init.lua` appends them.
- `vimado/rawrules.lua` — the `rules` knob (#657, ADR 0029): raw awful rules after vimado's own, shape-checked only; functions guarded. Pure.
- `vimado/guard.lua` — user functions guarded (ADR 0029): `protect` (xpcall) / `wrap` (for awesome's callbacks); logs every error, toasts once per site. Pure, log + toast injected.
- `vimado/api.lua` — `vimado.api` (#649, ADR 0029, docs/API.md): the one `vimado.*` module promised stable, semver'd `version`; one ctx table per user function,
  public signals' payloads. Pure; a CHANGELOG `### API` line per change.
- `vimado/clientprops.lua` — client state -> ordered property glyphs `{ id, glyph, icon, label, ink }` for the titlebar,
  tasklist, gutter (#320); glyphs/labels per skin in `vimado/skin.lua`. Pure.
- `vimado/clientbar.lua` — what the titlebars draw (#321, #522): the head's title and `titlebar.props`-filtered glyphs,
  the opt-in foot's (`titlebar.foot`) class / layout / glyphs, their repaint keys, the sides. Pure; `vimado/titlebars.lua` draws both skins' bars.
- `vimado/clientactions.lua` — a client's middle-click action list (tasklist task, minimap cell; #323): rows, line rows,
  `client_actions` check. Pure; `vimado/clientmenu.lua` shows it in the palette's pick list, runs `vimado/modes/cmd.lua`.
- `vimado/barslots.lua` — the top bar's slots (#650): `wibar.left` / `center` / `right` check (ids, repeats, `tasks` only in center) and plan (center split around `tasks`). Pure; `vimado/wibar.lua` builds each skin's cells from it, user cells guarded.
- `vimado/usercells.lua` — the `cells` knob (#655): check, parse result, runner (argv / fn, watcher report, guarded fn / parse). Pure;
  `vimado/widgets/usercell.lua` draws one in the bar or the gutter on its own timer (runtime).
- `vimado/tasklist.lua` — manga bar tasks: labels (focused = class, others name cut to `tasklist.max_chars`), the
  overflow plan (min width, shrink widest, `+n`) (#322). Pure; `vimado/wibar.lua` places it (somewm: on the solved box, #414).
- `vimado/deck.lua` — the bar's minimap while the gutter hides (#767, BarSpace 2A): which lines show (closed fold = its range), the spine's card boxes, hit test, key, MCP text. Pure;
  `vimado/bardeck.lua` draws it on one vimado/draw canvas in the taglist's cell (`wibar.lua` `with_deck`, on `vimado::gutter_shown`).
- `vimado/bartab.lua` — bar tabs (#701, ADR 0030): the focus tab (focused or last-focused client), its width plan over
  chips (`tasklist.plan` on the rest, never folds), a tab canvas's parts + hit test, `– □ ×`. Pure; `vimado/bartabs.lua`
  draws each tab as one vimado/draw canvas (#697), both skins; `vimado/wibar.lua`'s `tasks` cell swaps it with the old look (`titlebars_on_tiled`).
- `vimado/tabdrop.lua` — the `+n` drop list (#768, BarSpace 3A): the folded clients under the bar on one vimado/draw canvas, click focuses; geometry + hit test `bartab.drop` / `drop_hit`. Runtime.
- `vimado/help.lua` — the docs opened from the palette (`help [doc [section]]`, `Zh`, #509): doc list, `docs` knob check, viewer
  command line, argv in the terminal, section heading (`less +/`). Pure; `vimado/modes/cmd.lua` `open_doc` runs it.
- `vimado/adr.lua` — the ADRs (the orphan branch `docs/adr`) as `help adr [n|words]` rows (#821):
  `ls-tree` names, front-matter status and `# N.` title (`git grep` output), number / title matching, front matter
  stripped. Pure; `vimado/adrscan.lua` runs git (local branch first, then `origin/docs/adr`; async, argv, cached),
  `vimado/rowsrc.lua` builds the rows, `vimado/modes/cmd.lua` `open_adr` opens one.
- `vimado/lineicons.lua` — nahui 24-grid line pictograms (PropGlyphs SVG subset) as draw ops. Pure;
  `vimado/lineicon.lua` draws one as a widget (runtime, tasklist + titlebars).
- `vimado/bsp.lua` — the `bsp` layout's tree (#17): insert at the focused leaf, close promotes the sibling, swap. Pure;
  `vimado/layouts/bsp.lua` is the awesome layout (tree per tag, `swapped` signal).
- `vimado/scroller.lua` — the `scroll` layout's strip (#607, ADR 0027): columns as client ids with width fractions,
  offset per tag, rects (mirrored right to left, `edge` tabs | cut), follow / align / scroll, `park_point`. Pure;
  `vimado/layouts/scroll.lua` is the awesome layout (#608): parks off-strip clients, focus arranges, new lines' default.
  `vimado/edgetab.lua` its edge tabs' model (#610, pure); `vimado/edgetabs.lua` draws them with `vimado/piece.lua`, the gutter piece.
- `vimado/termcwd.lua` — a new terminal in the focused terminal's directory (#711): class match, shell (child with a tty) and foreground group from `/proc` children + stat text, the terminal's argv with the directory. Pure; `vimado/spawn.lua` `terminal` reads /proc (runtime).
- `vimado/master.lua` — the tiled master of a screen (`pick(awful.client.tiled(s))`; never getmaster, #355). Pure.
- `vimado/luacompat.lua` — 5.3 / LuaJIT seam (#451): `unpack`, `pack`, `utf8` (pure subset when missing), `math_type` / `tointeger` / `is_integer`;
  pure modules take these from it, never `table.unpack`, `utf8.*` or `math.type` directly. Pure.
- `vimado/floatlayer.lua` — the float layer's keys (#736): which clients (floating, pinned = sticky; scratchpads and docks aside), cycle, layer toggle, gather (inside / clamp into the workarea), `^W z` stash. Pure;
  `vimado/floater.lua` runs them (`c.vimado_stashed`, docstate `stashed` across restart); keys in `vimado/modes/normal/float.lua`.
- `vimado/modes/normal/pin.lua` — pin / unpin as verbs (#737): `^W P{motion}` / `^W PP` pin (sticky), `^W U` unpins after the cursor's word (`placement.anchor`); `vimado/modes/operate.lua` runs them (undo). Pure.
- `vimado/gutter.lua` — the side gutter's drawn width (`fit`, `width(s)`; #721): the bar's widest row, so marks, desk inset and stamp clear a `minimap.cols`-widened gutter. Pure; `vimado/sidebar.lua` sets `s.vimado_gutter_w`, signals `vimado::gutter_width`.
- `vimado/gutteritems.lua` — the bar's items in the side gutter while it shows (#766): which move (both `wibar.*` and `gutter_sections` list them), runs as blocks, the bar's hide test, the systray's look, the clock's pad. Pure;
  `vimado/gutterfoot.lua` draws the foot block and the launcher mark `vimado/corner.lua` puts in the corner, flips the one systray's look; `sidebar.show(s, on)` is the one "gutter shown" change point (`vimado::gutter_shown`).
- `vimado/corner.lua` — the gutter's corner (#790): the bar's outer cell while the side gutter shows (aux_bg, launcher mark, rule, keyline; `gutteritems.corner`). Runtime.
- `vimado/autogutter.lua` — `gutter = "auto"` (#765): counts each screen's lines with clients on `vimado::lines` / client tag changes (coalesced, never per switch), Zb pins (`gutter.want` / `zb`, pure); drives `sidebar.show`. Runtime.
- `vimado/inset.lua` — GUI clients as insets (#712, ADR 0031): `insets` check, terminal classes, which clients get the mat, side sizes, keyline, tones per skin, border. Pure; `vimado/insetmat.lua` paints the mat in four side titlebars (`vimado/titlebars.lua`), sets borders (runtime).
- `vimado/layer.lua` — client layers (#733): which clients are lifted (floating) or pinned (sticky), lift / title rule / dog-ear per skin, the frame's edges, outline + shape, paint ops. Pure;
  `vimado/insetmat.lua` paints the frame (mat + layers) in the four side titlebars, sets the border and the client shape (none on somewm).
- `vimado/glyphs.lua`, `vimado/aux.lua`, `vimado/menus.lua`, `vimado/widgets/parse.lua` — pure helpers.
- `vimado/gauge.lua` — OSD level parsing (volume, brightnessctl) + per-skin Progress style. Pure.
- `vimado/widgets/watchers.lua` — polling cells' last runs (vimado_widgets_state); new cells `add` + `report`. Pure.
- `vimado/widgets/battery.lua` — the one battery poller: low/critical toasts + `vimado::battery` for the cells. Runtime.
- `vimado/xkb.lua` — keyboard layout groups from `xkb_get_group_names` (bar chip, `mod+i`). Pure.
- `vimado/skin.lua` — skin (manga|nahui) from the theme id prefix; per-skin traits, strings, metrics. Pure.
- `vimado/notify_owner.lua` — who owns `org.freedesktop.Notifications` (busctl reply -> state, warning). Pure.
- `vimado/notifyrules.lua` — the `notifications` knob (#654): per-app rules, per-skin toast templates, urgency names. Pure; `vimado/notifications.lua` applies it.
- `vimado/idle.lua` — DPMS blank argv + `xset q` guard, somewm's swayidle argv (#403), logind idle hints -> suspend_after, critical-battery command (#141). Pure;
  `vimado/autosuspend.lua` polls loginctl (runtime).
- `vimado/inhibit.lua` — org.freedesktop.ScreenSaver cookies, caller-vanished drop, restart file, nested-bus gate (#146, ADR 0019). Pure;
  `vimado/screensaver.lua` owns the name in awesome (lgi Gio), applies `xset s` / DPMS (somewm: runs swayidle, sets `awesome.idle_inhibit`), pauses them while inhibited (runtime).
- `vimado/screenshot.lua` — Print keys: maim + xclip command (somewm: `wl-copy` after `awful.screenshot`, #405), file path, toast (#140). Pure.
- `vimado/lock.lua` — i3lock colour (`rrggbb`) for `vimado-xss-lock.service`; somewm's swaylock argv in vimado's colours
  (#404); lock button command (#88). Pure.
- `vimado/states.lua` — client border / tag urgent colours from state (focus, agent, urgent, marked). Pure.
- `vimado/agent.lua` — MCP agent cell state machine, per-skin look, tooltip, refusal merging (#93). Pure;
  `vimado/mcp/ack.lua` drives it from the server's `vimado::mcp_*` signals (runtime).
- `vimado/document.lua` — the desktop as a vim document: tags are lines, clients words; motions, finds,
  text objects over a snapshot (`vimado/modes/cmd.lua` builds it) (#189, ADR 0012). Pure.
- `vimado/lines.lua` — dynamic lines' rules (ADR 0015): new-line / open / send places, labels, index shifts,
  mod+n clamps, volatility sweep, `t i` reorder, `t e` explode groups (#219), `line_rules` match + place (#228), paragraphs = ink runs (`t p`, `t a`, #229). Pure; `vimado/liner.lua` makes/deletes tags, keeps titles, signals `vimado::lines` (runtime).
  `vimado/docstate.lua` the document kept across `awesome.restart()` (JSON in `$XDG_RUNTIME_DIR/vimado/`, #225). Pure.
  `vimado/linefold.lua` folds of lines (#231, ADR 0021): runs of one `t.vimado_fold` id, closed ones hidden (`t.hide`),
  j/k step, foldopen. Pure; `liner.folds` applies them, `t z` keys; `:g` is `lines.parse_global` + `rowsrc.global`.
  `vimado/minimap.lua` the gutter's minimap rows: cells per client, labels from `minimap.labels` rules, `+n` overflow, bar width, cell rects + hit test, paragraph marks, closed fold rows (#226, #262, #275, #361, #371). Pure; `vimado/sidebar.lua` draws a line's cells (shogi pieces, #274) as one vimado/draw canvas (#393); `gutter_sections` (#652) place user sections.
- `vimado/longpress.lua` — long press as right click (#575): press/move/timeout/release -> click | long | drag, the
  `long_press` knob (auto = touch, tv). Pure; `vimado/hold.lua` wraps a target's button 1 (off: plain awful.button).
- `vimado/osk.lua` — the on-screen keyboard's model (#463, ADR 0026): the vimado row, terminal layout + symbols layer as data,
  key kinds (char / named / mod / layer / action), sticky mods (latched, locked), keysym -> keycode per xkb group
  (xkbmap.parse's keymap), `tap` -> ops, hold-to-repeat data, geometry per density, hit test. Pure; `vimado/oskbar.lua` draws it (#464).
- `vimado/hintpalette.lua` — `keyhint.show = "palette"` (#511): the timer that opens the mode's keys in the palette
  (`modehint.palette_wait` is the pure part). Runtime.
- `vimado/modal.lua` — keytable automaton for the modal layer: `feed(state, mods, key, event)` -> state, actions;
  sub-states, patterns, `*`, parent replay, counts, undo, timeout as data (#155). Pure;
  `vimado/modes.lua` runs it on awful.keygrabber, signals `vimado::modal` (enter/state/exit) (#156, runtime).
  `vimado/modes/normal.lua`: normal mode's keytable, strict-merged from `vimado/modes/normal/<feature>.lua` parts (`PARTS`;
  ADR 0016: one action, one key; `desktop.lua` / `session.lua` (`Z`) / `lines.lua` (`>`, digit globals) hold 0014's space leader),
  `motion_keys` / `object_keys` generators (#190, pure); a new feature adds a part, never edits another's keys;
  `vimado/jumplist.lua` vim's jumplist (pure); `vimado/marks.lua` letter marks (pure, #164), `vimado/markbubble.lua` their bubble (runtime); `vimado/modes/cmd.lua` the commands (runtime).
  `vimado/visual.lua` visual mode's selection (pure), `vimado/visualmode.lua` its keytable + effects (#160).
  Operators (#191): `vimado/operators.lua` targets / put order, `vimado/registers.lua` (pure); `vimado/modes/operate.lua` applies them (runtime).
- `vimado/bindings.lua` — the global keys (ADR 0014, 0016): every normal root key as `mod+<key>` (`derived`;
  `global = false` / a string opts out / overrides), part `globals()` key paths, other modes' string globals;
  derive (`keys` overrides, clashes), `direct`, the passthrough index + digit-row fold (#214). Pure; `vimado/digitrow.lua` reads the fold and modal.key's shift level (#344) from the keymap (Gdk); `vimado/modes.lua` `run_once` feeds them;
  on somewm `vimado/xkbmap.lua` (pure) parses the keymap `compat.keymap` compiles with xkbcli (#401).
  A new global key is a keytable entry, never an `awful.key` in `vimado/init.lua`.
- `vimado/dmenu.lua` — `bin/vimado-dmenu`'s wire format over `dmenu-<display>.sock`: header, rows, reply (#249). Pure;
  `vimado/dmenusrv.lua` serves it (Gio, async reads) into the palette's pick list (`free`, `lines`) (runtime).
- `vimado/macros.lua` — vim macros (#281): store, append, replay player with depth/key caps, restart file. Pure;
  `vimado/modes.lua` records and replays them (`vimado/modes/normal/macros.lua`: `q` / `@`), stops at `modal.FAIL` / `miss`.
- `vimado/autostart.lua` — the `autostart` knob's check, the marker telling a session's first start from a restart (#458).
  Pure; `vimado/spawn.lua` keeps the marker and runs the commands, `bin/vimado-session.sh` the XDG entries.
- `vimado/mimeapps.lua` — XDG default apps (mimeapps.list, mimeinfo.cache) per MIME type (#265). Pure;
  `vimado/launchroles.lua` the launch substate's roles (`s`, `vimado/modes/normal/launch.lua`) and their resolve (pure);
  `vimado/launchapps.lua` relabels and starts them (runtime).
- `vimado/keys/vanilla.lua` — opt-in `keys` preset: awesome's stock combos as key paths (#269). Pure data.
- User actions (#288): `keys` combo -> `{ label, run }` and `mode_keys` (settings.lua `check_mode_keys`);
  `bindings.user_merge` / `user_actions` (pure, strict: clashes skipped + toasted); `vimado/userkeys.lua` runs them (runtime).
- `vimado/usermodes.lua` — whole user modes from the `modes` knob (#656, ADR 0029): `{ label, run }` actions -> keytables, combo or key path. Pure;
  `vimado/init.lua` registers them on `vimado/modes.lua`.
- `vimado/mediamode.lua` — the media mode keytable (#165); `vimado/media.lua` holds its argv builders. Keytable pure, effects runtime.
- `vimado/tagmove.lua` — tags across screens for the `t` leader (`vimado/modes/normal/tag.lua`) and screen swap (#218). Pure.
- `vimado/clientgeom.lua` — client mode's move / resize / grid steps (#161, #218). Pure; `vimado/clientmode.lua` its keytable and effects (runtime).
- `vimado/pointergrid.lua` — pointer mode grid geometry (recursive 3x3, cells, strokes). Pure; `vimado/pointer.lua` draws it (runtime, #166).
- `vimado/modehint.lua` — a keytable's labelled keys for the keyhint strip and the palette `modes` section (#162), the taps' hit test (#465). Pure.
- `vimado/reveal.lua` — the bars' reveal rules (#328): over a fullscreen client while a mode holds; in zen hidden,
  shown by a mode or a screen-edge hover (per-screen reasons). Pure; `vimado/revealer.lua` applies them (runtime).
- `vimado/zen.lua` — zen mode (#331): knob check, scope global | line, per-line flags, strip sizes. Pure;
  `vimado/zenmode.lua` holds it, signals `vimado::zen` (s, on); flags kept in docstate (`t.vimado_zen`, screen `zen`).
- `vimado/modechip.lua` — bar mode chip look per skin from the `vimado::modal` info; mode border colour (#159). Pure.
- `vimado/layoutcell.lua` — the bar's layout cell as a glyph alone (#791): tooltip text with its key from the installed bindings, fixed width. Pure; `vimado/wibar.lua` draws it.
- `vimado/regchip.lua` — the bar's register chip (#596): held count, class glyphs, look per skin. Pure; `vimado/wibar.lua`
  draws it on `vimado::registers` (vimado/modes/operate.lua); the palette's `reg` rows are `rowsrc.registers`.
- `vimado/wibar_gradient.lua` — forest themes' bar top-edge gradient stops from `wibar_edge`/`wibar_bg` (#158). Pure.
- `vimado/wallrotate.lua` — wallpaper rotation (#289): knob validation, portrait dir, listing filter, pick order. Pure;
  `vimado/wallcycle.lua` lists dirs async (find) on a timer per screen (runtime).
- `vimado/wallkey.lua` — what a wallpaper is painted from as one key: an unchanged one is never set again, since 4.3
  repaints every drawable on it (#524). Pure; `vimado/wallpaper.lua` renders, its line stamp is a separate wibox.
- `vimado/tagfocus.lua` — a tag switch focuses before the bars update, so they draw once (#524). Runtime.
- `vimado/scratch.lua` — scratchpads (#287): entry validation, %line, per_line keys, claims, geometry. Pure;
  `vimado/scratchpad.lua` toggles them (runtime); `c.vimado_scratch` keeps them off the words.
- `vimado/dock.lua` — a floating client docked to a screen edge (#646, #653, #669, ADR 0028): flush geometry, strut, anchored resize,
  state string, `dock` check. Pure; `vimado/docker.lua` applies it, sets the strut itself (never `c.dockable`) (runtime).
- `vimado/daynight.lua` — day/night theme pairs (#286): knob check, schedule, override file, color-scheme. Pure;
  `vimado/daynightsync.lua` resolves the id before palette.apply, polls, restarts, sets gsettings (runtime); `bin/vimado-theme`.
- `vimado/reload.lua` — reload_on_save (#290): watched paths, event filter, debounce, restart/refuse. Pure;
  `vimado/reloader.lua` Gio directory monitors, validates via `settings.check_user`, restarts or toasts (runtime).
- `vimado/layouts.lua`, `theme.lua`, `vimado/wallpaper.lua`, `vimado/wibar.lua`,
  `vimado/sidebar.lua`, `vimado/widgets/*`, `vimado/launcher.lua`, `vimado/layoutswitcher.lua`,
  `vimado/notifications.lua`, `vimado/osd.lua`, `vimado/titlebars.lua`, `vimado/decor.lua`, `vimado/deskmenu.lua`, `vimado/cmdpalette.lua`,
  `vimado/power.lua`, `vimado/keyhint.lua`, `vimado/ui.lua` — AwesomeWM runtime.
- `vimado/ai/{config,wire,sysprompt,actionrules,history,inks,spec}.lua` — vimado AI (Ollama chat, #506, ADR 0025): config check,
  wire format, system prompt, which clients an action means, history file, ai inks, the API reference the model reads
  (`spec.lua`, edited by hand). Pure. `vimado/ai/{init,ollama,context,actions,prompt,widget,prompt_widget,wibar_pill}.lua`
  run it; only with `config.ai`. A new action is one `actions.registry` entry.
- `vimado/mcp/{schema,policy,registry,protocol,transport,logring,notifyring,session,resources,widgettree,keymap,modalstate,rulesummary,notifyargs,imgdiff}.lua`
  — MCP core (tiers, JSON-RPC, log/notification rings, resources, tool serializers and parsers). Pure. `vimado/mcp/{init,server,log,notifylog,grab}.lua` + `tools/*` — Gio socket,
  log capture + tools, runtime; only with `config.mcp` (docs/mcp.md "Adding a tool", ADRs 0004-0006).
  New tools need a tier in `policy.lua`; `dev` ones are served only with `VIMADO_NESTED=1`. `bin/vimado-mcp` bridges stdio.
- `vimado/freeze.lua` — freeze/thaw rules: protected comms, pid groups, kill argv (#169). Pure; `vimado/freezer.lua` signals (runtime).
- `vimado/tutor.lua` — vimado tutor (#271, ADR 0018): lessons (setup, chained steps: goal, par, solution), goal check by
  title (+ `test` predicates over inks, folds, client props), wrong-move explain. Pure; `vimado/tutorrun.lua` runs one
  under `VIMADO_TUTOR` (xterm words, panel wibox, keys via `vimado::keys` from `vimado/modes.lua`); `bin/vimado-tutor` starts
  it nested; `make test-integration-tutor` replays every solution (#374).
- `vimado/contrast.lua` — WCAG contrast for role fg/bg pairs. Pure.
- `vimado/draw.lua` — the drawing layer (#387, ADR 0023 A): canvas, box, dot, rule, pictogram, spark, row, centred, text, label, runs (markup in several fonts, #397); fit/draw on 4.3,
  imagebox over a surface or Clay containers on somewm. Runtime; geometry in `vimado/drawgeom.lua` (pure).
  A new self-drawn widget is a vimado/draw primitive, never its own `:draw`/`:fit`.
- `vimado/compat.lua` — awesome 4.3 vs somewm seam (#216): `notify`, `destroy`, `preferred_size`, `wallpaper`, `client_rules`, `fit` (`vimado/measure.lua` walks the tree, #390), `on_solved` (a widget's Clay box, #414), `ignore_wallpaper` (an opaque bar skips the wallpaper repaint, #525), `defer_draw` (a hidden client's titlebars, #524), `client_id` (every per-client key, never `c.window`, #409), the MCP tools' `rules` / `root_keys` / `hierarchy` (#399), `hotkeys` (never read `awful.key.hotkeys` directly), `reattach` (a wibar's struts);
  `compat.git`: awesome's development branch (#568, `docs/awesome-git.md`);
  `unix_streams` (the GLib name 4.3's awful.spawn lost, #454); 4.3 calls unchanged, backend from `awesome.release`. Runtime, lazy requires (busted loads it).
- `vimado/vendor/dkjson.lua` — vendored JSON (no Lua 5.3 build on Arch). Don't edit.
- `vimado/init.lua` — `setup(opts)`: wires it together. `rc.lua` just calls it. `vimado/launcher.lua` (mod+r: apps in the palette's pick list), `vimado/spawn.lua` (awful.spawn + exit callback, #264), `fonts/`, `bin/`, `install.sh`.
- `systemd/user/` — session daemon units; `bin/vimado-session.sh` imports the X env and starts
  `vimado-session.target` (no-op with `VIMADO_SESSION=0`; Xephyr/capture set it, `test-xephyr.sh -s` opts in).
  `bin/vimado-setup` (#824) owns the per-user files (config seed, kitty, session env) and their `--undo`; `install.sh` calls it.
  `bin/vimado-awesome` / `bin/vimado-somewm` start awesome / somewm on their own tree's rc.lua with the session env (#407, #824);
  `sessions/*.desktop.in` are the login entries. `packaging/` wraps `make install` for Arch and Ubuntu (docs/MAINTAINING.md "Packages"). `bin/vimado <command>` runs `bin/vimado-<command>`.

## Naming
- Project/namespace = **vimado** (`vimado.*`, `~/.config/vimado`, `$VIMADO_CONFIG`). **manga** and **nahui**
  are skin names: palette themes and skin copy keep them.
- Language: Lua only, nothing compiled to it (ADR 0025, branch `docs/adr`).

## Conventions
- Pure modules MUST NOT require awful/wibox/gears/beautiful (so busted can load them).
- Runtime modules keep all wibox/screen construction inside functions (parse-safe bodies).
- Colors are `#rrggbb`; fonts are Pango name strings.
- px literals are 96-dpi px: wrap new ones in `palette.px` (density + DPI), `palette.pad`
  (bar padding: bar_pad step + DPI) or `palette.dpx`
  (DPI only); fonts are pt and Pango already scales them by DPI.

## Verify
- Gate:     `make check`                  (syntax + lint + generated-file drift + busted)
- Logic:    `busted`                      (pure modules + vimado AI with spec/helpers/awesome_mock.lua)
- Syntax:   `luac5.3 -p <file>.lua`        (any single module)
- Config:   `awesome -k -c "$PWD/rc.lua"`  (whole config; PARSE-ONLY, not a runtime test)
- Behavior: `bin/test-xephyr.sh [-d :N] [-r WxH] [-D DPI]` (needs xorg-server-xephyr; the real functional test;
            private session bus, address printed for awesome-client; `-s` alone keeps the host bus)
- Captures: `bin/capture-ui.sh`            (retakes docs/screenshot.png + docs/screens/; after UI changes)
            `bin/capture-ui.sh -p WxH@DPI`  (DPI profiles into docs/screens/dpi/; after chrome size changes)

busted may run a newer Lua than awesome's 5.3: green specs don't prove 5.3 compatibility; `make syntax` does.
`awesome -k` does NOT execute the config body — it only checks syntax. Use Xephyr for real testing.
Xephyr: runtime resize = `xrandr -d :N -s WxH` (a listed mode; Xephyr resizes its own window; `--fb` does nothing)
or MCP `set_screen_size`. Multi-head: `bin/test-xephyr.sh -m` (two Xinerama heads, RandR off, so
no `xrandr -s`), MCP `fake_screen` adds / removes screens. somewm: `wlr-randr --custom-mode`, `fake_screen` on real outputs (#402).
Kill only your own PIDs: other sessions run the same `awesome -c …/rc.lua`.

## AwesomeWM 4.3 gotchas
- Empty `wibox.container.background` paints nothing: give fill-only boxes a child (`wibox.widget.textbox()`).
- `wibox.container.place` with `fill_*` claims the whole area in fit(); use an `align` layout for edge bars.
- `rotate` and `align` lay children out full-size: wrap in `place` to keep a `forced_height` (e.g. one-line ellipsize).
- `rotate` direction `"east"` reads bottom-to-top (mockup `vertical-rl` + 180°).
- Template ids `background_role` (bg_focus) and `text_role` (raw name, after the callbacks) are overwritten by awful.widget.common; use private ids.
- `s.selected_tag` is the lowest selected index; use `aux.primary_tag(s)` for the "active" tag.
- `fair` = "fairv" (side-by-side columns), `fair.horizontal` = "fairh" (rows).
- RandR can replace the screen object: undo global signals / `ink.subscribe` / timers on `s` "removed".
- `awful.widget.watch` timers re-arm via `again()` after `stop()`; veto with a "start" handler.

## Docs
- README: identity, features, key shots, doc index only. Install/deps/session env: `INSTALL.md`; make targets
  (`sync:commands` block): `docs/MAKE.md`; tools, captures: `CONTRIBUTING.md`; benchmarks: `docs/BENCHMARKS.md`;
  somewm tests: `docs/somewm-tests.md`; packages, releases: `docs/MAINTAINING.md`. New keys/modes: `docs/KEYBINDINGS.md`; new knobs:
  an entry in `vimado/knobs.lua` (`make gen-config` writes `docs/CONFIG.md`), the why and examples (no defaults) in `docs/CUSTOMIZING.md`; themes/density/DPI/screens: `docs/THEMES.md`.
- Keybinding tables are generated: edit the keytable (`label`, optional `doc` / `row`), run `make gen-keys`.

## Design
- Design source: orphan branch `docs/vimado-design` (`SOURCE.md` names the version). After re-snapshotting it, run
  `make check-design`.

## Don't
- Don't add app/window content (jupyter/btop/vim/etc.) — those are real apps; we theme chrome only.
- Don't hardcode colors outside `palette.lua`.

<!-- sync:commands:start -->
## Commands
Override make vars (LUA, TOKENS_*) in untracked `.make.env`; see `.make.env.example`.
- `make check` - syntax, lint, kitty/gtk/qt/keys/api/mcp/themes/config-drift and unit tests (no X server)
- `make test` - busted unit specs (shell + vimado AI)
- `make syntax` - parse every Lua file with Lua 5.3 (awesome's runtime)
- `make lint` - luacheck the shell (vimado/, rc.lua, theme.lua)
- `make check-luajit` - `syntax-luajit` + `lint-luajit` + `test-luajit`: the LuaJIT gate (ADR 0024, #449; not in check);
  `AWESOME=path` picks the build for `test-integration*`, `xephyr`, `bench`
- `make gen-tokens` - regenerate vimado/tokens.lua from the design system's tokens.json
- `make check-tokens` - fail if vimado/tokens.lua is stale against tokens.json
- `make check-assets` - fail if a tokens.json font is neither in fonts/ nor in docs/ASSETS.md (not in check)
- `make check-design` - `check-manga-tokens` (sync_manga.py --check) + `check-components` (ownership manifest) + `check-canon` (text canons) on both snapshots (not in check)
- `make gen-kitty` - regenerate kitty/vimado-<theme>.conf from vimado/tokens.lua
- `make check-kitty` - fail if kitty/*.conf is stale against vimado/tokens.lua
- `make gen-gtk` / `make check-gtk` - regenerate / drift-check gtk/*.css from vimado/tokens.lua
- `make gen-qt` / `make check-qt` - regenerate / drift-check qt/*.conf from vimado/tokens.lua
- `make gen-onboard` / `make check-onboard` - regenerate / drift-check onboard/* from vimado/tokens.lua
- `make gen-keys` / `make check-keys` - regenerate / drift-check docs/KEYBINDINGS.md's key tables from the keytables
- `make gen-api` / `make check-api` - regenerate / drift-check docs/API.md's signals table from vimado.api; check-api holds its `###` sections to the entries and parses its Lua blocks
- `make gen-mcp` / `make check-mcp` - regenerate / drift-check docs/mcp.md's tier table and tool list from vimado/mcp
- `make gen-themes` / `make check-themes` - regenerate / drift-check docs/THEMES.md's theme tables from the palette
- `make gen-config` / `make check-config` - regenerate / drift-check docs/CONFIG.md's knob reference from vimado/knobs.lua and the defaults
- `make test-integration` - vimado AI in awesome under xvfb against a mock Ollama
- `make test-integration-prompt` - as test-integration, with the simple prompt widget
- `make test-integration-real` - vimado AI against a real Ollama on :11434
- `make test-integration-mcp` - vimado's MCP socket and tools in awesome under xvfb
- `make test-integration-tutor` - replay every vimado tutor lesson's solution in awesome under xvfb
- `make install` / `make uninstall` - system-wide install (PREFIX, DESTDIR, WITHOUT_FONTS); a new runtime script goes in the Makefile's `RUNTIME_BIN`
- `make test-install` - make install into a throwaway DESTDIR, run vimado from it read-only at /usr (bwrap; not in check)
- `make test-package` - build packaging/'s Arch package and .deb and test each in a clean container (DISTRO, ENGINE, OUT; podman; not in check)
- `make release-prep` / `make release-next` - steps 3 and 7 of a release (VERSION=X.Y.Z, DATE): version.lua, CHANGELOG.md, PKGBUILD; no commit, tag or push (not in check)
- `make test-setup` - bin/vimado-setup, install.sh and their --undo in throwaway homes (no X server; not in check)
- `make test-somewm` - boot vimado headless under somewm, list the widgets Clay refuses, MCP + modal keys with Wayland clients (SOMEWM_PREFIX; not in check)
- `make xephyr` - run vimado in a nested Xephyr display (functional test)
- `make bench` - window-management latency, vimado vs the stock rc.lua, and vimado's felt scenarios (palette, launcher, modes, folds, restart), in nested Xephyr (BENCH_ARGS, AWESOME)
<!-- sync:commands:end -->
