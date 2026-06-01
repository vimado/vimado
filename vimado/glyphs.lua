-- vimado/glyphs.lua — pure glyph/label maps for tags and layouts.
-- layout.* keys are AwesomeWM layout .name values (see vimado/layouts.lua).
return {
  tags = { "①", "②", "③", "④", "⑤", "⑥", "⑦", "⑧", "⑨" },

  layout = {
    tile     = "田",   -- master-stack
    fairh    = "╋",   -- bsp stand-in
    dwindle  = "◰",
    spiral   = "◉",
    fairv    = "║",   -- cols-2
    max      = "□",   -- mono
  },

  layout_name = {
    tile     = "master",
    fairh    = "bsp",
    dwindle  = "dwindle",
    spiral   = "spiral",
    fairv    = "cols-2",
    max      = "mono",
  },
}
