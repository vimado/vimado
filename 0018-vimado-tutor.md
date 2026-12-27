---
status: accepted
---

# 18. vimado tutor: lessons on real windows in a nested vimado

Date: 2026-12-02

## Status

Accepted (design approved by the maintainer on 2026-12-02, #271).

## Context

vimado's keys are vim's applied to the desktop: tags are lines and clients are words (ADR 0012),
lines are dynamic (0015), and every action has one key, whose global is mod plus the normal
key (0016). An audit against vanilla awesome (#269) found that 30% of vanilla's combos do
something else in vimado, so vanilla users fall into muscle-memory traps such as `mod+Shift+j`
(join lines) and `mod+x` (cut). Reading `docs/KEYBINDINGS.md` doesn't build the reflexes.
vimtutor does that for vim: you edit the lesson's own text until it matches the instructions.

The keys also keep moving (0014, 0015, 0016 and #219 each rebound keys). Lessons written as
prose would go stale without anyone noticing.

## Decision

Build `vimado tutor`, a vimtutor for the desktop.

- **Nested only.** `bin/vimado-tutor [lesson]` runs vimado in Xephyr via `test-xephyr.sh`, with
  `VIMADO_TUTOR=<lesson>` and `VIMADO_SESSION=0`. A `:tutor` palette row launches the same script.
  The user's real session never runs a lesson: a mistaken `d` or `J` would kill or merge real
  windows, and a nested display gives every lesson the same starting state and makes "reset"
  mean "restart".
- **Words are xterms.** Each word is an xterm titled with that word and showing it in big type
  (figlet), so the desktop itself is the text being edited. A lesson starts only after every
  window has appeared.
- **Lessons are pure data** in `vimado/tutor.lua`, a table per lesson: `setup` and `goal` as lines
  of word titles (or a predicate over the document), `text`, `par`, `hints` and `solution`.
  - **Checking:** goal checks and wrong-move explanations (a diff of the snapshots before and
    after) are pure functions over `vimado/document.lua` snapshots, compared by title, never by
    window id.
  - **Running:** `vimado/tutorrun.lua` (runtime, loaded only under `VIMADO_TUTOR`) builds the
    lesson, rechecks after each `vimado::modal`, `vimado::lines` and manage/unmanage event, and
    draws the panel.
- **The panel is a wibox overlay, not a client**, so it never becomes a word in the document
  the lesson inspects.
- **Par.** Every lesson has a keystroke par (vim golf). The panel counts keys and shows
  "done in N keys (par P)". Exceeding par passes the lesson; it is feedback, not a gate.
- **Reference solutions guard against rot.** Each lesson's `solution` is a key sequence that
  must reach `goal`.
  - **Pure lessons:** those using only motions or selections are replayed in busted through
    `vimado/modal.lua` and `document.lua`.
  - **Operator lessons:** those using operators (runtime `modes/operate.lua`) are replayed by
    `make test-integration-tutor` under xvfb.
  - **Par check:** a solution's length must not exceed par.

## Consequences

- **Rebinding needs lesson updates.** A key rebinding now fails a test until the lessons using
  it are updated, so the tutor tracks the keymap instead of drifting.
- **New optional dependencies:** xterm and figlet, used only by the tutor. `bin/vimado-tutor`
  fails fast without them or Xephyr.
- **Constraints on `tutorrun.lua`:** it must not alter normal behaviour when `VIMADO_TUTOR` is
  unset. It is loaded on demand, like `vimado/ai` and `vimado/mcp`.
- **No in-session tutor.** If one is wanted later, it needs its own ADR (throwaway lines,
  protecting the user's windows).
- **Scope:** the MVP is lessons 1-5 (words, lines, opening apps, operators, counts/`.`/`u`),
  the checker, the panel and the two entry points. The reference-solution tests and lessons
  6-13 (through a vanilla-traps drill drawn from #269) are follow-ups.
- **Related:** 0012 (desktop as a document), 0015 (lines), 0016 (one action, one key); issues
  #269 (vanilla gaps), #270 (`:lua`), #271 (this tutor).
