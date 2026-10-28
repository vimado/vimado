-- vimado/density.lua — density modes (normal | touch | tv). Pure data + merge.
-- setup() merges the chosen table into palette.metrics in place, before
-- theme.lua and the bars load, so every metrics reader sees it unedited.
local D = {}

D.NAMES = { "normal", "touch", "tv" }

-- design spec table (issue #26). useless_gap = gap / 2: awesome 4.3 leaves
-- twice useless_gap between clients and at the screen edge.
D.modes = {
  normal = { wibar_height = 28, bar_pad = 14, tag_hit_min = 22, task_max = 200,
             font_px = 11, gap = 8,  gap_outer = 10, useless_gap = 4,
             border_width = 2, sidebar_width = 32, aux_height = 28 },
  touch  = { wibar_height = 40, bar_pad = 14, tag_hit_min = 44, task_max = 280,
             font_px = 14, gap = 12, gap_outer = 12, useless_gap = 6,
             border_width = 3, sidebar_width = 44, aux_height = 40 },
  tv     = { wibar_height = 64, bar_pad = 22, tag_hit_min = 56, task_max = 360,
             font_px = 18, gap = 20, gap_outer = 24, useless_gap = 10,
             border_width = 4, sidebar_width = 64, aux_height = 64 },
}

local BASE = D.modes.normal

function D.valid(name) return D.modes[name] ~= nil end

-- merge density `name` over `metrics` in place; returns metrics.
-- Adds the derived scales other modules multiply their literals by:
--   chrome_scale: chrome font px / normal (fonts, titlebar and menu sizes)
--   pad_scale:    bar_pad / normal (horizontal padding inside the bars)
function D.apply(metrics, name)
  local m = D.modes[name]
  if not m then error(("vimado.density: unknown density %q"):format(tostring(name)), 2) end
  for k, v in pairs(m) do metrics[k] = v end
  metrics.density = name
  metrics.chrome_scale = m.font_px / BASE.font_px
  metrics.pad_scale = m.bar_pad / BASE.bar_pad
  return metrics
end

-- scale the trailing size of a Pango font string ("Family,Fallback Bold 9"),
-- rounded to the nearest half point
function D.scale_font(font, factor)
  return (font:gsub("(%d+%.?%d*)%s*$", function(n)
    local s = math.floor(tonumber(n) * factor * 2 + 0.5) / 2
    return s == math.floor(s) and ("%d"):format(s) or ("%.1f"):format(s)
  end))
end

-- round a px literal by the factor; never below 1
function D.px(n, factor) return math.max(1, math.floor(n * factor + 0.5)) end

return D
