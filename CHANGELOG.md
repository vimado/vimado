# Changelog

## Unreleased

### Breaking
- Themes renamed to the vimado design system ids: `paper` is now `manga-kami`, `night` is now
  `manga-yoru` (no longer Solarized Dark). The old ids fail config validation with the new name;
  there is no alias. (#20)

### Added
- Media, brightness and Print keys: volume up/down/mute share the vol cell's pamixer/amixer path
  (`vimado.widgets.volume.change`) and refresh it; play/next/prev drive mpc or playerctl;
  brightness uses brightnessctl; Print runs the new `screenshot_cmd` (default maim + xclip).
  They show in the keybinding help and the command palette under `media`. (#80)
- Volume and brightness OSD: the volume and brightness keys show the new level (or mute) in a
  skin-styled box at the bottom centre of the focused screen for 1.5 s; nothing shows without
  brightnessctl or a backlight device. (#83)
- Session daemons as systemd user units in `systemd/user/`: polkit agent, xss-lock + i3lock (the
  lock button now locks, #77), udiskie, opt-in picom (#81) and nm-applet, under
  `vimado-session.target`. vimado imports the X env into the user manager via `bin/vimado-session.sh`;
  `install.sh` links and enables them (`--no-units` to skip). (#40)
- Vendored Inter Tight, Inter and JetBrains Mono (nahui fonts) with licence texts; licence texts for
  Darumadrop One, Yusei Magic and Iosevka Charon; `docs/ASSETS.md`; `make check-assets`;
  `install.sh` installs all shipped faces and prints package hints for missing programs. (#39)
- `mod+u` jumps to the urgent client. (#22)
- Urgent clients get a `border_urgent` border; the focused client keeps `border_focus`. (#22)
- Tags holding an urgent client are drawn in `danger` on `danger-soft` in the top bar and the
  aux side bar. (#22)
- Six manga themes: `manga-kami` (default), `manga-yoru`, `manga-yami`, `manga-kuro`,
  `manga-shiro`, `manga-sakura`, generated from the design system's tokens.json into
  `vimado/tokens.lua` (`make gen-tokens`, `make check-tokens`). (#20)
- kitty theming: one colour-only `kitty/vimado-<theme>.conf` per theme (`make gen-kitty`, `make check-kitty`,
  part of `make check`), and a WM-written `~/.config/kitty/vimado.conf` whose cursor follows the tag ink
  (reloaded with SIGUSR1; `kitty = false` turns it off). install.sh links the themes into
  `~/.config/kitty/themes/` and seeds `vimado.conf`. (#38)
- `vimado/tokens.lua` also keeps the unblended `rgba` of translucent tokens, for consumers that blend over
  another ground than `bg`. (#38)

### Changed
- Keymap follows the vimado contract (muscle-memory change): (#22)
  - restart awesome: `mod+ctrl+r` → `mod+shift+r`
  - quit awesome: `mod+shift+q` → `mod+ctrl+q`
  - maximize: `mod+m` → `mod+ctrl+m`; `mod+m` now toggles the client's mark
- `theme.lua` reads the spec's role tokens: e.g. empty tags, unfocused and minimized tasks take
  their spec shades, and marked clients get a violet border instead of red. (#20)
