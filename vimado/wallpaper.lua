-- vimado/wallpaper.lua — Cairo-rendered manga wallpaper.
local gears = require("gears")
local lgi = require("lgi")
local cairo = lgi.cairo
local palette = require("vimado.palette")
local config = require("vimado.config")

local W = {}

local function rgb(c)
  return tonumber(c:sub(2,3),16)/255, tonumber(c:sub(4,5),16)/255, tonumber(c:sub(6,7),16)/255
end

-- cairo's toy API wants a bare family; palette fonts are Pango "Family Size".
local function family(pango) return (pango:gsub("%s+[%d.]+$", "")) end

local function render(w, h, accent, sfx_text, sfx_jp, stamp)
  local surf = cairo.ImageSurface.create(cairo.Format.RGB24, w, h)
  local cr = cairo.Context(surf)

  -- paper fill
  cr:set_source_rgb(rgb(palette.paper)); cr:paint()

  -- paper-noise (paper_edge, 3px grid)
  do
    cr:set_source_rgb(rgb(palette.paper_edge))
    for y = 0, h, 3 do for x = 0, w, 3 do cr:rectangle(x, y, 0.7, 0.7) end end
    cr:fill()
  end

  -- halftone (ink dots, 8px grid, faint)
  do
    local r, g, b = rgb(palette.ink)
    cr:set_source_rgba(r, g, b, 0.10)
    for y = 0, h, 8 do for x = 0, w, 8 do
      cr:arc(x, y, 0.9, 0, 2 * math.pi); cr:fill()
    end end
  end

  -- big SFX word, bottom-right, rotated, faint ink
  if sfx_text and sfx_text ~= "" then
    cr:save()
    cr:translate(w * 0.60, h * 0.66 + 30) -- +30: the bottom bar is gone
    cr:rotate(-8 * math.pi / 180)
    cr:select_font_face(family(palette.fonts.sfx), cairo.FontSlant.NORMAL, cairo.FontWeight.NORMAL)
    -- shrink to fit: brush faces are wide and words vary ("KIRA KIRA")
    local size = math.max(140, w * 0.15)
    cr:set_font_size(size)
    local avail = w * 0.40 - 24
    local adv = cr:text_extents(sfx_text).x_advance
    if adv > avail then cr:set_font_size(size * avail / adv) end
    local r, g, b = rgb(palette.ink)
    cr:set_source_rgba(r, g, b, 0.10)
    cr:move_to(0, 0) -- show_text draws at the current point, which translate() does not reset
    cr:show_text(sfx_text)
    cr:restore()
    if sfx_jp then
      cr:save()
      cr:translate(w * 0.64, h * 0.80 + 20)
      cr:rotate(-8 * math.pi / 180)
      cr:select_font_face(family(palette.fonts.jp), cairo.FontSlant.NORMAL, cairo.FontWeight.NORMAL)
      cr:set_font_size(math.max(40, w * 0.045))
      local ar, ag, ab = rgb(accent)
      cr:set_source_rgba(ar, ag, ab, 0.18)
      cr:move_to(0, 0)
      cr:show_text(sfx_jp)
      cr:restore()
    end
  end

  -- corner stamp, top-left, accent ("DESK · <tag>", mockup .awm-wallpaper-sfx.corner)
  cr:save()
  cr:select_font_face(family(palette.fonts.sfx), cairo.FontSlant.NORMAL, cairo.FontWeight.NORMAL)
  cr:set_font_size(42)
  local label = stamp or "DESK"
  local ext = cr:text_extents(label)
  -- the -15deg tilt lifts the tail by adv*sin(15deg) above the baseline, plus
  -- the ascent; size the drop to the label so long tag names clear the wibar
  local tilt = 15 * math.pi / 180
  local lift = ext.x_advance * math.sin(tilt) - ext.y_bearing * math.cos(tilt)
  cr:translate(palette.metrics.sidebar_width + 28, palette.metrics.wibar_height + 12 + lift)
  cr:rotate(-tilt)
  local ar, ag, ab = rgb(accent)
  cr:set_source_rgba(ar, ag, ab, 0.20)
  cr:move_to(0, 0)
  cr:show_text(label)
  cr:restore()

  return surf
end

-- W.set(screen, ink_state, sfx_text?, stamp?) — paint the wallpaper.
function W.set(s, ink_state, sfx_text, stamp)
  s = s or (screen and screen.primary) or (screen and screen[1])
  if not s then return end
  local geo = s.geometry
  local text = sfx_text or config.wallpaper_sfx
  local jp = config.wallpaper_sfx_jp[text]
  local accent = (ink_state and ink_state.color) or palette.ansi.red
  local surf = render(geo.width, geo.height, accent, text, jp, stamp)
  gears.wallpaper.maximized(surf, s)
  surf:finish()
end

return W
