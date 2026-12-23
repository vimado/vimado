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

-- a translucent token of theme `name` laid over `ground` (#rrggbb), as a browser
-- composites it; tokens.lua keeps the rgba (its resolved hex is blended over bg,
-- which hides a hairline on a raised surface, #481). Opaque tokens come back as is.
function P.over(name, token, ground)
  local t = P.themes[name]
  local c = require("vimado.tokens").rgba[name]
  c = c and c[token]
  if not c then return t[token] end
  return blend(string.format("#%02x%02x%02x", c[1], c[2], c[3]), ground, c[4])
end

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
local set_fonts -- below: the font roles of a skin
function P.apply(name)
  local t = P.themes[name]
  if not t then error("vimado.palette: unknown theme '" .. tostring(name) .. "'", 2) end
  P.role = {}
  for k, v in pairs(t) do P.role[k] = v end
  -- border-strong as the hairline on surface-4 (OSD, toasts, layout switcher, tooltip)
  P.role.border_raised = P.over(name, "border_strong", t.surface_4)
  for field, role in pairs(SURFACE) do P[field] = t[role] end
  P.ansi = {}
  for k in pairs(ANSI) do P.ansi[k] = t["ansi_" .. k] end
  soften()
  P.theme = name
  P.skin = skin.of(name)
  skin.use(P.skin)
  set_fonts(P.skin)
end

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
    soft = "#2D2A39", surface = "#23232D", border = "#3C354D", on_ai = "#0E1012",
    -- the card's chat: surface-2 window, surface-3 head, rules, text, the user's avatar
    window = "#22262B", head_bg = "#2B3036", head_fg = "#F2EEE6", rule = "#1C1E1F",
    fg2 = "#B8B4AA", user_bg = "#2E2515", user_fg = "#F5A524", chip_round = true,
    tag_colors = { "#F5A524", "#5CC2B3", "#B488E8", "#D98BA8", "#B8CC6E", "#6BA7C8" },
  },
}

-- Roles resolve per skin in P.apply (#477): modules read palette.fonts.<role>, never the skin.
--   mono*  the mono face: bar, gutter, OSD, mode chip, pills, launcher, palette
--   ui*    the UI face: toasts, tooltips, AI chat, beautiful.font (manga: the same as mono*)
--   gutter* the gutter's mono (nahui 500: JetBrains Mono Medium), `strip` the zen strip's (500);
--          `pill` pointer pills and `mark` the mark letter (700: Bold). Manga: its mono, unchanged.
--   launcher* the palette and pick lists (#483): rows (nahui 13px), the query (14px; manga's is
--          its mono `larger`), the prompt (nahui `run »` 700), a row's hint (11px).
-- Weights are folded into the names: the vendored 400/500/700 of JetBrains Mono (docs/ASSETS.md).
local COMMON = {
  sfx  = "Permanent Marker 80",     -- big wallpaper onomatopoeia
  jp   = "Yusei Magic 24",          -- kana
  gtk  = "Inter 10",                -- GTK apps (vimado/gtk.lua): a UI face, not the chrome's mono
}
-- Yusei Magic backs Iosevka for CJK glyphs it lacks (layout glyph 田), so
-- they don't depend on whichever CJK font the system happens to have.
local function iosevka(pt) return "Iosevka Charon,Yusei Magic Bold " .. pt end
local FONTS = {
  manga = {
    mono = iosevka(9), mono_sm = iosevka(8), mono_xs = iosevka(7.5), mono_2xs = iosevka(6),
    ui = iosevka(9), ui_md = iosevka(9.75), ui_sm = iosevka(8), ui_xs = iosevka(7.5),
    title = "Darumadrop One 14",     -- wordmark / headings
    hand  = "Caveat Brush 13",       -- margin notes
    gutter = iosevka(9), gutter_xs = iosevka(7.5), gutter_2xs = iosevka(6),
    strip = iosevka(7.5), pill = iosevka(8), mark = iosevka(7.5),
    gutter_clock = iosevka(15), gutter_clock_day = iosevka(6.75), -- the gutter's foot clock (#766): 20px, 9px
    launcher = iosevka(9), launcher_query = iosevka(9), launcher_prompt = iosevka(9), launcher_sub = iosevka(9),
  },
  -- nahui: design px * 0.75 = pt
  nahui = {
    mono = "JetBrains Mono 9", mono_sm = "JetBrains Mono 8.25",
    mono_xs = "JetBrains Mono 7.5", mono_2xs = "JetBrains Mono 6.75",
    ui = "Inter Tight 9", ui_md = "Inter Tight 9.75", ui_sm = "Inter Tight 8.25", ui_xs = "Inter Tight 7.5",
    title = "Inter Tight 14",
    hand  = "Inter Tight 13",
    gutter = "JetBrains Mono Medium 9", gutter_xs = "JetBrains Mono Medium 7.5",
    gutter_2xs = "JetBrains Mono Medium 6.75", strip = "JetBrains Mono Medium 6.75",
    pill = "JetBrains Mono Bold 8.25", mark = "JetBrains Mono Bold 7.5",
    gutter_clock = "JetBrains Mono Bold 15", gutter_clock_day = "JetBrains Mono Medium 6.75",
    launcher = "JetBrains Mono 9.75", launcher_query = "JetBrains Mono 10.5",
    launcher_prompt = "JetBrains Mono Bold 10.5", launcher_sub = "JetBrains Mono 8.25",
  },
}
-- the bar and titlebars' nahui mono, kept under its own names in both skins
local SHELL = {
  shell = "JetBrains Mono 9", shell_sm = "JetBrains Mono 8.25",
  shell_xs = "JetBrains Mono 7.5", shell_2xs = "JetBrains Mono 6.75",
}

P.fonts = {}
-- chrome (UI) font sizes follow the density: re-derive from the skin's normal
-- size, so repeated calls don't compound. Fonts are Pango strings.
local CHROME = { "mono", "mono_sm", "mono_xs", "mono_2xs", "ui", "ui_md", "ui_sm", "ui_xs",
                 "shell", "shell_sm", "shell_xs", "shell_2xs",
                 "gutter", "gutter_xs", "gutter_2xs", "gutter_clock", "gutter_clock_day", "strip", "pill", "mark",
                 "launcher", "launcher_query", "launcher_prompt", "launcher_sub" }
local base_fonts, font_scale = {}, 1
set_fonts = function(skin_id)
  local f = P.fonts
  for k in pairs(f) do f[k] = nil end
  for _, t in ipairs({ COMMON, SHELL, FONTS[skin_id] or FONTS.manga }) do
    for k, v in pairs(t) do f[k] = v end
  end
  for _, k in ipairs(CHROME) do base_fonts[k] = f[k] end
  P.scale_fonts(font_scale)
end
function P.scale_fonts(factor)
  font_scale = factor
  for _, k in ipairs(CHROME) do P.fonts[k] = density.scale_font(base_fonts[k], factor) end
end
P.apply("manga-kami")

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
