# Notification

A naughty-style notification: title, body, a mono meta line, optional actions.

**Provide** an optional `wm-notify-icon` (glyph slot; nahui only), `wm-notify-title`, `wm-notify-body`, `wm-notify-meta` (`time · source · tag [n]`) and `wm-notify-actions`.

- `is-urgent` puts the border in `accent`.
- nahui: sentence case, no exclamation marks, concrete numbers. manga: lowercase, one kaomoji from the canon in the title, never an emoji.
- Rectangular in both skins; shadow is the skin's float shadow (soft in nahui, 4px hard offset in manga).

**AI variant** (`ai`): suggestions from vimado AI take the `ai` border, an `ai-soft` icon tile and an `ai` primary action — never the amber/red accent, so an AI suggestion is never mistaken for a system alert.
