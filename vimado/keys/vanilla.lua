-- vimado/keys/vanilla.lua — an opt-in `keys` preset for hands trained on
-- awesome 4.3's stock rc.lua (#269): `keys = require("vimado.keys.vanilla")`.
-- The vanilla combos run vimado's own actions through key paths
-- (docs/CUSTOMIZING.md#keys), and the vimado globals they displace move or go;
-- their normal-mode keys stay. Every path ends on an action, so the preset
-- works with modal = false too. Pure data.
return {
  -- displaced vimado globals: the lines move to vanilla's view keys, the rest
  -- stay reachable through normal mode (modal = true: mod+; then the key)
  ["line down"] = "mod+Right",
  ["line up"] = "mod+Left",
  ["previous client"] = false,
  ["next client"] = false,
  ["join lines"] = false,
  ["find by class keys"] = false,
  ["set mark keys"] = false,
  ["next match"] = false,
  ["tag keys"] = false,
  ["launch on the next empty line"] = false,
  ["undo"] = false,
  ["move floating left"] = false,
  ["move floating down"] = false,
  ["move floating up"] = false,
  ["move floating right"] = false,

  -- vanilla's client cluster (on the line: h / l don't wrap)
  ["mod+j"] = { "l" },
  ["mod+k"] = { "h" },
  ["mod+Shift+j"] = { "Control+w", "x" },
  ["mod+Shift+k"] = { "Control+w", "X" },
  ["mod+Control+Return"] = { "Control+w", "Return" },
  ["mod+Shift+c"] = { "Control+w", "c" },
  ["mod+o"] = { "Control+w", "T" },
  ["mod+u"] = { "g", "u" },
  ["mod+Control+j"] = { "g", "t" },
  ["mod+Control+k"] = { "g", "T" },
  -- layout: master width, masters, columns
  ["mod+l"] = { "Control+w", ">" },
  ["mod+h"] = { "Control+w", "<" },
  ["mod+Shift+h"] = { "Control+w", "+" },
  ["mod+Shift+l"] = { "Control+w", "-" },
  ["mod+Control+h"] = { "Control+w", "]" },
  ["mod+Control+l"] = { "Control+w", "[" },
  -- the client toggles (client mode, followed by the path)
  ["mod+f"] = { "z", "y" },
  ["mod+m"] = { "Control+w", "o" },
  ["mod+n"] = { "z", "n" },
  ["mod+t"] = { "z", "t" },
  ["mod+Control+space"] = { "z", "f" },
  ["mod+Control+n"] = { "t", "r" },
}
