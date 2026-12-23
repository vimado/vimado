# Insets

GUI clients as insets in a terminal page (#712, epic #714, ADR 0031 "TUI first"): the terminal is vimado's normal window; a GUI client is a necessary evil, drawn like a photo inlaid in a manga page.

**Provide** a class split: a client is a **terminal** when its class is in `insets.terminals` (default: the `terminal` knob's class, `Alacritty`, `foot`, `org.wezfurlong.wezterm`, `XTerm`, `st`); every other client is an **inset** and carries `is-gui` on its `wm-client`, its bar tab or chip, and its gutter minimap cell. A terminal's transient dialogs are insets. Terminals keep today's look: a session of only kittys draws exactly as before. `insets = false` turns the treatment off.

**The tone mat** (variant A, picked):

- **Frame.** A 5px mat between a 1px border and the app, a 1px keyline on the app's edge (manga `fg-1`, nahui `border-default`). On focus the border takes the client's focus width and `client-border-focus`.
- **manga.** The mat is screentone: `halftone-ink` dots on `bg`, ht-15 (4px pitch); ht-30 (3px pitch) on focus.
- **nahui.** No screentone in its idiom (`halftone-ink` is transparent): the mat is a 135° 1px hatch in `fg-4` on `surface-1`, 4px pitch; `accent` on focus.
- **Tab and chip.** manga: the tone (in `wibar-fg`) behind the chip, the label on a `wibar-bg` (focus tab: `task-bg-focus`) plate. nahui: a 3px hatched underline in `fg-3`.
- **Minimap cell.** Toned (manga) or hatched (nahui) in place of the flat fill; on focus the tone in `accent-fg` over `accent`.
- **Floating** GUI clients keep their titlebar (ADR 0030), above the mat. **Fullscreen and maximized** clients drop the mat.
- The mat never replaces a state: urgent, marked and mode borders draw as on any client.
- **Not taken:** photo corners (too faint on the dark themes) and a caption strip (a titlebar back, against ADR 0030).
