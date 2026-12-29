# Keybindings

`mod` is `modkey` (default `Mod4`, Super; [CUSTOMIZING.md](CUSTOMIZING.md#core)). The keys below
are the defaults; `mod+shift+z s` lists the live globals, the command palette (`mod+:`) searches
them, and `?` in any mode lists that mode's keys. To learn them by doing, run `bin/vimado-tutor`
(or `:tutor` in the palette): [vimado tutor](#vimado-tutor).

- [One source](#one-source): one action, one key; a global is `mod` + its normal-mode key
- [Global keys](#global-keys): the exceptions, and every old global's new key
- [Coming from vanilla awesome](#coming-from-vanilla-awesome): the traps, and the `vimado.keys.vanilla` preset
- [Mouse](#mouse)
- [Popups](#popups): command palette, layout switcher, power dialog
- [Modal layer](#modal-layer): [normal](#normal-mode), [tag](#tag-leader), [visual](#visual-mode),
  [client](#client-mode), [media](#media-mode), [pointer](#pointer-mode); [key hints](#key-hints)

## One source

Every vimado key is an action in a mode keytable (`vimado/modes/normal/*.lua`, the mode modules), and
every action lives in exactly one of them
([ADR 0016](https://github.com/vimado/vimado/blob/docs/adr/0016-one-action-one-key.md),
amending [ADR 0014](https://github.com/vimado/vimado/blob/docs/adr/0014-one-keybinding-source-modal-by-default.md)).
Your own actions join the keytables the same way (`mode_keys`, and `keys` actions on a combo:
[CUSTOMIZING.md](CUSTOMIZING.md#keys)); a key vimado binds already stays vimado's. A whole mode of your own
(`modes`) is a keytable like media mode's, listed by the keyhint and the palette's `modes` section.

**A global is `mod` + its normal-mode key.** `mod+<key>` does what `<key>` does in
[normal mode](#normal-mode), from anywhere (`vimado/bindings.lua`):

- An uppercase key adds `shift` (`G` is `mod+shift+g`), and a symbol is its key (`:` is
  `mod+shift+;` on a US layout; the menus and hints print it as `mod+:`).
- A key that completes an action runs it at once, with no mode: `mod+j` is the next line, `mod+p`
  puts, `mod+r` opens the launcher.
- A key that opens more keys runs one command in normal mode, as vivid's `run_once` did, then
  returns to insert. `mod+t` opens the [tag leader](#tag-leader), `mod+w` opens `^W` (so `mod+w h`
  focuses left), `mod+z` opens [client mode](#client-mode). `esc` goes back to insert at any point.
- A mode reached this way may stay a while. Client and media mode stay until 1.5 s pass without a
  key (`mod+z L L` widens twice), and visual and pointer mode stay until their operator or
  click. Then they return to insert.
- Over a fullscreen client the bar (and the gutter, when shown) rises while a mode holds, so the
  mode chip stays in sight; `modal = { reveal = false }` turns that off.

Some keys have no global: `i` (nothing to do from insert), `;` (`mod+;` enters normal mode), `w`
(`mod+w` is `^W`), and `$` / `#` / `*` (`mod+shift+4` / `mod+shift+3` / `mod+shift+8` move to a
line).

- With `modal = false` only the globals that complete an action are bound. The ones that open more
  keys (`mod+w`, `mod+t`, `mod+z`, ...) need the modes.
- While a mode holds the keyboard the globals still run, unless the mode binds that key itself. A
  global first drops the pending keys. In normal mode it is just its key; any other mode is left for
  normal mode and the key runs there. Two keys don't pass through: `modal.key` (`mod+;`) and
  `mod+esc`, which leaves the mode like `esc`.
  - A mode reads keys by symbol, not by position (awesome 4.3's keygrabber reports no keycode). The tag
    keys bind keycodes, so vimado reads back what the live keyboard layout puts on the digit row
    (QWERTZ `shift+3` is `§`, AZERTY's unshifted `1` is `&`): `mod+1..9` and `mod+shift+1..9` pass
    through on any layout. That needs gtk3 (the Gdk 3 typelib); without it only a `us` layout maps
    `!@#…` back to the digits, elsewhere use `{n}G` and `>{n}`. A keypad digit with NumLock on reads
    the same as the top row's, so `mod` + a keypad digit views that line inside a mode, though it
    does nothing outside one.
- `keys` in your config moves a global or drops it, by its id (the description `mod+shift+z s`
  shows); its mode key stays ([CUSTOMIZING.md](CUSTOMIZING.md#keys)). A global that opens keys has
  the id `<label> keys` (`window keys`, `tag keys`). It also maps a combo to a key path, a global
  of its own: `["mod+F1"] = { "Z", "s" }` gives the keybinding help a combo again.
- With `ai` on, `ga` toggles vimado AI's chat and `ai.keybinding` (`mod+g` by default; [ai.md](ai.md#configuration))
  is its global. `mod+g` would also derive for the `g` keys, so the chat wins it: reach them with `mod+;` `g`.

## Global keys

The exceptions: these globals aren't `mod` + a key, because normal mode's digits are counts and the
hardware keys aren't vimado's.

<!-- gen:keys:global:start -->
| keys | runs | action |
|------|------|--------|
| `mod+1..9` | `{n}G` | view line n (past the last line: the last one) |
| `mod+ctrl+1..9` | `t{n}` | view line n alongside |
| `mod+shift+1..9` | `>{n}` | move the client to line n (past the last line: a new line at the end) |
| volume up / down / mute keys | [media mode](#media-mode) | volume ±5 % / mute (pamixer, amixer fallback); the vol cell and an OSD follow |
| play / next / prev keys | [media mode](#media-mode) | player (mpd, playerctl fallback): media mode's `space` `n` `p` |
| brightness up / down keys | [media mode](#media-mode) | backlight ±5 % (brightnessctl), shown in an OSD |
| `print` / `shift+print` / `mod+print` | [media mode](#media-mode) | screenshot a region / the focused window / the screen: PNG saved to `Screenshots/` in the pictures dir (`$XDG_PICTURES_DIR`, `user-dirs.dirs`, else `~/Pictures`), copied to the clipboard, path toasted (maim + xclip; somewm: its own capture + wl-copy); `screenshot_cmd` replaces the region one |
| `mod+w` | `^W` | window keys |
| `mod+g` | `ga` | vimado AI chat (when `ai` is on; `ai.keybinding`, [ai.md](ai.md#configuration)) |
<!-- gen:keys:global:end -->

One more isn't a keytable key: `mod+;` enters [normal mode](#normal-mode) and stays (the key is
`modal.key`; where the layout types `;` with shift, as de's `shift+,`, it is `mod+shift+,`).

The rest are `mod` + the [normal-mode key](#normal-mode). Every global from before ADR 0016 (vimado
#220) and its new key:

| old global | action | new key | new global |
|------------|--------|---------|------------|
| `mod+r` | launcher | `r` | `mod+r` |
| `mod+p` | command palette | `:` | `mod+:` (`mod+p` puts) |
| `mod+enter` | terminal | `enter` | `mod+enter` |
| `mod+space` / `mod+shift+space` | next / prev layout (switcher while `mod` is held) | `space` / `S-space` | the same |
| `mod+j` / `mod+k` | focus next / prev | `^W w` | `mod+w w` (`mod+j` / `mod+k`: next / previous line) |
| `mod+shift+j` / `mod+shift+k` | swap with the next / prev client | `^W x` / `^W X` | `mod+w x` / `mod+w X` |
| `mod+h` / `mod+l` | shrink / grow master | `^W <` / `^W >` | `mod+w <` / `mod+w >` (`mod+h` / `mod+l`: previous / next client) |
| `mod+tab` | focus the previous client | `tab` | `mod+tab` |
| `mod+left` / `mod+right` | previous / next line | `k` / `j` | `mod+k` / `mod+j` |
| `mod+esc` | last viewed line | `backspace` | `mod+backspace` |
| `mod+u` | jump to the urgent client | `gu` | `mod+g u` (`mod+u`: undo) |
| `mod+ctrl+n` | restore a minimized client | `t r` | `mod+t r` |
| `mod+ctrl+o` | new line | `t n` | `mod+t n` (`mod+ctrl+o`: jump back) |
| `mod+shift+o` | move the client to a new line below | `>o` (`>O` above) | `mod+> o` (`mod+shift+o`: launch on the line above) |
| `mod+f` | fullscreen | client `y` | `mod+z y` (`mod+f`: find by class) |
| `mod+m` | toggle mark | client `m` | `mod+z m` (`mod+m`: set a letter mark) |
| `mod+n` | minimize | client `n` | `mod+z n` (`mod+n`: next match) |
| `mod+t` | keep on top | client `t` | `mod+z t` (`mod+t`: the tag leader) |
| `mod+shift+z` | freeze / thaw the client's process | client `z` | `mod+z z` (`mod+shift+z`: the `Z` keys) |
| `mod+ctrl+space` | toggle floating | client `f` | `mod+z f` |
| `mod+shift+c` | close the client | `^W c` | `mod+w c` |
| `mod+ctrl+m` | maximize | `^W o` | `mod+w o` |
| `mod+o` | move the client to the next screen | `^W T` | `mod+w T` (`mod+o`: launch on the line below) |
| `mod+ctrl+j` / `mod+ctrl+k` | focus next / prev screen | `gt` / `gT` | `mod+g t` / `mod+g T` (`mod+ctrl+j` / `mod+ctrl+k`: move a floating client down / up) |
| `mod+shift+p` | pointer mode | `^W p` | `mod+w p` (`mod+shift+p`: put before) |
| `mod+shift+m` | media mode | `M` | `mod+shift+m` |
| `mod+b` | toggle the gutter | `Zb` | `mod+shift+z b` (`mod+b`: previous client, across lines) |
| `mod+i` | next keyboard layout | `Zi` | `mod+shift+z i` |
| `mod+s` | keybinding help | `Zs` | `mod+shift+z s` |
| `mod+shift+n` | dismiss all notifications | `Zn` | `mod+shift+z n` (`mod+shift+n`: previous match) |
| `mod+shift+r` | restart awesome | `ZR` | `mod+shift+z R` |
| `mod+ctrl+q` | quit awesome | `Z^Q` | `mod+shift+z ^Q` |

A combo something else already holds is skipped with a warning in awesome's log, and so is
`modal.key`.

## vimado tutor

`bin/vimado-tutor [lesson]` (or the palette's `vimado tutor` row, `:tutor`) is vimtutor for the
desktop. It opens a nested vimado (`bin/test-xephyr.sh`) whose windows are the lesson's words,
xterms titled and drawn as a word (in figlet's big type when figlet is installed), on lines that
are tags. A panel states each step's goal, echoes your keys against a par, and explains a wrong
move. Its first line asks for `mod+;` while the step's keys would go to the window. Press `ctrl+shift` in its window first, so it gets every key (again to release); until then your own window
manager takes the keys it uses, and the next ones can reach your real windows. A vimado around it
leaves its own mode for `ctrl+shift`. Restart a lesson to reset it. `bin/vimado-tutor -l` lists
the lessons: words (`h l 0 $ e w b`), lines (`j k G gg {n}G`), opening apps (`a A I o O`),
operators (`x p P dd yy ciw`), counts, `.` and `u`, visual mode (`v V`), finding and searching
(`f ; , * /`), marks and the jumplist (`m '{a} '' ^O`), the `^W` keys, lines (`>{n} J >o t i`),
paragraphs (`t p t a { }`), folds (`t z f t z o t z E :g//fold`), client mode (`z`), the palette
(`:m0 :g//d :lua`) and, last, the [vanilla awesome](#coming-from-vanilla-awesome) traps drilled from
insert mode. Set `VIMADO_TUTOR_FIGLET=0` for the large font even with figlet installed.

## Coming from vanilla awesome

awesome 4.3's stock `rc.lua` and vimado share the tag digits, `mod+enter`, `mod+r`, `mod+space`,
`mod+tab` and the `mod` mouse drags. The rest of vanilla's keys reach vimado's actions under vim's
keys, and some vanilla combos do something else here.

| combo | vanilla | vimado |
|-------|---------|------|
| `mod+j` / `mod+k` | focus next / previous client | next / previous line (focus is `mod+h` / `mod+l`, or `mod+w w`) |
| `mod+h` / `mod+l` | master width −/+ | previous / next client (master width is `mod+w <` / `mod+w >`) |
| `mod+shift+j` | swap with the next client | `J`: join the next line onto this one (swap is `mod+w x`) |
| `mod+ctrl+enter` | swap with the master | unbound (`mod+w enter`) |
| `mod+x` | Lua prompt | `x`: cut the focused client (it hides in a register; `mod+p` puts it back); Lua is `mod+:` then `lua ` or `= ` |
| `mod+f` | fullscreen | `f{c}`: find a client by class (fullscreen is `mod+z y`) |
| `mod+m` | maximize | `m{a}`: set a letter mark (maximize is `mod+w o`) |
| `mod+n` | minimize | `n`: next search match (minimize is `mod+z n`) |
| `mod+t` | keep on top | the [tag leader](#tag-leader) (on top is `mod+z t`) |
| `mod+o` | move the client to the next screen | `o`: launch onto a new line below (next screen is `mod+w T`) |
| `mod+u` | jump to the urgent client | `u`: undo (urgent is `mod+g u`) |
| `mod+p` | menubar | `p`: put (the launcher is `mod+r`, the palette `mod+:`) |
| `mod+s` | keybinding help | the [launch substate](#launch-substate) (help is `mod+shift+z s`) |
| `mod+w` | main menu | the `^W` prefix (the desk menu is a right-click on the desktop) |
| `mod+left` / `mod+right` | previous / next tag | unbound (`mod+k` / `mod+j`) |
| desktop scroll up / down | next / previous tag | previous / next line: down goes down the document |

**The preset.** `keys = require("vimado.keys.vanilla")` in your `config.lua` brings back vanilla's
client and layout keys: `mod+j` / `mod+k` focus, `mod+shift+j` / `mod+shift+k` swap, `mod+h` /
`mod+l` master width, `mod+shift+h` / `l` masters, `mod+ctrl+h` / `l` columns, `mod+ctrl+enter`,
`mod+f` / `m` / `n` / `t`, `mod+ctrl+space`, `mod+ctrl+n`, `mod+shift+c`, `mod+o`, `mod+u` and
`mod+ctrl+j` / `k`. Lines move to `mod+left` / `mod+right`. The vimado globals the preset takes over
(join, find, mark, next match, the tag leader, `o`, undo, the floating moves `^H` `^J` `^K` `^L`) keep their normal-mode keys: with
`modal = true`, `mod+;` then the key. Each one runs a key path ([CUSTOMIZING.md](CUSTOMIZING.md#keys)), so the preset also
works with `modal = false`. To extend it, merge your own table over it.

## Mouse

| where | button | action |
|-------|--------|--------|
| desktop | right-click | desk menu (`esc` / left-click closes it) |
| desktop | left-click | close the desk menu and the command palette |
| desktop | scroll down / up | next / previous line (`j` / `k`) |
| client | `mod` + left-drag / right-drag | move / resize |
| titlebar | left-drag / right-drag | move / resize |
| taglist (top bar), minimap line number (gutter) | left-click | view only that line |
| minimap cell (gutter) | left-click | view its line and focus that client |
| minimap ghost cell (gutter: a minimized client, dashed and faded at its place) | left-click | restore and focus that client; middle-click / long press: its actions |
| pin board cell (gutter: a sticky client, the dog-eared row above line 1) | left-click / left-drag onto a line | focus that client / unpin it onto that line, after the line's last focused client (`u` undoes); middle-click / long press: its actions |
| taglist | `shift` / `ctrl` + click, right-click | view the tag alongside |
| layout cell | left / right-click | next / previous layout (the tooltip names the layout and its key) |
| tasklist | left-click | focus the client; on the focused one, minimize it |
| tasklist task, minimap cell | middle-click | that client's actions in the palette: toggle floating / sticky / on top / maximized, move to a line, freeze / thaw, mark, client mode, close (`client_actions`) |
| tasklist `+n` | left-click | the folded clients' drop list under the bar; click one to focus it, `+n` again closes it |
| tasklist `+n`, minimap `+n` | middle-click | the folded clients; pick one for its actions |
| bar `□` / `×` (focused client's screen) | left-click | maximize / restore, close the focused client (`^W` keys, `client_actions`) |
| bar `□` / `×` | right-click | the focused client's actions in the palette |
| launcher button / gutter toggle | left-click | launcher / toggle the gutter |
| keyboard cell | left-click | next keyboard layout |
| vol cell | scroll / left-click | volume up and down / mute |
| now-playing (gutter) | left-click play | play / pause |

Long press (`long_press`, on by default for the `touch` and `tv` densities): holding the left button still for
500 ms on the desktop, a tag, the layout cell, a titlebar, a task or a minimap cell does what its right- (or, on a
task or cell, middle-) click does; a titlebar hold then drags to resize. With it on, a left click there acts on
release, and a press slid off past the slop does nothing. See [CUSTOMIZING.md](CUSTOMIZING.md#density).

## Popups

**Launcher** (`mod+r`, `r` in normal mode, the bar's ビ mark): the palette's search box over the installed
apps alone, ranked as its applications section below; `enter` runs the pick, `shift+enter` runs it
in the terminal (`terminal -e`), `esc` / `ctrl+g` / `ctrl+c` closes. Typed text runs as a command
only with `palette.launcher_run = true` (#709): then `enter` on text that matches nothing runs it by
`sh -c`, as awesome's `mod+r` prompt did; the palette's `!` and `term ` do it on purpose. `launcher_cmd` replaces it ([CUSTOMIZING.md](CUSTOMIZING.md)).

**Command palette** (`mod+:`, or `:` in normal mode; `?` in a mode opens it on that mode's
keys alone, as runnable rows, and a row runs as if typed, in the mode): type to filter by name, category or keys
(`ctl` finds quit), `↑↓` to move, `enter` (or keypad enter) to run, `esc` / `ctrl+g` / `ctrl+c`
to close. Every row runs something: one that stands for several keys (`view tag n`) lists
them to pick from, a `modes` row runs its key once in that mode, and one that takes a key of yours (`m {a-z}`)
waits for it. A program that can't start says so in a toast. **Applications** are the installed `.desktop`
apps (awesome's menubar scan of the XDG dirs, refreshed on open): the 7 most launched show before a
query, a query searches them all, fuzzily (prefix, then word start, substring, GenericName / keywords,
then the letters in order), more launched first within a match; launches count in awesome's
`~/.cache/awesome/menu_count_file`.
Three more sources answer to the query:
**windows** and **lines** (a client ranks by class before name; `enter` jumps), **`kill <name>`**
(your own processes; `enter` asks, a second `enter` runs `pkill -x`, `esc` backs out; a nested
run lists and ends only the ones in its window) and
**`rename <name>`** (names the cursor line for the session; a bare `rename` clears the name, and
the master's class labels it again), **`m <address>`** (vim's `:m`, #230: moves the cursor line below
line n, `m0` to the top, `m$` to the bottom, `m+1` one down, `m-2` one up; `u` undoes it),
**`g/pat/cmd`** (vim's `:g`, #231: `cmd` runs over every line whose name, or a window's class or title,
holds `pat`: plain text, case-blind unless `pat` has a capital; `g!/pat/` and `v/pat/` take the other lines.
`d` cuts them and `y` copies them as one register entry (`d a` / `y a` names the register), `m0` / `m$`
move each to the top / bottom in turn (`m0` reverses them, as vim), `fold` folds each run of them, `close`
closes their clients (more than one: `enter` asks "close N clients?", a second `enter` closes them, `esc`
backs out; they can't come back, so `u` restores only the lines that went); the row
lists the lines first, and `u` undoes the whole `:g`). **`reg`** / **`registers`** (vim's `:registers`, #596)
lists each register that holds windows, `""`, `"0`..`"9`, `"a`..`"z`, with their class glyphs and titles;
`reg a1` shows `"a` and `"1` only, and `enter` puts the register after the cursor (`"{r}p`, lines as lines; `u`
undoes it). While a register holds a cut, hidden window, the bar shows a register chip after the mode chip,
`" 2` and the first class glyphs; a click or tap opens `reg`. **`delmarks {letters}`** / **`delm`** (vim's
`:delmarks`, #807) drops letter marks: `delm a`, `delm a-d`, `delm abc`, a mix (`delm a-cx`), and `delm!` clears
every mark; a bare `delm` lists the set letters with their line to pick from. The `m{a-z}`/`'{a-z}` list drops a
deleted letter, and a deleted mark stays gone across a restart. **`lua <chunk>`** and **`= <expr>`** (Neovim's `:lua` and `:=`)
turn the rows into one "run" row: `enter` runs the chunk in awesome (`= client.focus.class`,
`lua client.focus:kill()`), and what `=` returns, or an error, shows as a toast. `palette.lua = false`
turns them off; nothing else in the palette evaluates typed text.
With [vimado AI](ai.md) on, **`ask <question>`** or **`ai <question>`** turns the rows into one "ask vimado"
row in the `ai` colour: `enter` opens the chat and sends the question. Not `/`: on vim's command line
that starts a search address (`:/pat/`), and normal mode's `/` already searches the windows.
**`!<command>`** (vim's `:!`, #709) runs a shell line detached, through `sh -c` as one argument; when it
exits, its first 10 output lines (stdout, then stderr) and its exit status show as a toast, critical
when it failed. **`term <command>`** (or `terminal <command>`, vim's `:term`) runs it in a new `terminal`
placed as a new word after the cursor's, like `a`; the window stays open on `[exit N]` until `enter`, as
vim keeps the buffer. A bare `term ` opens the terminal alone. Under the "run" row come the history's
earlier lines that start with the typed one (newest first, kept in `~/.cache/awesome/vimado_ex_history`)
and, while the command word is typed, the `$PATH` programs that start with it. `tab` completes:
the selected row's line, else the longest common prefix of the matches. `palette.shell = false`
turns them off.

The search box edits like vim's command line (`:help cmdline-editing`), readline where vim's key
means nothing in a picker; the same keys work in the launcher, `/` and `t c`. Words split as
vim's `w` does, so kana, kanji and punctuation are words of their own.

| Key | Action |
|---|---|
| `ctrl+b` / `ctrl+a` / `home`, `ctrl+e` / `end` | start, end of the query |
| `←` / `→` | by char |
| `shift+←` / `shift+→`, `ctrl+←` / `ctrl+→`, `alt+b` / `alt+f` | back to a word's start, on to the next word |
| `backspace` / `ctrl+h`, `delete` / `ctrl+d` | delete the char before, under the caret |
| `ctrl+w`, `ctrl+backspace`, `alt+backspace` | delete the word before |
| `alt+d` | delete to the end of the word |
| `ctrl+u`, `ctrl+k` | delete to the start, to the end |
| `ctrl+r {reg}` | insert register `{reg}` (`"` the unnamed one): the query's own yank or cut, else the titles of its windows, space-joined |
| `shift+insert` | paste the primary selection |
| `↓` / `↑`, `ctrl+n` / `ctrl+p` | move the selection (in a grid `↓` / `↑` move by row, `ctrl+n` / `ctrl+p` in rank order) |
| `tab` | after `!` or `term `: complete the command from `$PATH` or the history (#709) |
| `ctrl+t` | a pick list (`mod+r`, dmenu, the media library): list or grid (`palette.view`, #510) |
| `enter`, `ctrl+j`, `ctrl+m` | run the row |
| `esc`, `ctrl+c`, `ctrl+g` | close |
| `ctrl+f` | edit the query in normal mode (below) |

**Normal mode on the query** (`ctrl+f`, vim's command-line window): the caret becomes a block and
the bar's chip reads `cmdline`. Counts go before the operator (`3dw`; `d3w` is not one). Yanks go to
`"0`, cuts to `"-`, both also `""`: `p` and `ctrl+r "` put them; client registers are left alone.

| Key | Action |
|---|---|
| `h` `l`, `w` `b` `e`, `W` `B` `E` | by char, word, WORD (kana, kanji and punctuation are words of their own) |
| `h` `j` `k` `l`, `←` `→` (a grid) | move the selection by cell; a count repeats; after an operator or `f` they stay the query's |
| `0` `^` `$` | line start, first non-blank, line end |
| `f` `F` `t` `T {char}`, `;` `,` | find a char, again, back |
| `d` `c` `y {motion}`, `dd` `cc` `yy`, `iw` `aw` | delete, change, yank; the whole query; a word, with its blanks |
| `x` `X`, `D` `C`, `s` `S` | delete the char, the one before; delete, change to the end; substitute char, query |
| `r {char}`, `~` | replace, toggle case |
| `p` `P` | put after, before |
| `u`, `.` | undo, repeat the last change (with the text typed after a `c`) |
| `i` `a` `I` `A` | back to editing: before, after the block; at the start, the end |
| `enter`, `esc` | run the row, close |

**Lines are dynamic** ([ADR 0015](https://github.com/vimado/vimado/blob/docs/adr/0015-dynamic-unnamed-lines.md)):
a screen starts with one line (tag). New line, send, `o` / `O`, a linewise put and `mod+shift+n`
past the end add lines; a line goes when its last client leaves (closes, moves, is cut), and the
last line of a screen stays. A line is labelled by its number and its master's class (`2 firefox`)
unless it was named; an empty line is just its number. Past `max_lines` (20) a new line is
refused with a toast.

**Paragraphs** (#229) are runs of adjacent lines in one ink: no empty line parts them, since
empty lines go. The first line starts in `global_ink`; `t p` starts a paragraph at the cursor line
(the rest of its paragraph takes a fresh ink) or, on a paragraph's first line, joins it to the one
above; `t a{ink}` inks it. A new line joins the cursor line's paragraph. Viewing a line takes its
paragraph's ink as the accent (manga; nahui has one accent).

| | |
|---|---|
| ![Command palette: apps, desk commands and keybindings in one search](screens/palette.png) | ![kill htop stops at its confirmation row](screens/palette-kill.png) |
| ![The palette in nahui midnight: run » prompt, surface-2 body, amber active row](screens/palette-nahui-midnight.png) | ![The launcher in nahui paper](screens/launcher-nahui-paper.png) |

**Layout switcher**: `mod+space` / `mod+shift+space` step while `mod` is held; `esc` closes it.

| | |
|---|---|
| ![Layout switcher, manga](screens/layout-switcher.png) | ![Layout switcher, nahui](screens/layout-switcher-nahui.png) |

**Power · session dialog** (desk menu, `power` in the palette, `ZQ`, `mod+shift+z Q`): `esc` closes it; its commands come from
`config.power` ([CUSTOMIZING.md](CUSTOMIZING.md#core)).

## Modal layer

On by default; `modal = false` turns it off (`{ key = "..." }` moves the entry key,
[CUSTOMIZING.md](CUSTOMIZING.md#modal-layer)). While a mode holds, the bar shows its chip (mode word plus pending keys) and the focused
client's border takes the mode colour; the [key hints](#key-hints) can show the mode's keys.

Rules every mode shares:

- `esc` first clears pending keys and the count; with nothing pending it leaves the mode. That holds
  with any modifiers held: `mod+esc` leaves the mode too. Every mode below normal returns to normal
  mode, unless a global brought you there: then `esc` goes back to insert ([one source](#one-source)).
- `?` opens the command palette on the current mode's keys (or the open sub-state's), in every mode.
- A count is top-row digits typed before the key (keypad digits aren't counts).
- No mode times out, except a client or media mode a global opened (1.5 s without a key).
- The [globals](#one-source) work in every mode, unless the mode binds that key itself.

| | |
|---|---|
| ![Normal mode chip, manga-kami](screens/modal-manga-kami-normal.png) | ![Normal mode chip, nahui-midnight](screens/modal-nahui-midnight-normal.png) |
| **normal** (manga-kami) | **normal** (nahui-midnight) |
| ![Pending keys 3g in the chip, manga-kami](screens/modal-manga-kami-pending.png) | ![Pending keys 3g in the chip, nahui-midnight](screens/modal-nahui-midnight-pending.png) |
| pending keys (`3g`) in the chip | the same in nahui |
| ![Key hint strip in normal mode, manga-kami](screens/keyhint-mode-manga-kami-normal.png) | ![Key hint strip on ^W, nahui-midnight](screens/keyhint-mode-nahui-midnight-window.png) |
| `keyhint` strip in normal mode | the strip on `^W` |

### Normal mode

`mod+;` enters it (`vimado/modes/normal.lua`). Normal mode reads the desktop as a vim document
([ADR 0012](https://github.com/vimado/vimado/blob/docs/adr/0012-the-desktop-as-a-vim-document.md)):
each tag is a line, the clients on it (in `mod+j` order) are its words, and each screen is a
document whose lines come and go ([ADR 0015](https://github.com/vimado/vimado/blob/docs/adr/0015-dynamic-unnamed-lines.md)). A count repeats a motion (`3j`, `2w`), picks a line (`5G`), a screen (`2gt`), a client
(`3^W w`), scales a step (`3^W>`) or repeats a change (`3x`, `2dd`, `3u`).

<!-- gen:keys:normal:start -->
| keys | action |
|------|--------|
| `j` / `k` | next / previous line; focus returns to the line's last client |
| `gg` / `G` / `{n}G` | first / last line / line n |
| `h` / `l`, `0` / `$` | previous / next client on the line, first / last client |
| `w` / `b` / `e` | next / previous client, across lines; end of the line, then the next line's |
| `{` / `}` | first / last line of the paragraph (a run of lines in one ink, `t p`), then of the previous / next one |
| `f{c}` / `F{c}`, `;` / `,` | next / previous client on the line whose class starts with `c`; repeat |
| `*` / `#` | next / previous client of the focused client's class, on any line |
| `^O` / `^I`, `''` | back / forward through jumps (`G`, `gg`, `{`, `}`, `*`, `#`); back to the last one (vim's `` ` `` is gone: `'` does the same here). Jumps follow their line when lines above it come or go; a jump on a deleted line is dropped |
| `m{a-z}`, `'{a-z}` | mark the focused client / jump to it, across lines; the letters show as a badge on its bar tab and its minimap cell; kept across a restart, dropped with the client; while `'` waits for the letter a box lists the marks with their line numbers (hidden once the letter is typed or the key is cancelled) |
| `/`, `n` / `N` | search clients: `/` opens the palette scoped to windows (class or name) and jumps to the pick, then returns to normal mode; `n` / `N` go to the next / previous match of the last query, wrapping across lines (a jump; also a motion: `dn`) |
| `gt` / `gT` / `{n}gt` | next / previous screen / screen n |
| `gu` | jump to the urgent client |
| `>{n}` / `>o` / `>O` | move the client to line n (past the last line: a new line at the end) / to a new line below / above, and follow it |
| `backspace` / `tab` | the last viewed line / the previously focused client |
| `g>` / `g<` | swap every tag, with its view, with the next / previous screen, and follow (multi-head; vim's `:tabmove`) |
| `^W` `h` `j` `k` `l` | focus by direction (`j` / `k` step through clients in max) |
| `^W` `H` `J` `K` `L` | swap with the client in that direction |
| `^W` `w` / `c` / `o` | next client (`{n}^W w`: client n) / close it (a frozen client is thawed first) / maximize (vim's "only") |
| `^W` `C{motion}` / `^W` `CC` | close the clients a motion or text object covers (`^W C ip`, `^W C j`, `^W C G`), `^W CC` the cursor line (`3^W CC`: three); more than one asks first (`enter` or the last key again closes them, `esc` backs out). Closed clients can't come back: `u` restores only the lines that went. `.` repeats it, asking again |
| `^W` `x` / `X` | swap with the next / previous client (vim's exchange) |
| `^W` `enter` | swap with the master (the master takes the focused client's place) |
| `^W` `>` `<` / `+` `-` / `]` `[` / `=` | master width (5 %, 5-95 %) / masters / columns / reset |
| `^W` `T` / `p` | move the client to the next screen / [pointer mode](#pointer-mode) |
| `d{motion}` / `dd` / `x` | cut clients: they hide in a register, never closed (`3dw`, `dG`, `diw`, `dap`, `dic`); a line left empty goes, so `dd` takes the line (on an empty line, just the line); after a linewise cut the cursor lands on the line that moved up into its place, or on the new last line, as in vim |
| `y{motion}` / `yy` | copy clients: a put adds the line (tag) to them, so they show on both |
| `c{motion}` / `cc` | change: cut, then launch an app into the gap (as `a`; leaves normal mode) |
| `p` / `P` | put after / before the focused client; a linewise cut or copy (`dd`, `yy`, `dj`, `dap`) comes back as new lines below / above the cursor line, with their names; `xp` swaps two |
| `J` | join the next line's clients onto this one (`3J`: the next two); the joined lines go |
| `"{a-z}` | name the register for the next `d` `y` `c` `x` `p` `P`; `"{A-Z}` appends; `"1`..`"9` hold the last cuts, `"0` the last copy. A cut client no register holds any more shows again |
| `a` / `A` / `I` | launch an app, placed after the cursor / at the end of the line / as master (leaves normal mode; vimado spawns the pick, so the window of that process, a child of it or its startup id is placed if it maps within 5 s; if the process exits 0 first, a hand-off to a running instance (Firefox, `kitty --single-instance`, Electron), the first app window in those 5 s is; after Escape nothing is; a `launcher_cmd` places the first app window that maps while it runs or within 5 s of it exiting 0, none after any other exit) |
| `o` / `O` | launch an app onto a new line below / above (an empty neighbour line is reused; the line is made when the app maps, so a cancelled launch leaves none) |
| `i` | leave normal mode into the focused client |
| `.` | repeat the last change (`3.`: with count 3); a visual change repeats on as many clients / lines; a repeated `c` launches again; a repeated close (`^W C`) of several clients asks again, `.` or `enter` runs it |
| `q{a-z}`, `q{A-Z}`, `q` | record a [macro](#macros) into that letter / append to it; `q` again stops (the chip shows an `@a` badge) |
| `@{a-z}`, `@@` | replay that macro (`3@a`: three times) / the last one replayed |
| `v` / `V` | [visual mode](#visual-mode) |
| `u` | undo the last change (`3u`: the last three) |
| `:` | command palette (`esc` returns to normal mode; running a row leaves it) |
| `M` / `z` | [media mode](#media-mode) / [client mode](#client-mode) |
| `t` | the [tag leader](#tag-leader): the tag's layout, gap and fill policy, tags to the next screen, new line, restore |
| `r` / `enter` | launcher (leaves normal mode) / terminal |
| `s` | the [launch substate](#launch-substate): one letter per default app (`s w` the browser, `s o w` it on a new line below) |
| `` ` `` | the [scratchpads](#scratchpads) leader, with a `scratch` knob: `` ` `` + an entry's key toggles it |
| `space` / `S-space` | next / previous layout (the switcher pops up) |
| `ZZ` / `ZQ` | leave normal mode / session dialog (leaves normal mode) |
| `Zb` / `Zi` / `Zs` / `Zn` | toggle the gutter / next keyboard layout (with more than one loaded) / keybinding help / dismiss all notifications |
| `Zw` | next wallpaper, when the screen's `wallpaper_images` entry rotates a directory (`mod+shift+z w`) |
| `Zt` | toggle a day/night theme pair: restarts awesome in the other theme until the next scheduled switch (`mod+shift+z t`; [THEMES.md](THEMES.md#day-and-night)) |
| `Zc` | open the vimado config (`$VIMADO_CONFIG`, else `~/.config/vimado/config.lua`) in the `editor` knob, in the `terminal`; also the palette's `open vimado config`. No global by default: `keys = { ["mod+F2"] = { "Z", "c" } }` |
| `Zf` | fold / open the monitoring widgets (gutter and nahui bar; the `fold` knob says which fold, [CUSTOMIZING.md](CUSTOMIZING.md)); kept across a restart (`mod+shift+z f`) |
| `ZR` / `Z^Q` | restart / quit awesome |
| `ga` | toggle vimado AI chat (with `ai` on; [ai.md](ai.md)) |
| `Zz` | zen mode: hide the bars, the gutter and the idle keyhint; a hover on the screen edge or any mode brings them back, clients keep one slim title strip. Global, or per line with `zen.scope = "line"` ([CUSTOMIZING.md](CUSTOMIZING.md)); kept across a restart (`mod+shift+z z`) |
| `Zh` | open vimado's docs (README first) in the `docs.viewer`, in the `terminal`; the palette's `help [doc [section]]` picks a doc, `help adr [n\|words]` an ADR from the `docs/adr` branch ([CUSTOMIZING.md](CUSTOMIZING.md)) |
| `Zk` | show / hide the on-screen keyboard, docked under the focused screen (`mod+shift+z k`; also the palette's `osk` and the bar button at touch / tv; [CUSTOMIZING.md](CUSTOMIZING.md#on-screen-keyboard)) |
| `gh` / `gl` / `gk` / `gj` / `gs` / `ge` / `gm` | scroll layout: scroll the strip one column left / right (`{n}gh`: n columns), one row up / down on a portrait screen's vertical strip (`{n}gk`: n rows), put the cursor's word at the start / end edge, centre it (no-op in other layouts; width: client mode `z H` / `z L`, a row's height also `z K` / `z J`) |
| `^H` `^J` `^K` `^L` | move the focused floating client left / down / up / right (`{n}`: n steps; tiled: nothing, a dock stays at its edge), as `z` `h` `j` `k` `l` without client mode |
| `^W` `f` / `F` | next / previous floating client on the screen (`{n}`: n on), tiled ones skipped |
| `^W` `g` / `G` | gather the line's floating clients that stray off the workarea back into it / also bring every other screen's floating clients to this line |
| `^W` `s` / `S` | next / previous sticky client on the screen, the pin board |
| `^W` `tab` | focus the other layer: from a floating client the last focused tiled one, from a tiled one the last floating one (i3's `focus mode_toggle`) |
| `^W` `z` | hide the line's floating clients; again shows them (kept across a restart) |
| `M-h` `M-j` `M-k` `M-l` | resize the focused floating client: narrower / taller / shorter / wider (`{n}`: n steps), as `z` `H` `J` `K` `L` without client mode |
| `^W` `P{motion}` / `^W` `PP` / `^W` `U` | pin the clients a motion or text object covers (`^W P iw` the focused client, `^W P ip` the paragraph's), `^W PP` the cursor line (`{n}`: n lines): they leave the line's words for the pin board (sticky, on every line; `^W s` steps through them) / unpin the focused sticky client: it lands after the cursor's word on the line, as `a` places a launch. `u` undoes both, `.` repeats them |
<!-- gen:keys:normal:end -->

`a` `A` `I` `o` `O`, then a window: the launcher also lists the windows once a query is typed (below
the apps, glyph `▢`; the focused one last; cut ones are left to `p`): `enter` moves the picked window
to that key's place (it leaves its other lines, and a line it empties goes), `shift+enter` copies it
there (it stays on its lines too). `u` undoes it, `.` places the same window again from the new
cursor; no register changes, and a pick that changes nothing records nothing.

Text objects, after `d` `y` `c` and in visual mode: `iw` / `aw` the client, `ip` / `ap` the
paragraph (its lines; `yap` keeps their ink, so `p` puts it back as a paragraph of its own, while
`yip` `p` lines join the paragraph they land in), `ic` the clients of the focused client's class. A key that isn't bound after an operator
or a `"x` cancels it, as in vim.

| | |
|---|---|
| ![Letter marks on the bar tab, manga-kami](screens/marks-manga-kami.png) | ![Letter marks on the bar tab, nahui-midnight](screens/marks-nahui-midnight.png) |
| marks `a` and `b` on their tab and minimap cell (manga) | the same in nahui |

### Tag leader

`t` in normal mode (`vimado/modes/normal/tag.lua`, after vivid's tag mode): one key acts on the
active tag, then normal mode again (vivid stayed in the mode). Masters, columns and master width
are under `^W`.

<!-- gen:keys:tag:start -->
| keys | action |
|------|--------|
| `t l` + `f` `a` `h` `m` `u` `g` | layout: floating / fair / fair rows / max / fullscreen / magnifier |
| `t l` + `l` `r` `b` `t` | tile, the letter names the master's side: left / right / bottom / top |
| `t /` | toggle the master fill policy (expand / master width) |
| `t g i` / `t g d` | gap +1 / −1 px at 96 dpi, scaled by the DPI (`3tgi`: +3) |
| `t s` | move the tag to the next screen and follow it (multi-head) |
| `t o` | move every other tag of this screen to the next one (multi-head) |
| `t n` | new line: stay on an empty line, else go to an empty next line, else insert one below |
| `t r` | restore the line's minimized client; with several, pick one in the palette (a gutter ghost cell's click restores one too) |
| `t 1` … `t 9` | view line n alongside this one |
| `t c` | rename the line: the palette opens on `rename `; type a name, or `enter` on the bare row to clear it (the master's class labels it again) |
| `t i` + `1` … `9` | move the line to line n (vim's `:m`; past the end: last) |
| `t i j` / `t i k` | move the line one down / up (`3tij`: three) |
| `t v` | pin the line, or unpin it: a pinned line stays when its last client leaves (`dd` still takes it) |
| `t e c` / `t e n` / `t e w` | explode the line: one line per class / per client title / per client, below it in order; the first group stays |
| `t i t` / `t i z` / `t i b` | move the line to the top / middle / bottom (vivid's `zt` / `zz` / `zb`); the palette's `:m {address}` moves it below a line, as vim's (`:m0`, `:m$`, `:m+1`, `:m-2`) |
| `t z d` / `t z E` | delete the cursor line's fold / every fold; the lines stay (vim's `zd` / `zE`) |
| `t z f{motion}` / `t z F` | fold the lines a motion or text object covers, closed (vim's `zf`: `t z f j`, `t z f i p`); `t z F` folds n lines (`3tzF`). A closed fold is one line to `j` / `k`, `dd` and the bars; viewing a line inside it opens it |
| `t z R` / `t z M` | open / close every fold (vim's `zR` / `zM`); the palette's `g/pat/fold` folds the lines a pattern matches |
| `t z o` / `t z c` / `t z a` | open / close / toggle the cursor line's fold (vim's `zo` / `zc` / `za`) |
| `t a` + `r` `g` `y` `b` `m` `c` `w` `k` | ink the paragraph red / green / yellow / blue / magenta / cyan / white / black (a neighbour's ink joins the two) |
| `t p` | a paragraph (a run of lines in one ink) starts at this line, the rest of it in a fresh ink; on a paragraph's first line, join it to the one above |
| `t l s` | bsp, split the focused |
| `t l c` | scroll, columns |
<!-- gen:keys:tag:end -->

`t i` and `t e` are changes: `u` undoes them. vivid's other line keys have one home each
(ADR 0016): its `t d` is `dd`, `t e e` is `t e c`, and client mode's `z` / `o` (send to a new
line) are `>o`.

### Launch substate

`s` in normal mode, or `mod+s` (`vimado/modes/normal/launch.lua`, #265): one letter starts the
default app for a role and leaves normal mode. An insert key first places it as that key does
(`s o w`: the browser on a new line below; `s A t`: a terminal at the end of the line). The key
hint names the app each letter resolves to; a role with none reads `none`, and its letter toasts
why. Where the apps come from: [CUSTOMIZING.md](CUSTOMIZING.md#launch-substate).

<!-- gen:keys:launch:start -->
| keys | role |
|------|------|
| `s t` | terminal |
| `s f` | files |
| `s w` | web |
| `s m` | mail |
| `s e` | editor |
| `s p` | music |
| `s` + `a` `A` `I` `o` `O` + a role | the role's app, placed as `a` `A` `I` `o` `O` place a launch |
<!-- gen:keys:launch:end -->

`a` `A` `I` `o` `O` stay placement keys in the substate, so your own letters can't take them. The
`launch` knob adds, overrides or drops letters ([CUSTOMIZING.md](CUSTOMIZING.md#your-own-letters)).

### Scratchpads

`` ` `` in normal mode, or ``mod+` `` (`vimado/modes/normal/scratch.lua`, #287), then an entry's
`key` toggles that scratchpad and leaves normal mode: it spawns the window if there is none, shows
and focuses it on the focused screen if it is hidden or elsewhere, and hides it if it is shown and
focused. It also hides when another window takes the focus, unless its entry sets
`hide_on_unfocus = false`. No default entries: without a `scratch` knob there is no leader; with one, vimado owns
`` ` `` (a `mode_keys` binding of it is a startup clash). Entries:
[CUSTOMIZING.md](CUSTOMIZING.md#scratchpads). One entry on its own combo: a `keys` key path,
``["mod+F12"] = { "`", "t" }``.

### Macros

`q{a-z}` in normal mode, or `mod+q` then the letter from insert (`vimado/modes/normal/macros.lua`,
#281), records every key the modes get until a `q` at a mode's root (or `mod+q`) stops: normal,
visual and client mode keys, the substates, counts and `esc`, and the `mod+` keys pressed from
insert as their normal keys. Keys typed into apps aren't recorded, and neither is palette input.
`q{A-Z}` appends; an empty recording clears the letter. The bar's mode chip shows an `@a` badge while
recording, beside the idle word when no mode holds. Macros have their own letters: `"ap` and `@a` don't interact.

`@{a-z}` replays one (`@` has no `mod+` key: `mod+shift+2` moves to tag 2), `3@a` three times,
`@@` the last one. A step that leaves normal mode (a launch, `esc`) comes back to it for the next
key. A launch waits for its window: `s{role}` or `s o{role}` and then keys that move it work, and
a launch that is cancelled or whose window doesn't map within 5 s stops the replay. A replay stops
with a toast (`@a stopped at step 2 (j): ...`) at the first key that does nothing (a motion that
can't move, a put from an empty register, an unset mark, a launch that started nothing, an
unbound key), at the palette (`a` `A` `I` `o` `O` without a role, `:`, `/`: carry on by hand),
past 10 nested `@` or past 2000 keys. Macros survive `awesome.restart()` and go at logout.

### Visual mode

`v` (clients from here) or `V` (whole lines) in normal mode (`vimado/visualmode.lua`). The selection
shows as `c.marked`; a `V` over several tags views them together.

<!-- gen:keys:visual:start -->
| keys | action |
|------|--------|
| normal-mode motions (`j k G gg h l 0 $ w b e { } f F ; , * # n N`) | extend the selection |
| `iw` `aw` `ip` `ap` `ic` | select that text object |
| `space` | toggle the client under the cursor |
| `v` / `V` | switch to clients / lines; the current kind's key leaves |
| `d` `x` / `y` / `c` | cut / copy / change the selection, then normal mode |
| `"{a-z0-9}` then `d` `x` `y` `c` | the same into that register (`"{A-Z}` appends) |
| `^W` `c` | close the selection's clients (`v`) or lines (`V`); more than one asks first (`enter` or `c` again closes them, `esc` backs out). They can't come back: `u` restores only the lines that went |
<!-- gen:keys:visual:end -->

Undo goes on normal mode's stack: `u` from normal undoes a visual change.

![Visual mode: the selected client and the visual chip, manga-kami](screens/modal-manga-kami-visual.png)

### Client mode

`z` in normal mode, or `mod+z` (`vimado/clientmode.lua`): every action about one client. Steps are
20 px (scaled by DPI) times the count. From `mod+z` it stays until 1.5 s pass without a key.

<!-- gen:keys:client:start -->
| keys | action |
|------|--------|
| `h` `j` `k` `l` | move a floating client left / down / up / right (tiled, maximized or fullscreen: nothing) |
| `H` / `L` | floating: narrower / wider (60 px minimum); tiled: master width −/+ 5 %; scroll: column width (a vertical strip's row height), next preset |
| `K` / `J` | floating: shorter / taller; tiled (tile layouts): the client's share of its column −/+ 5 %, never under 5 %; vertical scroll: row height, next preset |
| `f` / `o` | toggle floating / raise (maximize is `^W o`) |
| `m` / `n` | toggle the mark (the visual-mode selection; the flag survives a restart, #806) / minimize |
| `z` | freeze / thaw the client's process (SIGSTOP/SIGCONT; every client of that pid together; dashed border + `frozen` in the titlebar; thawed when its last window goes and on awesome exit/restart) |
| `g1` … `g9` | place on a 3x3 grid of the workarea, top left … bottom right, keeping the size (a tiled client floats first) |
| `\` / `\|` | toggle maximized horizontally / vertically |
| `y` / `t` / `b` / `s` | toggle fullscreen / keep on top / keep below / sticky (unpinning places it as `^W U`) |
| `-` / `=` | opacity −/+ 10 % (needs a compositor, picom) |
| `,` | toggle the titlebar (shown or hidden again when the client floats or tiles) |
| `r` / `i` | re-apply the rules / toast the client's class, title and state |
| `p` `h` `j` `k` `l` | dock the client to the left / bottom / top / right screen edge: it floats, the layout tiles the rest (`dock.size`, 1/3, for a tiled client; a floating one keeps its size); the same key or `pp` undocks. `H` `L` / `K` `J` resize it at its edge; `h` `j` `k` `l` and `g1`…`g9` leave a dock be |
<!-- gen:keys:client:end -->

Freeze (`z`) refuses awesome itself and session programs such as the lock, the audio server and the bus. Two windows of
one process freeze together.

![Client mode chip, manga-kami](screens/modal-manga-kami-client.png)

### Media mode

`M` in normal mode or `mod+shift+m` (`vimado/mediamode.lua`; from `mod+shift+m` it stays until 1.5 s
pass without a key; `esc` goes back to normal mode either way). mpd first, playerctl for what MPRIS
can do (no library search or repeat there). Counts are not used.

<!-- gen:keys:media:start -->
| keys | action |
|------|--------|
| `h` / `l` | seek −/+ 5 % of the track |
| `j` / `k` | player volume −/+ 5 |
| `r` / `R` | toggle random / repeat |
| `space` | play / pause |
| `n` / `p` | next / previous track |
| `/` | search the mpd library in the palette (fuzzy, as the launcher); the pick replaces the queue and plays. Leaves every mode |
| the keys with a global of their own | as their [global](#global-keys): screenshot screen, screenshot region, screenshot window, volume down, mute, next track, play / pause, previous track, volume up, brightness down, brightness up |
<!-- gen:keys:media:end -->

![Media mode chip, manga-kami](screens/modal-manga-kami-media.png)

### Pointer mode

`^W p` in normal mode or `mod+w p` (`vimado/pointer.lua`): a recursive 3x3 grid over the
screen holding the pointer. Each pick narrows the grid into that cell and moves the pointer to
its centre; below a 24 px cell the grid stops shrinking and only the pick moves. `esc` puts the
pointer back where it was and returns to normal mode.

<!-- gen:keys:pointer:start -->
| keys | action |
|------|--------|
| `u` `i` `o` / `j` `k` `l` / `m` `,` `.` | pick a cell (top / middle / bottom row) |
| `space` / `enter` | left-click there, then leave every mode |
| `r` | right-click there, then leave every mode |
<!-- gen:keys:pointer:end -->

| | |
|---|---|
| ![Pointer mode grid, manga-kami](screens/modal-manga-kami-pointer.png) | ![Pointer mode grid, nahui-midnight](screens/modal-nahui-midnight-pointer.png) |

### Key hints

`keyhint` ([CUSTOMIZING.md](CUSTOMIZING.md#core)) is off by default. `true` shows the strip: five
globals while no client has focus, and every key of a mode while one holds, wrapped into rows and ending in `? help`.
`{ show = "timeout", timeout = 600 }` shows the panel when no key follows within 600 ms of entering
a mode or a sub-state (which-key style); `{ show = "key", key = "F1" }` toggles it with the key in
any mode; `{ show = "palette", timeout = 600 }` opens the `?` palette on the mode's keys instead (Enter
runs the key in the mode, Escape returns to it). The panel lists every labelled key of the mode, or of the open sub-state (`^W window`), in
columns, and never drops one. The key and `?` are kept by every mode, as `esc` is.

| | |
|---|---|
| ![Key hint panel: every key of normal mode, manga-kami](screens/keyhint-panel-manga-kami-normal.png) | ![Key hint panel on ^W, nahui-midnight](screens/keyhint-panel-nahui-midnight-window.png) |
| the panel in normal mode (manga) | on `^W` (nahui) |
