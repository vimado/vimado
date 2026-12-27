---
status: accepted
---

# 26. vimado draws its own on-screen keyboard; an external one is a knob

Date: 2026-12-19

## Status

Accepted. Decided on #462 (maintainer, 2026-12-18): option A, plus option B's `osk.cmd`. Epic #461
(vimado on tablets). The design points marked *proposed* below (layout, the vimado row's place,
screens, the key, the key states) are the recommendations of the #462 plan, kept unless the
review of the Keyboard card changes them.

## Context

vimado on a tablet or 2-in-1 with no keyboard needs an on-screen keyboard (OSK). The survey on #461
(Arch wiki, X11 first, somewm where it differs):

- **Onboard** (X11, GTK3/Python) themes from `.theme` / `.colors` files that vimado could generate
  like kitty/gtk/qt, gives word suggestions, and auto-shows through AT-SPI focus tracking.
  Upstream has been dormant since 1.4.1, and it is a Python/GTK process beside the WM.
- **wvkbd** (wlroots, layer-shell) takes its colours as flags and is shown and hidden by signal;
  no auto-show. **Squeekboard** auto-shows on Wayland through input-method-v2 + text-input-v3,
  where the compositor supports them. The Qt and Xt keyboards bring nothing over these.
- **X11 has no text-input protocol.** Nothing tells a WM that a text field took focus; only
  AT-SPI does, per toolkit, and that is Onboard's machinery.
- **XTEST already works in vimado:** pointer mode clicks with `root.fake_input`
  (`vimado/pointer.lua`). On somewm's headless host it does nothing (`spec/somewm/clients.sh`
  types with `wtype`); on a real somewm output it is unknown (#467).
- **A wibox never takes focus**, so keys sent while one is tapped reach the focused client. An
  external OSK must do the same with its own window hints.
- Nothing external knows vimado: no OSK has a `mod` key that stays down for a tap, a way into the
  modal layer (`mod+;`, ADR 0014), or the palette and launcher. Without them a tablet user can
  type into a window but cannot drive the WM.

## Decision

**A: vimado draws its own keyboard.**

- `vimado/osk.lua` (pure, busted): layouts as data (rows of keys, the shift and symbol layers, the
  vimado row), sticky modifiers (tap: the next key; tap twice: lock), keysym -> keycode for the
  active xkb group, key geometry per density, the hit test from a point to a key, hold-to-repeat
  as data (delay, rate).
- `vimado/oskbar.lua` (runtime, awesome 4.3 / X11): one docked wibox with a strut at the bottom of a
  screen, drawn with vimado/draw primitives only (ADR 0023 A: never its own `:draw` / `:fit`).
  Character and modifier keys are pressed and released with `root.fake_input` and the model's
  keycodes, so they reach whatever has the keyboard: the focused client, or a mode's grabber
  while a mode holds, exactly like hardware keys.
- Themed from the tokens per skin, sized by `density` (a key's side is the density's `hit_min`:
  44px at `touch`, 56px at `tv`). The look is the vimado artifact's Keyboard card.

**B's knob: `osk = { cmd = ... }` runs an external OSK instead.**

- With `cmd` set, vimado's widget is not built; vimado's toggle shows and hides the external one.
  Onboard gets a theme and colours generated from the tokens (`vimado/onboard.lua`,
  `make gen-onboard` / `check-onboard`, applied through gsettings `org.onboard`); wvkbd gets its
  `--bg --fg --press --fn` flags from the tokens and is shown / hidden with SIGUSR2 / SIGUSR1.
- It is the escape hatch for word suggestions and AT-SPI auto-show. It has no vimado row: that is
  the trade the user makes by setting it.

**Toggle and auto-show.**

- Three toggles, one action (ADR 0016): the normal-mode key `Zk` (session leader, next to `Zi`
  keyboard layout; its global is `mod+shift+z k`) (*proposed*), a bar button, and the palette
  command `osk`. A new global key is a keytable entry, never an `awful.key` (ADR 0014).
- **No auto-show on X11**: vimado never shows the keyboard because a text field took focus. Hardware
  events are not auto-show: tablet mode (#470 / #472) shows it on fold and hides it on unfold, and
  any hardware key press hides it (#472).
- One keyboard, docked on the screen that was focused when it was toggled on (*proposed*). It
  stays there until hidden; the per-screen state is undone on the screen's "removed".

**The vimado row.** A strip above the character rows, always shown while the keyboard is
(*proposed*): `mod` (sticky, a real Super press through XTEST, so `mod+<key>` globals work),
`Esc`, normal mode, the palette, the launcher. Normal mode, the palette and the launcher call
vimado's own entry points (`vimado/modes.lua`, `vimado/cmdpalette.lua`, `vimado/launcher.lua`) instead of
synthesising their combos, so a user rebind (`keys`) does not break them.

**The xkb group.** The caps show and type the active group's keysyms: the keymap is read the way
`vimado/digitrow.lua` reads it (Gdk on X11, `vimado/xkbmap.lua` on somewm), and the keyboard redraws
on xkb's group and map changes, so us / es just work. A keysym the group lacks is not typed; vimado
never rewrites the keymap to reach it.

**Layout** (*proposed*): a terminal layout. The vimado row, a number row, three letter rows, and a
bottom row (the symbol layer key, Ctrl, Alt, space, arrows); Tab and the rest in the symbol layer.

**somewm** waits for #467: whether `root.fake_input` types on a real output, else the widget
through a compositor-side virtual keyboard, or wvkbd / Squeekboard (auto-show via text-input-v3).

## Consequences

- vimado owns a keyboard: layouts, layers, repeat timers and a strut-holding wibox are code to keep,
  and the Keyboard card joins the design system (both skins, every density).
- The modal layer is reachable by touch alone, which no external OSK offers; with `osk.cmd` it is
  not, and the docs say so.
- No word suggestions and no auto-show in A. On X11 the user toggles it by hand or through tablet
  mode; anyone who wants either sets `osk.cmd` to Onboard.
- The keyboard depends on XTEST on X11. Apps that ignore synthetic events (rare: some games, a few
  X clients that check `send_event`) are not typeable from it; XTEST events are not flagged
  `send_event`, so ordinary clients cannot tell them apart.
- Onboard's theme is one more generated family (`onboard/`) under drift check, like kitty/gtk/qt.
- Children: #463 (the pure model), #464 (the widget, the toggles, the `osk` knob), #465 (the vimado
  row and the tappable keyhint), #466 (`osk.cmd`), #467 (somewm).
