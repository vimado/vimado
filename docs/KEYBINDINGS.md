# Keybindings

`mod` is `modkey` (default `Mod4`, Super; [CUSTOMIZING.md](CUSTOMIZING.md#core)). The keys below
are the defaults; `mod+s` lists the live ones, and the command palette (`mod+p`) searches them.

- [One source](#one-source): mode actions, with the global keys as a subset
- [Global keys](#global-keys)
- [Mouse](#mouse)
- [Popups](#popups): command palette, layout switcher, power dialog
- [Modal layer](#modal-layer): [normal](#normal-mode), [visual](#visual-mode),
  [client](#client-mode), [media](#media-mode), [pointer](#pointer-mode)

## One source

Every vimado key is an action in a mode keytable (`vimado/modes/normal/*.lua`). An action that also has
a global key carries that combo, and vimado binds those combos as the global keys (`vimado/bindings.lua`,
[ADR 0014](https://github.com/vimado/vimado/blob/docs/adr/0014-one-keybinding-source-modal-by-default.md)).
So each global key below has a mode key that runs the same action. Most of them sit under normal
mode's `space` leader: `space r` is `mod+r`, `space 3` is `mod+3`.

- The modal layer is on by default. With `modal = false` only the global keys are bound, as
  before, and the mode-entry keys (`mod+;`, `mod+shift+m`, `mod+shift+p`) are not.
- While a mode holds the keyboard, the global keys from the table below that have a mode key still
  run; a key the current mode binds itself wins, and a global key drops the pending keys and count.
  Three keys don't pass through: `modal.key` (`mod+;`, which only enters normal mode), vimado AI's
  `mod+g`, and `mod+esc`, which leaves the mode like `esc`.
  - A mode reads keys by symbol, not by position (awesome 4.3's keygrabber reports no keycode). The tag
    keys bind keycodes, so inside a mode `mod+1..9` passes through only where the digit row types
    digits (not on AZERTY), and `mod+shift+1..9` only on a `us` layout, where `!@#…` map back to the
    digits. Elsewhere, use `space 1..9` and `space >1..9`. For the same reason, with NumLock on,
    `mod` + a keypad digit views that tag inside a mode, though it does nothing outside one.
- `keys` in your config moves a global key or drops it, by its description; its mode key stays
  ([CUSTOMIZING.md](CUSTOMIZING.md#keys)).

## Global keys

| keys | mode key | action |
|------|----------|--------|
| `mod+r` | `space r` | launcher |
| `mod+p` | `:` | command palette |
| `mod+enter` | `space enter` | terminal |
| `mod+space` / `mod+shift+space` | `space space` / `space S-space` | next / prev layout; a switcher popup stays up while `mod` is held (`esc` closes it) |
| `mod+1..9` | `space 1..9` | view line n (past the last line: the last one) |
| `mod+ctrl+1..9` | `space ^1..^9` | view line n alongside |
| `mod+b` | `space b` | toggle aux side bar |
| `mod+shift+1..9` | `space >1..9` | move client to line n (past the last line: a new line at the end) |
| `mod+shift+o` | `space >o` (`space >O` above, mode only) | move client to a new line below, and follow it |
| `mod+ctrl+o` | `space ^o` | new line: stay on an empty line, else go to an empty next line, else insert one below |
| `mod+j` / `mod+k` | `space j` / `space k` | focus next / prev |
| `mod+shift+j` / `mod+shift+k` | `space J` / `space K` | swap with the next / prev client |
| `mod+tab` | `space tab` | focus the previous client |
| `mod+left/right`, `mod+esc` | `space left/right`, `space backspace` | previous / next line, last viewed line |
| `mod+ctrl+j/k` | `gt` / `gT` | focus next/prev screen |
| `mod+o` | `^W T` | move client to the next screen |
| `mod+u` | `space u` | jump to urgent client |
| `mod+h/l` | `space h` / `space l` | shrink/grow master |
| `mod+shift+c` | `^W q` | close client (thaws a frozen one first) |
| `mod+m` | `space m` | toggle mark |
| `mod+ctrl+m` | `^W o` | maximize |
| `mod+f` / `mod+n` / `mod+ctrl+n` | `space f` / `space n` / `space ^N` | fullscreen / minimize / restore a minimized client |
| `mod+t` | `space t` | keep the client on top |
| `mod+shift+z` | `space Z` | freeze / thaw the client's process (SIGSTOP/SIGCONT; every client of that pid together; dashed border + `frozen` in the titlebar; thawed when its last window goes and on awesome exit/restart) |
| `mod+shift+n` | `space N` | dismiss all notifications |
| `mod+ctrl+space` | `^W f` | toggle floating |
| `mod+i` | `space i` | next keyboard layout (with more than one loaded) |
| `mod+s` | `space s` | keybinding help |
| `mod+shift+r` | `space R` | restart awesome |
| `mod+ctrl+q` | `space ^Q` | quit awesome |
| `mod+g` | | vimado AI chat (when `ai` is on; `ai.keybinding`, [ai.md](ai.md#configuration)); bound by vimado AI itself, so it has no mode key and doesn't run inside a mode |
| `mod+;` | | enter [normal mode](#normal-mode) (the key is `modal.key`) |
| `mod+shift+m` | `M` | enter [media mode](#media-mode) |
| `mod+shift+p` | `^W p` | enter [pointer mode](#pointer-mode) |
| volume up / down / mute keys | `space` + the key | volume ±5 % / mute (pamixer, amixer fallback); the vol cell and an OSD follow |
| play / next / prev keys | `space` + the key | player (mpc, playerctl fallback) |
| brightness up / down keys | `space` + the key | backlight ±5 % (brightnessctl), shown in an OSD |
| `print` | `space print` | screenshot a region: PNG saved to `Screenshots/` in the pictures dir (`$XDG_PICTURES_DIR`, `user-dirs.dirs`, else `~/Pictures`), copied to the clipboard, path toasted (maim + xclip); `screenshot_cmd` replaces it |
| `shift+print` | `space S-print` | screenshot the focused window, same save, copy and toast |
| `mod+print` | `space ^print` | screenshot the whole screen, same save, copy and toast |

The mode-entry keys follow `modkey`. `mod+shift+m` and `mod+shift+p` can be moved with `keys`. A
combo something else already holds is skipped with a warning in awesome's log, and so is
`modal.key`.

## Mouse

| where | button | action |
|-------|--------|--------|
| desktop | right-click | desk menu (`esc` / left-click closes it) |
| desktop | left-click | close the desk menu and the command palette |
| client | `mod` + left-drag / right-drag | move / resize |
| titlebar | left-drag / right-drag | move / resize |
| taglist (top bar), minimap line number (aux bar) | left-click | view only that line |
| minimap cell (aux bar) | left-click | view its line and focus that client |
| taglist | `shift` / `ctrl` + click, right-click | view the tag alongside |
| layout cell | left / right-click | next / previous layout |
| tasklist | left-click | focus the client; on the focused one, minimize it |
| launcher button / aux toggle | left-click | launcher / toggle the aux bar |
| keyboard cell | left-click | next keyboard layout |
| vol cell | scroll / left-click | volume up and down / mute |
| now-playing (aux bar) | left-click play | play / pause |

## Popups

**Command palette** (`mod+p`, or `:` in normal mode): type to filter by name, category or keys
(`ctl` finds quit), `↑↓` to move, `enter` (or keypad enter) to run, `esc` / `ctrl+g` / `ctrl+c`
to close. Rows like `mod+1..9` are reference only. Three more sources answer to the query:
**windows** and **lines** (a client ranks by class before name; `enter` jumps), **`kill <name>`**
(your own processes; `enter` asks, a second `enter` runs `pkill -x`, `esc` backs out) and
**`rename <name>`** (names the cursor line for the session; a bare `rename` clears the name, and
the master's class labels it again). The palette never evaluates typed text.

**Lines are dynamic** ([ADR 0015](https://github.com/vimado/vimado/blob/docs/adr/0015-dynamic-unnamed-lines.md)):
a screen starts with one line (tag). New line, send, `o` / `O`, a linewise put and `mod+shift+n`
past the end add lines; a line goes when its last client leaves (closes, moves, is cut), and the
last line of a screen stays. A line is labelled by its number and its master's class (`2 firefox`)
unless it was named; an empty line is just its number. Past `max_lines` (20) a new line is
refused with a toast.

| | |
|---|---|
| ![Command palette: apps, desk commands and keybindings in one search](screens/palette.png) | ![kill htop stops at its confirmation row](screens/palette-kill.png) |

**Layout switcher**: `mod+space` / `mod+shift+space` step while `mod` is held; `esc` closes it.

| | |
|---|---|
| ![Layout switcher, manga](screens/layout-switcher.png) | ![Layout switcher, nahui](screens/layout-switcher-nahui.png) |

**Power · session dialog** (desk menu, `ZQ`): `esc` closes it; its commands come from
`config.power` ([CUSTOMIZING.md](CUSTOMIZING.md#core)).

## Modal layer

On by default; `modal = false` turns it off (`{ key = "..." }` moves the entry key,
[CUSTOMIZING.md](CUSTOMIZING.md#modal-layer)). While a mode holds, the bar shows its chip (mode word plus pending keys) and the focused
client's border takes the mode colour; with `keyhint = true` the bottom strip shows the mode's
keys.

Rules every mode shares:

- `esc` first clears pending keys and the count; with nothing pending it leaves the mode. That holds
  with any modifiers held: `mod+esc` leaves the mode too, rather than viewing the last tag. Every
  mode below normal returns to normal mode, however you entered it.
- A count is top-row digits typed before the key (keypad digits aren't counts).
- No mode times out.
- The [global keys](#global-keys) with a mode key work in every mode, unless the mode binds that key
  itself ([exceptions](#one-source)).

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

| keys | action |
|------|--------|
| `j` / `k` | next / previous line; focus returns to the line's last client |
| `gg` / `G` / `{n}G` | first / last line / line n |
| `h` / `l`, `0` / `$` | previous / next client on the line, first / last client |
| `w` / `b` / `e` | next / previous client, across lines; end of the line, then the next line's |
| `{` / `}` | previous / next empty line |
| `f{c}` / `F{c}`, `;` / `,` | next / previous client on the line whose class starts with `c`; repeat |
| `*` / `#` | next / previous client of the focused client's class, on any line |
| `^O` / `^I`, `''` | back / forward through jumps (`G`, `gg`, `{`, `}`, `*`, `#`); back to the last one (two backticks too). Jumps follow their line when lines above it come or go; a jump on a deleted line is dropped |
| `m{a-z}`, `'{a-z}` / `` `{a-z} `` | mark the focused client / jump to it, across lines; the letters show as a bubble on its task and in the nahui titlebar; per session, dropped with the client |
| `/`, `n` / `N` | search clients: `/` opens the palette scoped to windows (class or name) and jumps to the pick, then returns to normal mode; `n` / `N` go to the next / previous match of the last query, wrapping across lines (a jump; also a motion: `dn`) |
| `gt` / `gT` / `{n}gt` | next / previous screen / screen n |
| `g>` / `g<` | swap every tag, with its view, with the next / previous screen, and follow (multi-head; vim's `:tabmove`) |
| `^W` `h` `j` `k` `l` | focus by direction (`j` / `k` step through clients in max) |
| `^W` `H` `J` `K` `L` | swap with the client in that direction |
| `^W` `w` / `q` `c` / `o` / `f` | next client (`{n}^W w`: client n) / close it (a frozen client is thawed first; `mod+shift+c`) / maximize (`mod+ctrl+m`) / toggle floating (`mod+ctrl+space`) |
| `^W` `>` `<` / `+` `-` / `]` `[` / `=` | master width (5 %, 5-95 %) / masters / columns / reset |
| `^W` `space` / `S-space` | next / previous layout |
| `^W` `T` / `p` / `m` | move the client to the next screen / [pointer mode](#pointer-mode) / [client mode](#client-mode) |
| `d{motion}` / `dd` / `x` | cut clients: they hide in a register, never closed (`3dw`, `dG`, `diw`, `dap`, `dic`); a line left empty goes, so `dd` takes the line (on an empty line, just the line) |
| `y{motion}` / `yy` | copy clients: a put adds the line (tag) to them, so they show on both |
| `c{motion}` / `cc` | change: cut, then launch an app into the gap (as `a`; leaves normal mode) |
| `p` / `P` | put after / before the focused client; a linewise cut or copy (`dd`, `yy`, `dj`, `dap`) comes back as new lines below / above the cursor line, with their names; `xp` swaps two |
| `J` | join the next line's clients onto this one (`3J`: the next two); the joined lines go |
| `"{a-z}` | name the register for the next `d` `y` `c` `x` `p` `P`; `"{A-Z}` appends; `"1`..`"9` hold the last cuts, `"0` the last copy. A cut client no register holds any more shows again |
| `a` / `A` / `I` | launch an app, placed after the cursor / at the end of the line / as master (leaves normal mode; the app rofi starts is placed on the cursor's line if it maps within 5 s of rofi closing; after Escape nothing is) |
| `o` / `O` | launch an app onto a new line below / above (an empty neighbour line is reused; the line is made when the app maps, so a cancelled launch leaves none) |
| `i` | leave normal mode into the focused client |
| `.` | repeat the last change (`3.`: with count 3); a visual change repeats on as many clients / lines; a repeated `c` launches again |
| `v` / `V` | [visual mode](#visual-mode) |
| `u` | undo the last change (`3u`: the last three) |
| `:` | command palette (`esc` returns to normal mode; running a row leaves it) |
| `M` | [media mode](#media-mode) |
| `t` | the [tag leader](#tag-leader): the tag's layout, gap and fill policy, tags to the next screen |
| `ZZ` / `ZQ` | leave normal mode / session dialog (leaves normal mode) |
| `space` | the desktop leader: the global keys without `mod` (`space r` launcher, `space 3` line 3, `space >3` move to line 3, `space >o` move to a new line; [table](#global-keys)). `space r` leaves normal mode, because rofi grabs the keyboard |

Text objects, after `d` `y` `c` and in visual mode: `iw` / `aw` the client, `ip` / `ap` the line
(tag), `ic` the clients of the focused client's class. A key that isn't bound after an operator
or a `"x` cancels it, as in vim.

| | |
|---|---|
| ![Letter marks as bubbles on the tasks, manga-kami](screens/marks-manga-kami.png) | ![Letter marks in the titlebar, nahui-midnight](screens/marks-nahui-midnight.png) |
| marks `a` and `b` on their tasks (manga) | in the titlebar (nahui) |

### Tag leader

`t` in normal mode (`vimado/modes/normal/tag.lua`, after vivid's tag mode): one key acts on the
active tag, then normal mode again (vivid stayed in the mode). Masters, columns and master width
are under `^W`.

| keys | action |
|------|--------|
| `t l` + `f` `a` `h` `m` `u` `g` | layout: floating / fair / fair rows / max / fullscreen / magnifier |
| `t l` + `l` `r` `b` `t` | tile, the letter names the master's side: left / right / bottom / top |
| `t /` | toggle the master fill policy (expand / master width) |
| `t g i` / `t g d` | gap +1 / −1 px at 96 dpi, scaled by the DPI (`3tgi`: +3) |
| `t s` | move the tag to the next screen and follow it (multi-head) |
| `t o` | move every other tag of this screen to the next one (multi-head) |

### Visual mode

`v` (clients from here) or `V` (whole lines) in normal mode (`vimado/visualmode.lua`). The selection
shows as `c.marked`; a `V` over several tags views them together.

| keys | action |
|------|--------|
| normal-mode motions (`j k G gg h l 0 $ w b e { } f F ; , * # n N`) | extend the selection |
| `iw` `aw` `ip` `ap` `ic` | select that text object |
| `space` | toggle the client under the cursor |
| `v` / `V` | switch to clients / lines; the current kind's key leaves |
| `d` `x` / `y` / `c` | cut / copy / change the selection, then normal mode |
| `"{a-z0-9}` then `d` `x` `y` `c` | the same into that register (`"{A-Z}` appends) |
| `esc` | back to normal mode |

Undo goes on normal mode's stack: `u` from normal undoes a visual change.

![Visual mode: the selected client and the visual chip, manga-kami](screens/modal-manga-kami-visual.png)

### Client mode

`^W m` in normal mode (`vimado/clientmode.lua`). Steps are 20 px (scaled by DPI) times the count.

| keys | action |
|------|--------|
| `h` `j` `k` `l` | move a floating client left / down / up / right (tiled, maximized or fullscreen: nothing) |
| `H` / `L` | floating: narrower / wider (60 px minimum); tiled: master width −/+ 5 % |
| `K` / `J` | floating: shorter / taller; tiled: the client's share of its column −/+ 5 % |
| `f` / `m` / `o` | toggle floating / toggle maximize / raise |
| `g1` … `g9` | place on a 3x3 grid of the workarea, top left … bottom right, keeping the size (a tiled client floats first) |
| `\` / `\|` | toggle maximized horizontally / vertically |
| `y` / `t` / `b` / `s` | toggle fullscreen / keep on top / keep below / sticky |
| `-` / `=` | opacity −/+ 10 % (needs a compositor, picom) |
| `,` | toggle the titlebar (shown or hidden again when the client floats or tiles) |
| `r` / `i` | re-apply the rules / toast the client's class, title and state |
| `esc` | back to normal mode |

![Client mode chip, manga-kami](screens/modal-manga-kami-client.png)

### Media mode

`M` in normal mode or `mod+shift+m` (`vimado/mediamode.lua`). mpd first, playerctl for what MPRIS
can do (no library search or repeat there). Counts are not used.

| keys | action |
|------|--------|
| `h` / `l` | seek −/+ 5 % of the track |
| `j` / `k` | volume −/+ 5 |
| `r` / `R` | toggle random / repeat |
| `space` | play / pause |
| `n` / `p` | next / previous track |
| `/` | search the mpd library in rofi; the pick replaces the queue and plays. Leaves every mode |
| `esc` | back to normal mode (also when entered with `mod+shift+m`) |

![Media mode chip, manga-kami](screens/modal-manga-kami-media.png)

### Pointer mode

`^W p` in normal mode or `mod+shift+p` (`vimado/pointer.lua`): a recursive 3x3 grid over the
screen holding the pointer. Each pick narrows the grid into that cell and moves the pointer to
its centre; below a 24 px cell the grid stops shrinking and only the pick moves.

| keys | action |
|------|--------|
| `u` `i` `o` / `j` `k` `l` / `m` `,` `.` | pick a cell (top / middle / bottom row) |
| `space` / `enter` | left-click there, then leave every mode |
| `r` | right-click there, then leave every mode |
| `esc` | put the pointer back where it was and return to normal mode |

| | |
|---|---|
| ![Pointer mode grid, manga-kami](screens/modal-manga-kami-pointer.png) | ![Pointer mode grid, nahui-midnight](screens/modal-nahui-midnight-pointer.png) |
