-- A minimal vimado config: a handful of knobs, everything else stays on vimado/defaults.lua.
-- Try it without installing:  VIMADO_CONFIG=examples/minimal/config.lua bin/test-xephyr.sh
-- Every knob: docs/CUSTOMIZING.md. All of them, commented: config.example.lua.
return {
  theme = "manga-yoru",       -- day / night pairs: theme = { day = ..., night = ..., at = {...} }
  terminal = "kitty",         -- also what `s t` launches
  gutter = false,             -- start without the left side bar (Zb toggles it)
  wallpaper_mode = "panel",   -- "pattern" | "panel" | "full"
  line_rules = {              -- a browser gets its own line, and the view follows it there
    { class = "firefox", line = "web", follow = true },
  },
}
