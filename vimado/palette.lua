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
local function soften()
  P.ansi_soft = {}
  for k, v in pairs(P.ansi) do P.ansi_soft[k] = blend(v, P.paper, 0.18) end
end
soften()

-- themes (Manga TUI v5.0). "paper" is the defaults above; "night" is the
-- Solarized Dark swap from styles.css :root[data-theme="night"].
local SURFACE = { "paper", "paper_2", "paper_edge", "ink", "ink_2", "ink_3", "ink_4" }
local function snapshot()
  local t = { ansi = {} }
  for _, k in ipairs(SURFACE) do t[k] = P[k] end
  for k, v in pairs(P.ansi) do t.ansi[k] = v end
  return t
end
P.themes = {
  paper = snapshot(),
  night = {
    paper = "#002b36", paper_2 = "#073642", paper_edge = "#0a3f4d",
    ink   = "#93a1a1", ink_2   = "#839496", ink_3 = "#657b83", ink_4 = "#586e75",
    ansi = {
      black  = "#073642", red     = "#dc322f", green = "#859900", yellow = "#b58900",
      blue   = "#268bd2", magenta = "#d33682", cyan  = "#2aa198", white  = "#93a1a1",
    },
  },
}

-- swap the surface + ANSI tokens in place. Call once at startup, before
-- anything reads colors (beautiful.init, ink.set).
function P.apply(name)
  local t = P.themes[name]
  if not t then error("vimado.palette: unknown theme '" .. tostring(name) .. "'", 2) end
  for _, k in ipairs(SURFACE) do P[k] = t[k] end
  P.ansi = {}
  for k, v in pairs(t.ansi) do P.ansi[k] = v end
  soften()
  P.theme = name
end
P.theme = "paper"

-- type families (Pango names). Weights folded into the names.
P.fonts = {
  -- Yusei Magic backs Iosevka for CJK glyphs it lacks (layout glyph 田), so
  -- they don't depend on whichever CJK font the system happens to have.
  mono    = "Iosevka Charon,Yusei Magic Bold 9",   -- body / UI
  mono_sm = "Iosevka Charon,Yusei Magic Bold 8",
  mono_xs = "Iosevka Charon,Yusei Magic Bold 7.5", -- 10px: side bar values
  mono_2xs = "Iosevka Charon,Yusei Magic Bold 6",  -- 8px: side bar labels
  title   = "Darumadrop One 14",       -- wordmark / headings
  sfx     = "Permanent Marker 80",     -- big wallpaper onomatopoeia
  jp      = "Yusei Magic 24",          -- kana
  hand    = "Caveat Brush 13",         -- margin notes
}

P.metrics = {
  border_width   = 2,
  useless_gap    = 6,
  wibar_height   = 28,
  sidebar_width  = 32,     -- aux side wibar (left column)
  aux_height     = 28,     -- aux bar as a bottom row on portrait screens
}

return P
