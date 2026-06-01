-- vimado/palette.lua — vimado design tokens (colors_and_type.css v4.6)
-- Pure data. No AwesomeWM requires; loadable under plain lua/busted.
local P = {}

-- paper (light surface)
P.paper      = "#efe7d2"
P.paper_2    = "#f6efdd"
P.paper_edge = "#d8cca8"

-- ink (text + line)
P.ink   = "#14110b"
P.ink_2 = "#2b2620"
P.ink_3 = "#5b5249"
P.ink_4 = "#968a76"

-- the 3-bit ANSI palette, manga-tuned (SGR 30-37)
P.ansi = {
  black   = "#14110b",
  red     = "#c43d2e",
  green   = "#4a7a39",
  yellow  = "#a07a18",
  blue    = "#2f5f97",
  magenta = "#a23f7c",
  cyan    = "#2b817a",
  white   = "#8a8270",
}

-- blend hex toward base by alpha a (0..1). Cairo/Lua has no color-mix,
-- so "soft" washes are precomputed against paper.
local function blend(hex, base, a)
  local function ch(h, i) return tonumber(h:sub(i, i + 1), 16) end
  local r = math.floor(ch(hex,2)*a + ch(base,2)*(1-a) + 0.5)
  local g = math.floor(ch(hex,4)*a + ch(base,4)*(1-a) + 0.5)
  local b = math.floor(ch(hex,6)*a + ch(base,6)*(1-a) + 0.5)
  return string.format("#%02x%02x%02x", r, g, b)
end
P.blend = blend

-- ~18% accent over paper (the .ink-accent-soft wash)
P.ansi_soft = {}
for k, v in pairs(P.ansi) do P.ansi_soft[k] = blend(v, P.paper, 0.18) end

-- type families (Pango names). Weights folded into the names.
P.fonts = {
  mono    = "Iosevka Charon Bold 9",   -- body / UI
  mono_sm = "Iosevka Charon Bold 8",
  title   = "Darumadrop One 14",       -- wordmark / headings
  sfx     = "Permanent Marker 80",     -- big wallpaper onomatopoeia
  jp      = "Yusei Magic 24",          -- kana
  hand    = "Caveat 13",               -- margin notes
}

P.metrics = {
  border_width   = 2,
  useless_gap    = 6,
  wibar_height   = 28,
  taskbar_height = 24,
}

return P
