# 31. TUI first: the terminal is vimado's normal window

Date: 2026-12-23

## Status

Proposed (#708, epic #714). The human accepts it; until then later TUI-first children cite it as
proposed.

## Context

vimado already treats the desktop as a vim document (ADR 0012): tags are lines, clients are words.
Its chrome is drawn like a manga page: inked panels, ruled gutters, a bar of chips and tabs
(ADR 0030). Most of what fills those panels in daily use is a terminal: `terminal = "kitty"` is
the default, kitty is themed from vimado's tokens (`vimado/kitty.lua`, the `kitty` knob), and the
tutor drills its lessons on xterm words.

Yet the rest of vimado still reads as if the GUI client were the normal case and the terminal one
app among many:

- The launcher (`mod+r`) lists `.desktop` entries; a program that has none, which is most of what
  lives in `$PATH`, cannot be started from it, and awesome's own `mod+r` ran any command.
- The palette has no ex command to run a shell line or open a program in a terminal.
- Labels, tabs, chips and the windows list name a terminal by its class (`kitty`), so a line of
  five terminals shows five identical words; GUI clients get names for free from their class.
- A new terminal opens in `$HOME`, not where the focused one is working.
- GUI clients are drawn exactly like terminals, though they bring their own chrome, fonts and
  colours that vimado cannot theme (CLAUDE.md: we theme chrome only).

Each of these was decided locally, with no principle to weigh it against.

## Decision

**The terminal is vimado's normal window.** A session of only kittys is the wanted case, not an
anomaly. GUI clients are a necessary evil: welcome when needed, but like a photo inlaid in a
manga page, a foreign material set into the drawing rather than the drawing itself.

Later decisions on the launcher, labels, tabs, defaults and placement are weighed against this:
when a choice serves terminals and GUI clients differently, the terminal's case is the default and
the GUI client's the exception to make work, not the other way round.

What follows from it (epic #714):

- **Ex commands** (#709): `:!cmd` runs a shell line and toasts its output; `:term cmd` opens it in
  a new terminal as a word on the cursor line; `$PATH` completion and a command history; an
  opt-in knob lets the launcher run unmatched text as a command, as awesome's `mod+r` did.
- **Terminals named by their program** (#710): labels, tabs, chips and the windows list show what
  runs in the terminal (`nvim`, `btop`, `ssh host`), not `kitty`.
- **The terminal's cwd** (#711): a new terminal opens in the focused terminal's working directory.
- **GUI insets** (#712): GUI clients are drawn as insets, set off from the inked panels; the look is
  picked from a design card first.

## Consequences

- Terminal programs become first class to run, name and find; a kitty-only session needs no
  `.desktop` entries, no GUI launcher and no mouse.
- GUI clients keep working everywhere they work today; nothing is removed for them. Where a
  feature can only serve one well, the terminal wins and the GUI case may get a plainer fallback.
- vimado leans harder on one terminal's features (kitty's remote control, its cwd reporting,
  `vimado/kitty.lua`). Other terminals must keep working through `terminal`, with what they cannot
  report degraded, never broken.
- Defaults move toward terminals over time (launch roles, rules, placement); each move cites this
  ADR and stays overridable by a knob.
- Still out of scope: vimado themes chrome, not app content (CLAUDE.md "Don't"); TUI first does not
  mean vimado ships or styles terminal apps.
