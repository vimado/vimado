-- vimado/palette.lua — vimado design tokens: themes, fonts, metrics
-- Pure data. No AwesomeWM requires; loadable under plain lua/busted.
local density = require("vimado.density")
local P = {}

-- the 3-bit ANSI palette, manga-tuned (SGR 30-37). Values come from the
-- active theme (P.apply below): ansi_<name> role tokens.
local ANSI = {
  black = true, red = true, green = true, yellow = true,
  blue = true, magenta = true, cyan = true, white = true,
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
P.SOFT = 0.18
local function soften()
  P.ansi_soft = {}
  for k, v in pairs(P.ansi) do P.ansi_soft[k] = blend(v, P.paper, P.SOFT) end
end

-- themes: every theme of the vimado design system, by spec id (vimado/tokens.lua,
-- generated from tokens.json). The id prefix is the skin (vimado/skin.lua).
local tokens = require("vimado.tokens")
local skin = require("vimado.skin")
P.themes = {}
for id, t in pairs(tokens.themes) do P.themes[id] = t end

-- the surface + ink fields most modules read, as role tokens
local SURFACE = {
  paper = "bg", paper_2 = "surface_1", paper_edge = "surface_3",
  ink = "fg_1", ink_2 = "fg_2", ink_3 = "fg_3", ink_4 = "fg_4",
}

-- switch theme in place: P.role is the theme's resolved role tokens; the
-- surface/ink/ANSI fields follow it, P.skin its skin. Call once at startup, before anything
-- reads colors (beautiful.init, ink.set).
function P.apply(name)
  local t = P.themes[name]
  if not t then error("vimado.palette: unknown theme '" .. tostring(name) .. "'", 2) end
  P.role = {}
  for k, v in pairs(t) do P.role[k] = v end
  for field, role in pairs(SURFACE) do P[field] = t[role] end
  P.ansi = {}
  for k in pairs(ANSI) do P.ansi[k] = t["ansi_" .. k] end
  soften()
  P.theme = name
  P.skin = skin.of(name)
end
P.apply("manga-kami")

-- type families (Pango names). Weights folded into the names.
-- nahui's modal scrim (components/Session): 45% black, the same in both themes
P.scrim_nahui = "#00000073"

-- vimado AI's colours where no vimado theme is loaded (vimado.ai set up from another
-- rc.lua): `ai` stands in for theme.lua's theme.ai
P.ai_fallback = {
  bg = "#1A1D21", fg = "#F2EEE6", fg3 = "#7A7870", user_fg = "#F5A524",
  error_fg = "#E26D6D", border = "#F5A524", code_bg = "#141619",
  ai = {
    fg = "#B488E8", ready = "#5CC2B3", wibar_fg = "#F2EEE6",
    soft = "#2D2A39", surface = "#23232D", border = "#3C354D",
    tag_colors = { "#F5A524", "#5CC2B3", "#B488E8", "#D98BA8", "#B8CC6E", "#6BA7C8" },
  },
}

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
  gtk     = "Inter 10",                -- GTK apps (vimado/gtk.lua): a UI face, not the chrome's mono
  -- nahui shell (fllowm bar): JetBrains Mono 400, design px * 0.75 = pt
  shell     = "JetBrains Mono 9",      -- 12px: bar text, tag numerals
  shell_sm  = "JetBrains Mono 8.25",   -- 11px: widget values, key hint
  shell_xs  = "JetBrains Mono 7.5",    -- 10px: tag names
  shell_2xs = "JetBrains Mono 6.75",   -- 9px: widget labels
}

-- chrome (UI) font sizes follow the density: re-derive the mono_* families from
-- their normal size, so repeated calls don't compound. Fonts are Pango strings.
local CHROME = { "mono", "mono_sm", "mono_xs", "mono_2xs", "shell", "shell_sm", "shell_xs", "shell_2xs" }
local base_fonts = {}
for _, k in ipairs(CHROME) do base_fonts[k] = P.fonts[k] end
function P.scale_fonts(factor)
  for _, k in ipairs(CHROME) do P.fonts[k] = density.scale_font(base_fonts[k], factor) end
end

-- normal density to start with; vimado.setup merges the chosen density over it
-- in place (vimado/density.lua), so readers need no density-specific path.
-- Gaps: awesome 4.3 leaves 2*useless_gap both between clients and at the
-- screen edge (measured in Xephyr, every layout); s.padding tops the edge up
-- to gap_outer.
P.metrics = density.apply({}, "normal")

-- a 96-dpi normal-density px literal sized with the chrome font: scaled by
-- density and DPI, read at call time (setup applies both)
function P.px(n) return density.px(n, P.metrics.chrome_scale) end
-- a 96-dpi px literal that doesn't follow the density, only the DPI
function P.dpx(n) return density.px(n, P.metrics.dpi_scale) end
-- a 96-dpi px literal of bar padding: follows bar_pad's density step and the DPI
function P.pad(n) return density.px(n, P.metrics.pad_scale) end

return P
