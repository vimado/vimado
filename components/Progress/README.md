# Progress and Meter

`wm-progress` is a standalone bar with a name and a readout; `wm-meter` is the inline ASCII bar for tables, status lines and TUI blocks.

**Provide** for Progress `.name`, `.value`, and a `.track` holding a `.fill` with its width; `data-state` = `accent` | `info` | `warn` | `danger` colours the fill by meaning; `indeterminate` slides (reduced motion stops it). For Meter, a `.bar` of `█` with the remainder in `<em>░</em>`, then the readout.

- nahui (from its meters): a 6px pill on `surface-0`, label row above, value right.
- manga: a 14px bordered track over 15% screentone, fill in `ink`, readout to the right of the track.
