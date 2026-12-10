# Zen

Zen mode (#331): the shell goes away and the clients keep one slim title strip each. `Z z` in normal mode (`mod+shift+z z` global).

**Provide** a `wm-zen` stage with a `wm-zen-edge`, and clients whose only chrome is a `wm-zen-strip` (`is-bottom` for the bottom variant) holding the title.

- **Hidden:** the wibar, the gutter, the keyhint strip and the wallpaper stamp. Notifications and OSDs still show.
- **Strip:** `--wm-zen-h` (14px at 96 dpi, normal density), the title centred in 9px chrome type, the titlebar colours (`titlebar-bg` / `titlebar-bg-focus`), so focus still reads. No foot, no controls, no glyphs. Knobs: `zen.titlebar` (`top` | `bottom`) and its size.
- **Reveal:** a hover on the screen edge (the 2px `wm-zen-edge` in `border-subtle` marks it) or any modal mode brings the bars back until it ends.
- **Scope:** global by default (knob), or per line: a line remembers zen and switching lines applies it.
