-- vimado/contrast.lua — WCAG 2.x contrast for a theme's role fg/bg pairs: what
-- vimado_contrast reports and what a token spec (#69) can assert on.
-- Pure: no AwesomeWM requires.
local M = {}

local function channel(h)
  local c = tonumber(h, 16) / 255
  return c <= 0.03928 and c / 12.92 or ((c + 0.055) / 1.055) ^ 2.4
end

-- relative luminance of #rrggbb, or nil for anything else (rgba, names)
function M.luminance(hex)
  local r, g, b = tostring(hex):match("^#(%x%x)(%x%x)(%x%x)$")
  if not r then return nil end
  return 0.2126 * channel(r) + 0.7152 * channel(g) + 0.0722 * channel(b)
end

local function raw(a, b)
  local la, lb = M.luminance(a), M.luminance(b)
  if not (la and lb) then return nil end
  if la < lb then la, lb = lb, la end
  return (la + 0.05) / (lb + 0.05)
end

-- contrast ratio 1..21, rounded to 2 places for display; nil if either isn't
-- #rrggbb. Thresholds compare the unrounded ratio: WCAG doesn't round.
function M.ratio(a, b)
  local r = raw(a, b)
  return r and math.floor(r * 100 + 0.5) / 100
end

-- text over the surface it sits on, as the runtime modules paint it (checked
-- against wibar.lua, sidebar.lua, titlebars.lua, markbubble.lua, theme.lua). "soft(x)" is x washed
-- over bg at palette.SOFT, like palette.ansi_soft; "mix(x,y,p)" is x at p% over y
-- (CSS opacity). A 4th field names the only skin that paints the pair (vimado.skin).
-- Keep in step with those modules.
M.PAINTED = {
  { "fg_1", "bg", "theme: fg_normal on bg_normal" },
  { "wibar_fg", "wibar_bg", "wibar" },
  { "tag_fg_focus", "tag_bg_focus", "wibar: active tag name" },
  { "tag_fg_occupied", "fg_1", "wibar: idle tag, occupied" },
  { "tag_fg_empty", "fg_1", "wibar: idle tag, empty" },
  { "fg_4", "fg_1", "wibar: selected tag number" },
  { "bg", "fg_1", "wibar: selected tag name" },
  { "ansi_red", "soft(ansi_red)", "wibar, sidebar: urgent tag" },
  { "task_fg_normal", "wibar_bg", "tasklist" },
  { "task_fg_focus", "task_bg_focus", "tasklist: focused" },
  { "task_fg_minimized", "surface_3", "tasklist: minimized (bg_minimize)" },
  { "titlebar_fg", "titlebar_bg", "titlebar" },
  { "titlebar_fg_focus", "titlebar_bg_focus", "titlebar: focused" },
  { "ctl_fg", "titlebar_bg", "titlebar: property glyphs", "manga" },
  { "ctl_fg", "titlebar_bg_focus", "titlebar: focused property glyphs", "manga" },
  { "aux_fg", "aux_bg", "sidebar" },
  { "aux_tag_fg_focus", "aux_tag_bg_focus", "sidebar: active tag number" },
  { "surface_3", "aux_tag_bg_focus", "sidebar: active tag name" },
  { "fg_1", "aux_tag_bg_selected", "sidebar: selected tag number" },
  { "fg_2", "aux_tag_bg_selected", "sidebar: selected tag name" },
  { "fg_1", "aux_bg", "sidebar: idle tag number, occupied" },
  { "fg_4", "aux_bg", "sidebar: idle tag number, empty" },
  { "aux_label", "aux_bg", "sidebar: idle tag name" },
  { "wibar_bg", "wibar_fg", "wibar: agent chip", "manga" },
  { "wibar_fg", "danger", "wibar: agent chip, denied", "manga" },
  { "danger", "wibar_bg", "wibar: agent label, denied", "nahui" },
  { "tag_fg_empty", "wibar_bg", "wibar: agent glyph, listening", "manga" },
  { "fg_3", "wibar_bg", "wibar: agent ring, listening", "nahui" },
  { "fg_1", "surface_4", "wibar: agent tooltip", "nahui" },
  { "fg_1", "agent_soft", "notification: agent head, icon tile" },
  { "fg_1", "danger_soft", "toast: agent danger head" },
  { "fg_2", "surface_4", "toast: agent line, body, meta; desk menu headings, icons, line numbers; power dialog head" },
  { "danger", "surface_4", "toast: alert head", "nahui" },
  { "mix(titlebar_fg,titlebar_bg,70)", "titlebar_bg", "titlebar: path", "nahui" },
  { "mix(titlebar_fg_focus,titlebar_bg_focus,70)", "titlebar_bg_focus", "titlebar: focused path", "nahui" },
  { "fg_3", "titlebar_bg", "titlebar: Mod+N key", "nahui" },
  { "fg_3", "titlebar_bg_focus", "titlebar: focused Mod+N key", "nahui" },
  { "wibar_fg", "wibar_bg", "keyhint: key", "nahui" },
  { "fg_2", "wibar_bg", "keyhint: label (the card's task_fg_minimized is ~2:1)", "nahui" },
  { "fg_1", "surface_3", "mark bubble; marks list: letter, title" },
  { "fg_2", "surface_3", "marks list: line number, empty list" },
}

-- a role's colour in theme t, including the soft(x) washes and mix(x,y,p)
local function color(t, name)
  local mfg, mbg, pct = name:match("^mix%(([%w_]+),([%w_]+),(%d+)%)$")
  if mfg then
    if not (M.luminance(t[mfg]) and M.luminance(t[mbg])) then return nil end
    return require("vimado.palette").blend(t[mfg], t[mbg], tonumber(pct) / 100)
  end
  local base = name:match("^soft%((.+)%)$")
  if not base then return t[name] end
  local hex = t[base]
  if not (M.luminance(hex) and M.luminance(t.bg)) then return nil end
  local palette = require("vimado.palette")
  return palette.blend(hex, t.bg, palette.SOFT)
end

-- { {fg, bg, source, where}, ... } present in theme t: the painted pairs
-- first (source "painted", where; only skin's when skin is given), then the
-- tokens' own X_fg -> X_bg | X pairs (source "tokens": what the design
-- system declares, maybe unpainted)
function M.pairs(t, skin)
  local out, seen = {}, {}
  local function add(fg, bg, source, where)
    local key = fg .. "/" .. bg
    if color(t, fg) and color(t, bg) and not seen[key] then
      seen[key] = true
      out[#out + 1] = { fg, bg, source, where }
    end
  end
  for _, p in ipairs(M.PAINTED) do
    if not (skin and p[4]) or p[4] == skin then add(p[1], p[2], "painted", p[3]) end
  end
  local roles = {}
  for k in pairs(t) do roles[#roles + 1] = k end
  table.sort(roles)
  for _, k in ipairs(roles) do
    local base = k:match("^(.*)_fg$")
    if base then add(k, t[base .. "_bg"] and base .. "_bg" or base, "tokens") end
  end
  return out
end

-- every pair of theme t with its ratio and AA flags, worst first
function M.report(t, skin)
  local rows = {}
  for _, p in ipairs(M.pairs(t, skin)) do
    local fg, bg = color(t, p[1]), color(t, p[2])
    local r = raw(fg, bg)
    if r then
      rows[#rows + 1] = { fg = p[1], bg = p[2], fg_color = fg, bg_color = bg, source = p[3],
        where = p[4], ratio = math.floor(r * 100 + 0.5) / 100, aa = r >= 4.5, aa_large = r >= 3 }
    end
  end
  table.sort(rows, function(a, b)
    if a.ratio ~= b.ratio then return a.ratio < b.ratio end
    return a.fg .. a.bg < b.fg .. b.bg
  end)
  return rows
end

return M
