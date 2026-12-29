# Benchmarks

`bin/bench-wm-ops.sh` (`make bench`) times window management in vimado and in the stock `/etc/xdg/awesome/rc.lua`, each
in its own Xephyr with a private D-Bus and scratch XDG dirs, on the same desktop (`-l` lines of `-c` xterms). Two
layers: `api` runs the same awful calls in both WMs and times them in-process up to the end of the Lua refresh pass
(`bin/bench-wm-ops.lua`); `key` injects each WM's own binding with XTEST and waits for the X event that pass ends with
(`bin/bench-xprobe.c`).

## Tools

All flags and variables: the head of `bin/bench-wm-ops.sh`.

| tool | for |
|------|-----|
| xterm, a C compiler with libX11 + libXtst headers | `make bench` (`bin/bench-wm-ops.sh`) |
| somewm, Xwayland, wlr-randr, wayland-protocols, libwayland-client + libxkbcommon headers | `make bench BENCH_ARGS='-b somewm …'` |

## Phases

Phases (`-p`): `cold` (first run in a fresh WM, `-R` starts), `warm`, `keys`, `tail` (CPU in the 350 ms after an op),
`profile` (a `debug.sethook` sampler per op) and, opt-in, `idle` (`-i` s of idle CPU after a 60 s settle, then `-i` s of
the sampler: the polling cells).

## Felt scenarios

`felt` (vimado only, #505) times what a person waits for, from the key to the *last* repaint it set off (`bench-xprobe
-S`: markers until 150 ms pass without one; the first repaint is kept too): launcher open, a typed key and backspace
over `-a` fake apps, close; `launcher-type` / `palette-type` type `b r o w` (the ranking of a growing query, #580);
palette open / close; client mode enter / exit with the keyhint; `mod+j` / `mod+k` onto a closed fold; line switches
(#749) `line` (`mod+3` / `mod+1`) and `line-next` (`mod+j` / `mod+k`) with the folds open; and `-T` `awesome.restart()`s
to the new start's last repaint.

`-s desk` adds felt `focus` (`super+Tab`, to the last tiled client and back so both ends of a focus change touch the
mat) and `resize` (`alt+l` / `alt+h`, the floating mat's width), so the inset mat's repaint shows too (#796,
`BENCH_INSETS=0` turns vimado's `insets` knob off in the desk config and the same scene runs matless).

Each `-R` start is a fresh vimado (keyhint on, own app dir), so its first press is the cold one; with `profile` the
sampler runs per scenario (`vimado-prof-felt_*.txt`).

`-F line,fold` runs only those felt scenarios.

## The desk scene

`-s desk` swaps the plain xterms for a desk-like scene (#749, defaults `-l 6 -c 7 -r 1920x1200`; `-D` for DPI): per
line, kittys (the `terminal`, when kitty is installed; `BENCH_KITTY=0` uses xterms, a loaded host can drop a kitty
before it maps) whose shells set long program titles once they run, one xterm and two `BenchGui` clients (no terminal:
the inset mat), the last floating and each line's last focus (a line switch lands on it); `minimap.cols = 4` and labels
where the checkout has them.

Ink switches (#787): `-I` gives each line its own ink, so every line switch changes it. `-X` (desk) runs what follows
the ink for real: kitty includes `vimado.conf` and vimado's `SIGUSR1` reaches this bench's kittys only (told by
`BENCH_DIR` in their environment), each line's tiled `BenchGui` client is a GTK3 window (`bin/bench-gtk.py`,
python-gobject) and a nested xsettingsd is HUPed when vimado flips the GTK slot (needs kitty, xsettingsd, inotifywait);
`summary.md` adds the CPU per press of awesome and of the clients (kitty, GTK, xsettingsd) per felt scenario.

`-P` times an ink change's parts in-process (`os.clock`: every `ink.subscribe` callback, `ink.set`, `wallpaper.set` and
its render, stamp and root set) into `inkprobe.tsv`; the GC steps that land in a part count to it, so time a suspect
alone too.

## Other builds, and the output

`VIMADO_SRC=<checkout>` benches another vimado (a worktree of an older commit) with this checkout's bench.

It writes `*.tsv`, `*-prof-*.txt` and `summary.md` (median / p95, vimado / vanilla ratio, the scene and the load average
at start and end) to `-o`.

`AWESOME=/path/to/awesome` (and `VANILLA_RC=` for that build's stock rc) compares other builds.

## On somewm

`-b somewm` (#772) runs the same phases under a headless somewm (`somewm-client test start`, as `make test-somewm`;
`SOMEWM_PREFIX` as there), the output resized to `-r` at 60 Hz with `wlr-randr`, the xterms on Xwayland, a Wayland
kitty, Lua by `somewm-client test eval`, `vanilla` somewm's stock rc.

`bin/bench-wlprobe.c` types the keys with a virtual keyboard (`zwp_virtual_keyboard_v1`, its XML vendored in
`bin/protocol/`) and times two ends: `pass`, the end of the last Lua pass (the markers are monotonic times
`bench-wm-ops.lua` appends to `marks`: what the X columns measure; somewm repaints a drawable at the frame's
`clay::declare`, not through `delayed_call`, so a repaint marks there), and the frame somewm presented next, from
`ext-image-copy-capture-v1` (a capture completes on the next damaged frame; its `presentation_time` is the output's
present). somewm has no Lua frame signal, and `wp_presentation` only reports frames carrying a client's own surface,
never the bars vimado draws. A pass that presented nothing new within 500 ms counts as a miss with its pass kept.

The capture copies every damaged frame (software GLES on the headless host), so the frame column includes that copy.

## Memory guard

A watcher polls the nested awesome's resident memory every 0.5 s and, past `-M` MiB (default 1024), SIGKILLs it and
fails the run with the reason, before the host's OOM killer picks a victim (agent VMs share their RAM). `summary.md`
ends with each WM's peak RSS; a full run stays under 200 MiB, so a peak far above that is a leak worth chasing (#305 was
a signal handler per layout switcher press, which the keys and profile phases repeat hundreds of times).

Don't edit `bin/` while it runs: bash reads the script as it goes.
