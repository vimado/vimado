-- vimado/glyphs.lua — pure glyph/label maps for tags and layouts.
-- apps maps lowercased client class -> tasklist glyph (mockup launcher.jsx).
-- layout.* keys are AwesomeWM layout .name values (see vimado/layouts.lua).
local G = {
  tags = { "①", "②", "③", "④", "⑤", "⑥", "⑦", "⑧", "⑨" },

  layout = {
    scroll     = "⇆",   -- columns on a strip (ADR 0027)
    tile       = "田",   -- master-stack
    tileleft   = "◧",
    tilebottom = "⊟",
    fairv      = "║",   -- fair
    fairh      = "☰",
    bsp        = "╋",
    spiral     = "◉",
    dwindle    = "◰",
    max        = "□",   -- mono
    fullscreen = "▣",
    floating   = "❏",
  },

  -- the bar's layout cell: manga's skin copy, else the awesome name
  layout_name = {
    scroll     = "scroll",
    tile       = "master",
    tileleft   = "tileleft",
    tilebottom = "tilebottom",
    fairv      = "fair",
    fairh      = "fairh",
    bsp        = "bsp",
    spiral     = "spiral",
    dwindle    = "dwindle",
    max        = "mono",
  },

  apps = {
    jupyter = "▣", ["jupyter-lab"] = "▣", kitty = "◐", mpv = "▷",
    firefox = "◇", btop = "⌬", nvim = "▢", neovim = "▢",
    zathura = "◈", ncmpcpp = "✦", wireshark = "✚", krita = "◯",
    weechat = "☄", qbittorrent = "⌑",
  },
}

-- wallpaper corner stamp: "DESK · <tag name>"; placeholder names ("·") fall
-- back to the tag number so the stamp never reads "DESK · ·"
function G.desk(index, name)
  if name and name ~= "" and name ~= "·" then return "DESK · " .. name end
  if index then return "DESK · " .. index end
  return "DESK"
end

function G.app(class)
  return (class and G.apps[class:lower()]) or "▪"
end

return G
