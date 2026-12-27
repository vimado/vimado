-- vimado/density.lua — density modes (normal | touch | tv). Pure data + merge.
-- setup() merges the chosen table into palette.metrics in place, before
-- theme.lua and the bars load, so every metrics reader sees it unedited.
local D = {}

D.NAMES = { "normal", "touch", "tv" }

-- design spec table (issue #26). hit_min: the side every pointer target is at
-- least (#471; touch 44). useless_gap = gap / 2: awesome 4.3 leaves
-- twice useless_gap between clients and at the screen edge.
D.modes = {
  normal = { wibar_height = 28, bar_pad = 14, hit_min = 22, task_max = 200,
             font_px = 11, gap = 8,  gap_outer = 10, useless_gap = 4,
             border_width = 2, sidebar_width = 32, aux_height = 28 },
  touch  = { wibar_height = 40, bar_pad = 14, hit_min = 44, task_max = 280,
             font_px = 14, gap = 12, gap_outer = 12, useless_gap = 6,
             border_width = 3, sidebar_width = 44, aux_height = 40 },
  tv     = { wibar_height = 64, bar_pad = 22, hit_min = 56, task_max = 360,
             font_px = 18, gap = 20, gap_outer = 24, useless_gap = 10,
             border_width = 4, sidebar_width = 64, aux_height = 64 },
}

local BASE = D.modes.normal

function D.valid(name) return D.modes[name] ~= nil end

-- merge density `name` over `metrics` in place; returns metrics.
-- The table is in px at 96 dpi; `dpi` (default 96) scales every px value, as
-- Pango already scales the pt font sizes by it. font_px stays the 96-dpi
-- reference size. Adds the derived scales other modules multiply by:
--   font_scale:   chrome font px / normal (palette.scale_fonts; no DPI)
--   chrome_scale: font_scale * dpi_scale (px sized with the chrome font)
--   pad_scale:    bar_pad / normal * dpi_scale (padding inside the bars)
--   dpi_scale:    dpi / 96 (px that don't follow the density)
function D.apply(metrics, name, dpi)
  local m = D.modes[name]
  if not m then error(("vimado.density: unknown density %q"):format(tostring(name)), 2) end
  local k = (dpi or 96) / 96
  for key, v in pairs(m) do metrics[key] = key == "font_px" and v or D.px(v, k) end
  -- awesome leaves 2*useless_gap: keep the gap exactly that after rounding
  metrics.gap = 2 * metrics.useless_gap
  metrics.density = name
  metrics.dpi = dpi or 96
  metrics.dpi_scale = k
  metrics.font_scale = m.font_px / BASE.font_px
  metrics.chrome_scale = metrics.font_scale * k
  metrics.pad_scale = m.bar_pad / BASE.bar_pad * k
  return metrics
end

-- scale the trailing size of a Pango font string ("Family,Fallback Bold 9"),
-- rounded to the nearest half point, or whole point (vimado/init.lua, with no
-- font installed)
D.whole_points = false
function D.scale_font(font, factor)
  local step = D.whole_points and 1 or 2
  return (font:gsub("(%d+%.?%d*)%s*$", function(n)
    local s = math.floor(tonumber(n) * factor * step + 0.5) / step
    return s == math.floor(s) and ("%d"):format(s) or ("%.1f"):format(s)
  end))
end

-- round a px literal by the factor; never below 1
function D.px(n, factor) return math.max(1, math.floor(n * factor + 0.5)) end

return D
