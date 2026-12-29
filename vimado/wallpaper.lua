-- vimado/wallpaper.lua — Cairo-rendered manga wallpaper.
-- Modes (mockup .awm-desktop.wall-*): "pattern" paper + halftone, "panel" an
-- image in one koma on the desk, "full" an image full bleed. The SFX word and
-- the corner stamp sit on top in every mode, restyled per mode. The stamp names
-- the line: its own desktop wibox, so a tag switch leaves the surface alone (#524).
-- The SFX word's Japanese line is in the line's ink (but in the full mode): its
-- own wibox too, so an ink change leaves the surface alone (#787).
local gears = require("gears")
local lgi = require("lgi")
local cairo = lgi.cairo
local GdkPixbuf = lgi.GdkPixbuf
local palette = require("vimado.palette")
local config = require("vimado.config")
local aux = require("vimado.aux")
local gutter = require("vimado.gutter")
local compat = require("vimado.compat")
local wallkey = require("vimado.wallkey")
local drawgeom = require("vimado.drawgeom")

local W = {}

local function rgb(c)
  return tonumber(c:sub(2,3),16)/255, tonumber(c:sub(4,5),16)/255, tonumber(c:sub(6,7),16)/255
end

-- cairo's toy API wants a bare family; palette fonts are Pango "Family Size".
local function family(pango) return (pango:gsub("%s+[%d.]+$", "")) end

-- ── image ───────────────────────────────────────────────────────────────────

-- CSS filter grayscale(1) contrast(1.18) brightness(1.04), approximated with
-- blend operators (a per-pixel Lua loop is too slow at screen size).
local function snapshot(img, w, h)
  local copy = cairo.ImageSurface.create(cairo.Format.ARGB32, w, h)
  local cc = cairo.Context(copy)
  cc:set_source_surface(img, 0, 0); cc:paint()
  return copy
end
local function ink_print(img, w, h)
  -- the opaque-source blends below also fill transparent pixels; keep the
  -- original alpha to cut them back out at the end
  local orig = snapshot(img, w, h)
  local cr = cairo.Context(img)
  -- any gray source has zero saturation: keeps the image's luminosity only
  cr:set_operator(cairo.Operator.HSL_SATURATION)
  cr:set_source_rgb(0.5, 0.5, 0.5)
  cr:paint()
  -- overlaying the image on itself steepens the curve around mid-gray;
  -- at alpha .36 the slope is ~1.18
  local gray = snapshot(img, w, h)
  cr:set_operator(cairo.Operator.OVERLAY)
  cr:set_source_surface(gray, 0, 0)
  cr:paint_with_alpha(0.36)
  gray:finish()
  -- brightness: lift the lights a touch
  cr:set_operator(cairo.Operator.SCREEN)
  cr:set_source_rgb(0.04, 0.04, 0.04)
  cr:paint()
  cr:set_operator(cairo.Operator.DEST_IN)
  cr:set_source_surface(orig, 0, 0)
  cr:paint()
  orig:finish()
end

-- path cover-fitted (object-fit: cover) into a w x h surface; nil, err if it
-- doesn't load. Cached, since an ink change repaints the wallpaper:
-- per (mode, path), at most one size per screen, so differently sized heads
-- don't evict each other and resizes don't pile up screen-sized surfaces.
-- Failures are cached too (a config change needs a restart anyway).
-- A rotation slot ("rot:...", vimado/wallcycle.lua) keeps only its current
-- path: a directory of images would otherwise pile up one surface each.
local cache, failed, warned, shown = {}, {}, {}, {}
local function drop(key)
  for k, old in pairs(cache[key] or {}) do
    if k ~= "n" then old:finish() end
  end
  cache[key] = nil
end
local function cover(slot, path, w, h, print_ink)
  if failed[path] then return nil, failed[path] end
  local key, size = slot .. "|" .. path, w .. "x" .. h
  if slot:sub(1, 4) == "rot:" and shown[slot] ~= path then
    if shown[slot] then drop(slot .. "|" .. shown[slot]) end
    shown[slot] = path
  end
  local sizes = cache[key] or { n = 0 }
  cache[key] = sizes
  if sizes[size] then return sizes[size] end
  local function fail(err) failed[path] = err; return nil, err end
  local fmt, iw, ih = GdkPixbuf.Pixbuf.get_file_info(path)
  if not fmt or iw <= 0 or ih <= 0 then return fail("unreadable image") end
  -- load at the target scale so SVGs render sharp instead of upscaling
  local scale = math.max(w / iw, h / ih)
  local sw, sh = math.ceil(iw * scale), math.ceil(ih * scale)
  local pb, err = GdkPixbuf.Pixbuf.new_from_file_at_scale(path, sw, sh, false)
  if not pb then return fail(tostring(err)) end
  local src = awesome.pixbuf_to_surface(pb._native, path)
  if not cairo.Surface:is_type_of(src) then src = cairo.Surface(src, true) end

  local img = cairo.ImageSurface.create(cairo.Format.ARGB32, w, h)
  local cr = cairo.Context(img)
  cr:set_source_surface(src, (w - sw) / 2, (h - sh) / 2)
  cr:paint()
  if print_ink then ink_print(img, w, h) end
  -- more sizes than screens: a resize left stale ones. Safe to drop, since
  -- render() copies the image into the wallpaper surface.
  if sizes.n >= screen.count() then
    for k, old in pairs(sizes) do
      if k ~= "n" then old:finish(); sizes[k] = nil end
    end
    sizes.n = 0
  end
  sizes[size], sizes.n = img, sizes.n + 1
  return img
end

-- the halftone over the image (.awm-wall-ht): ink dots on a 5px grid,
-- multiplied, fading in along a 160deg gradient from 35% to 100%
local function halftone(cr, x, y, w, h, alpha)
  cr:save()
  cr:rectangle(x, y, w, h); cr:clip()
  cr:push_group()
  cr:set_source_rgb(rgb(palette.role.fg_1))
  for yy = y + 2.5, y + h, 5 do for xx = x + 2.5, x + w, 5 do
    cr:new_sub_path(); cr:arc(xx, yy, 0.95, 0, 2 * math.pi)
  end end
  cr:fill()
  cr:pop_group_to_source()
  -- CSS gradient line for 160deg, through the box centre
  local a = math.rad(160)
  local dx, dy = math.sin(a), -math.cos(a)
  local half = (math.abs(w * dx) + math.abs(h * dy)) / 2
  local cx, cy = x + w / 2, y + h / 2
  local mask = cairo.Pattern.create_linear(cx - dx * half, cy - dy * half, cx + dx * half, cy + dy * half)
  mask:add_color_stop_rgba(0.35, 0, 0, 0, 0)
  mask:add_color_stop_rgba(1, 0, 0, 0, alpha)
  cr:set_operator(cairo.Operator.MULTIPLY)
  cr:mask(mask)
  cr:restore()
end

-- the desk area the image modes fill (.awm-wall): below the wibar, beside the
-- gutter (or above it on portrait screens) when it's shown
-- zen (#331): no wibar either, the desk is the whole screen
local function desk_area(w, h, aux_on, zen, gutter_w)
  local m = palette.metrics
  local x, right, y, bottom = 0, 0, zen and 0 or m.wibar_height, 0
  if aux_on then
    local orient = aux.mode(w, h).orient
    if orient == "horizontal" then bottom = m.aux_height end
    x, right = aux.inset(orient, config.gutter_side, gutter_w) -- its side (#706)
  end
  return x, y, w - x - right, h - y - bottom
end

local function draw_full(cr, img, x, y, w, h)
  cr:set_source_surface(img, x, y)
  cr:paint()
  halftone(cr, x, y, w, h, 0.28)
end

-- the panel's content box (.awm-wall-koma is content-box: the 5px border sits
-- outside it), right-aligned and centred in the padded desk area
local PANEL_BORDER = 5
local function vimado_box(w, h, ax, ay, aw, ah)
  local pt, pr, pb, pl = h * 0.05, w * 0.06, h * 0.09, w * 0.05
  local cw, ch = aw - pl - pr, ah - pt - pb
  local kw = math.floor(math.min(cw * 0.56, 880))
  local kh = math.floor(math.min(ch * 0.76, 640))
  local b = PANEL_BORDER
  return ax + aw - pr - kw - b, ay + pt + (ch - kh) / 2, kw, kh
end

local function draw_panel(cr, img, kx, ky, kw, kh, caption)
  local b = PANEL_BORDER
  cr:save()
  cr:translate(kx + kw / 2, ky + kh / 2)
  cr:rotate(math.rad(-1.2))
  cr:translate(-kw / 2, -kh / 2)

  cr:set_source_rgb(rgb(palette.role.surface_1))
  cr:rectangle(0, 0, kw, kh); cr:fill()
  cr:set_source_surface(img, 0, 0)
  cr:rectangle(0, 0, kw, kh); cr:fill()
  halftone(cr, 0, 0, kw, kh, 0.22)
  -- 3px paper keyline just inside the border (outline: 3px, offset -8px)
  cr:set_source_rgb(rgb(palette.role.bg))
  cr:set_line_width(3)
  cr:rectangle(1.5, 1.5, kw - 3, kh - 3); cr:stroke()
  cr:set_source_rgb(rgb(palette.role.fg_1))
  cr:set_line_width(b)
  cr:rectangle(-b / 2, -b / 2, kw + b, kh + b); cr:stroke()

  -- caption box at the panel's top-left corner (.awm-wall-cap)
  cr:select_font_face(family(palette.fonts.hand), cairo.FontSlant.NORMAL, cairo.FontWeight.NORMAL)
  cr:set_font_size(18)
  local fe = cr:font_extents()
  local adv = cr:text_extents(caption).x_advance
  local bw, pad_x, pad_y = 2, 10, 3
  local cw, ch = adv + 2 * (pad_x + bw), fe.height + 2 * (pad_y + bw)
  cr:set_source_rgb(rgb(palette.role.bg))
  cr:rectangle(-2, -2, cw, ch); cr:fill()
  cr:set_source_rgb(rgb(palette.role.fg_1))
  cr:set_line_width(bw)
  cr:rectangle(-2 + bw / 2, -2 + bw / 2, cw - bw, ch - bw); cr:stroke()
  cr:move_to(-2 + bw + pad_x, -2 + bw + pad_y + fe.ascent)
  cr:show_text(caption)
  cr:restore()
end

-- ── SFX ─────────────────────────────────────────────────────────────────────

-- text at the current origin, CSS-style: fill and/or stroke, an optional
-- drop shadow, and the element's opacity over all of it
local function ink_text(cr, text, st)
  cr:push_group()
  local function glyphs(dx, dy, fill, stroke)
    cr:move_to(dx, dy) -- show_text/text_path draw at the current point
    cr:text_path(text)
    if fill then cr:set_source_rgb(rgb(fill)); cr:fill_preserve() end
    if stroke then cr:set_source_rgb(rgb(stroke)); cr:set_line_width(st.stroke_width); cr:stroke_preserve() end
    cr:new_path()
  end
  if st.shadow then
    glyphs(st.shadow_off, st.shadow_off, st.fill and st.shadow, st.stroke and st.shadow)
  end
  glyphs(0, 0, st.fill, st.stroke)
  cr:pop_group_to_source()
  cr:paint_with_alpha(st.alpha)
end

-- per-mode SFX styles (styles.css .awm-desktop.wall-* .awm-wallpaper-sfx)
local function sfx_styles(mode, accent)
  local ink, paper = palette.role.fg_1, palette.role.bg
  if mode == "full" then
    return {
      main   = { stroke = paper, stroke_width = 3, shadow = ink, shadow_off = 3, alpha = 0.70 },
      jp     = { fill = paper, shadow = ink, shadow_off = 3, alpha = 0.90 },
      corner = { fill = accent, stroke = paper, stroke_width = 2, shadow = ink, shadow_off = 3, alpha = 0.95 },
    }
  elseif mode == "panel" then
    return {
      main   = { stroke = ink, stroke_width = 3, shadow = paper, shadow_off = 2, alpha = 0.35 },
      jp     = { fill = accent, alpha = 0.18 },
      corner = { fill = accent, alpha = 0.20 },
    }
  end
  return {
    main   = { fill = ink, alpha = 0.10 },
    jp     = { fill = accent, alpha = 0.18 },
    corner = { fill = accent, alpha = 0.20 },
  }
end

local SFX_TILT = 8 * math.pi / 180

local function jp_font(cr, w)
  cr:select_font_face(family(palette.fonts.jp), cairo.FontSlant.NORMAL, cairo.FontWeight.NORMAL)
  cr:set_font_size(math.max(40, w * 0.045))
end

-- the Japanese line's origin on a w x h screen
local function jp_origin(w, h) return w * 0.64, h * 0.80 + 20 end

-- the Japanese line is in the ink but in the full mode (paper): there it is
-- the surface's, elsewhere set_jp's own wibox (#787)
local function jp_in_surface(mode) return mode == "full" end

-- the big SFX word, and its Japanese line where jp_in_surface
local function draw_sfx(cr, w, h, sfx_text, sfx_jp, st)
  -- big SFX word, bottom-right, rotated
  if sfx_text and sfx_text ~= "" then
    cr:save()
    cr:translate(w * 0.60, h * 0.66 + 30) -- +30: the bottom bar is gone
    cr:rotate(-SFX_TILT)
    cr:select_font_face(family(palette.fonts.sfx), cairo.FontSlant.NORMAL, cairo.FontWeight.NORMAL)
    -- shrink to fit: brush faces are wide and words vary ("KIRA KIRA")
    local size = math.max(140, w * 0.15)
    cr:set_font_size(size)
    local avail = w * 0.40 - 24
    local adv = cr:text_extents(sfx_text).x_advance
    if adv > avail then cr:set_font_size(size * avail / adv) end
    ink_text(cr, sfx_text, st.main)
    cr:restore()
    if sfx_jp then
      cr:save()
      cr:translate(jp_origin(w, h))
      cr:rotate(-SFX_TILT)
      jp_font(cr, w)
      ink_text(cr, sfx_jp, st.jp)
      cr:restore()
    end
  end
end

-- ── corner stamp ────────────────────────────────────────────────────────────
-- top-left, in the accent ("DESK · <tag>", mockup .awm-wallpaper-sfx.corner)

local STAMP_SIZE, STAMP_TILT = 42, math.rad(15)
local stamps = setmetatable({}, { __mode = "k" })  -- screen -> { box, canvas, key, ... }

local function stamp_font(cr)
  cr:select_font_face(family(palette.fonts.sfx), cairo.FontSlant.NORMAL, cairo.FontWeight.NORMAL)
  cr:set_font_size(STAMP_SIZE)
end

local jps = setmetatable({}, { __mode = "k" })  -- screen -> the Japanese line's box

-- a desktop wibox that draws one tilted text over the wallpaper; place() sizes
-- it. font(cr, st): the text's face and size
local function text_box(s, name, tilt, font, store)
  local st = { w = 1, h = 1 }
  st.canvas = require("vimado.draw").canvas{ name = name, screen = s,
    size = function() return st.w, st.h end,
    paint = function(_, cr)
      if not st.label then return end
      cr:translate(st.x, st.y)
      cr:rotate(-tilt)
      font(cr, st)
      ink_text(cr, st.label, st.style)
    end }
  st.box = require("wibox"){ screen = s, width = 1, height = 1, bg = "#00000000",
    visible = true, type = "desktop", widget = st.canvas }
  st.box.input_passthrough = true
  s:connect_signal("removed", function()
    st.box.visible = false
    store[s] = nil
  end)
  return st
end

-- create s's stamp box and the Japanese line's. Before the bars: drawins stack
-- in the order they are mapped, and a stamp over the gutter would cover its
-- edge. So they are never unmapped either (mapping again puts them on top):
-- with nothing to show each is an empty 1px box. nahui has neither.
function W.setup(s)
  if palette.skin == "nahui" then return end
  if not stamps[s] then stamps[s] = text_box(s, "vimado.wallpaper.stamp", STAMP_TILT, stamp_font, stamps) end
  if not jps[s] then jps[s] = text_box(s, "vimado.wallpaper.jp", SFX_TILT, function(cr, st) jp_font(cr, st.sw) end, jps) end
end

-- label: the stamp's text; false: none (zen, #331)
local function set_stamp(s, label, mode, accent)
  local st = stamps[s]
  if not st then return end
  if not label then
    if st.label then
      st.key, st.label, st.w, st.h = nil, nil, 1, 1
      st.box:geometry{ width = 1, height = 1 }
      st.canvas:relayout()
      st.canvas:redraw()
    end
    return
  end
  local geo = s.geometry
  local key = table.concat({ label, mode, accent, geo.x, geo.y, geo.width, geo.height, gutter.width(s) }, "\0")
  if key ~= st.key then
    st.key, st.label, st.style = key, label, sfx_styles(mode, accent).corner
    local probe = cairo.ImageSurface.create(cairo.Format.A8, 1, 1)
    local cr = cairo.Context(probe)
    stamp_font(cr)
    local ext = cr:text_extents(label)
    probe:finish()
    -- the tilt lifts the tail by adv*sin(15deg) above the baseline, plus the
    -- ascent; size the drop to the label so long tag names clear the wibar
    local lift = ext.x_advance * math.sin(STAMP_TILT) - ext.y_bearing * math.cos(STAMP_TILT)
    local ox = (config.gutter_side == "right" and 0 or gutter.width(s)) + 28 -- clear of a left gutter
    local oy = palette.metrics.wibar_height + 12 + lift
    -- the stroke and the shadow reach past the glyphs
    local pad = (st.style.stroke_width or 0) + (st.style.shadow_off or 0) + 1
    local x1, y1, x2, y2 = drawgeom.tilted(ext.x_bearing - pad, ext.y_bearing - pad,
      ext.x_bearing + ext.width + pad, ext.y_bearing + ext.height + pad, -STAMP_TILT)
    local left, top = math.max(0, math.floor(ox + x1)), math.max(0, math.floor(oy + y1))
    -- a long name ends at the screen's edge, not on the next head
    st.w = math.max(1, math.min(math.ceil(ox + x2), geo.width) - left)
    st.h = math.max(1, math.min(math.ceil(oy + y2), geo.height) - top)
    st.x, st.y = ox - left, oy - top
    st.box:geometry{ x = geo.x + left, y = geo.y + top, width = st.w, height = st.h }
    st.canvas:relayout()
    st.canvas:redraw()
  end
end

-- the SFX word's Japanese line (nil: none) at its place in the wallpaper
-- (draw_sfx's origin and tilt), painted in the accent over it: the same
-- pixels as on the surface, as the box clears the glyphs, stroke and shadow
local function set_jp(s, jp, mode, accent)
  local st = jps[s]
  if not st then return end
  if not jp then
    if st.label then
      st.key, st.label, st.w, st.h = nil, nil, 1, 1
      st.box:geometry{ width = 1, height = 1 }
      st.canvas:relayout()
      st.canvas:redraw()
    end
    return
  end
  local geo = s.geometry
  local style = sfx_styles(mode, accent).jp
  local key = table.concat({ jp, mode, style.fill, geo.x, geo.y, geo.width, geo.height }, "\0")
  if key == st.key then return end
  st.key, st.label, st.style, st.sw = key, jp, style, geo.width
  local probe = cairo.ImageSurface.create(cairo.Format.A8, 1, 1)
  local cr = cairo.Context(probe)
  jp_font(cr, geo.width)
  local ext = cr:text_extents(jp)
  probe:finish()
  local ox, oy = jp_origin(geo.width, geo.height)
  local pad = (style.stroke_width or 0) + (style.shadow_off or 0) + 1
  local x1, y1, x2, y2 = drawgeom.tilted(ext.x_bearing - pad, ext.y_bearing - pad,
    ext.x_bearing + ext.width + pad, ext.y_bearing + ext.height + pad, -SFX_TILT)
  -- whole px: the glyphs land on the same subpixels as on the surface
  local left, top = math.max(0, math.floor(ox + x1)), math.max(0, math.floor(oy + y1))
  st.w = math.max(1, math.min(math.ceil(ox + x2), geo.width) - left)
  st.h = math.max(1, math.min(math.ceil(oy + y2), geo.height) - top)
  st.x, st.y = ox - left, oy - top
  st.box:geometry{ x = geo.x + left, y = geo.y + top, width = st.w, height = st.h }
  st.canvas:relayout()
  st.canvas:redraw()
end

-- ── render ──────────────────────────────────────────────────────────────────

-- The layer repeats every 24 px, the LCM of the 3 px noise grid and the 8 px
-- halftone grid, so one tile is drawn and the layer is painted from it (#577).
-- Halftone dots on the tile's edges are drawn at both 0 and 24 to wrap.
local TILE = 24

local function draw_tile(cr)
  cr:set_source_rgb(rgb(palette.role.bg)); cr:paint()
  -- paper-noise (paper_edge, 3px grid)
  cr:set_source_rgb(rgb(palette.role.surface_3))
  for y = 0, TILE - 1, 3 do for x = 0, TILE - 1, 3 do cr:rectangle(x, y, 0.7, 0.7) end end
  cr:fill()

  -- halftone (ink dots, 8px grid, faint)
  local r, g, b = rgb(palette.role.fg_1)
  cr:set_source_rgba(r, g, b, 0.10)
  for y = 0, TILE, 8 do for x = 0, TILE, 8 do
    cr:arc(x, y, 0.9, 0, 2 * math.pi); cr:fill()
  end end
end

local function draw_pattern(cr, w, h)
  local tile = cairo.ImageSurface.create(cairo.Format.RGB24, TILE, TILE)
  draw_tile(cairo.Context(tile))
  local pat = cairo.Pattern.create_for_surface(tile)
  pat:set_extend(cairo.Extend.REPEAT)
  cr:set_source(pat); cr:paint()
  tile:finish()
end

-- the image for wall's mode, sized for this screen; nil (after one warning
-- per path) when it can't load, so the caller falls back to the pattern
local function wall_image(wall, box_w, box_h)
  if wall.mode == "pattern" then return nil end
  if not wall.image then
    -- a rotation shows the pattern until its first listing lands
    if not wall.rotate and not warned[wall.mode] then
      warned[wall.mode] = true
      gears.debug.print_warning(("manga: no wallpaper image for mode %q; using pattern"):format(wall.mode))
    end
    return nil
  end
  local img, err = cover(wall.slot or wall.mode, wall.image, box_w, box_h, config.wallpaper_ink_print)
  if not img and not warned[wall.image] then
    warned[wall.image] = true
    gears.debug.print_warning(("manga: wallpaper %s: %s; using pattern"):format(wall.image, err))
  end
  return img
end

-- The paper + halftone layer is the same for every ink and costs a full-screen
-- paint: keep it as a surface per screen size (~33MB at
-- 4K). The signature lists every role draw_pattern reads (bg, surface_3, fg_1): add
-- any new one here. A theme switch (palette.apply) changes it, which drops
-- every surface; a RandR resize leaves old sizes behind, so cap the count.
local MAX_LAYERS = 4
local layers, nlayers, layers_sig = {}, 0, nil

local function pattern_layer(w, h)
  local sig = table.concat({ palette.role.bg, palette.role.surface_3, palette.role.fg_1 }, "|")
  if sig ~= layers_sig then
    for _, l in pairs(layers) do l:finish() end
    layers, nlayers, layers_sig = {}, 0, sig
  end
  local key = w .. "x" .. h
  local layer = layers[key]
  if not layer then
    if nlayers >= MAX_LAYERS then
      for _, l in pairs(layers) do l:finish() end
      layers, nlayers = {}, 0
    end
    layer = cairo.ImageSurface.create(cairo.Format.RGB24, w, h)
    draw_pattern(cairo.Context(layer), w, h)
    layers[key], nlayers = layer, nlayers + 1
  end
  return layer
end

-- nahui (assets/Wallpapers, .wm-wall full + grain): the theme's gradient, or
-- the user's image in the full and panel modes (a bad path warns once), full bleed in its own colours
-- under the 4% grain (0.6px dots on a 3px grid). No SFX, no screentone, no
-- frame, no tag ink: the same picture on every tag.
-- -> the path of the picture drawn, nil on the plain ground
local function draw_nahui(cr, w, h, wall)
  cr:set_source_rgb(rgb(palette.role.bg)); cr:paint()
  local img
  local path = wall.image
  -- not wall_image(): that prints the image in ink (wallpaper_ink_print). The
  -- bundled manga art is no nahui picture: without the user's own image the
  -- theme's wallpaper shows in every mode (#491)
  if wall.mode ~= "pattern" and wall.image and not wall.stock then
    local err
    img, err = cover(wall.slot or wall.mode, wall.image, w, h, false)
    if not img and not warned[wall.image] then
      warned[wall.image] = true
      gears.debug.print_warning(("vimado: wallpaper %s: %s; using the theme's"):format(wall.image, err))
    end
  end
  if not img then
    path = ("%swallpapers/%s.svg"):format(config.root, palette.theme)
    local err
    -- the vivid themes ship none: the plain ground is theirs
    local f = io.open(path)
    if f then
      f:close()
      img, err = cover("nahui", path, w, h, false)
    end
    if f and not img and not warned[path] then
      warned[path] = true
      gears.debug.print_warning(("vimado: wallpaper %s: %s; using the plain ground"):format(path, err))
    end
  end
  if img then cr:set_source_surface(img, 0, 0); cr:paint() end
  local step = palette.dpx(3)
  local tile = cairo.ImageSurface.create(cairo.Format.ARGB32, step, step)
  local tc = cairo.Context(tile)
  -- the design's grain is a 4% overlay (tokens rgba); role.grain is that
  -- colour pre-blended over bg, which paints opaque patches on the gradient
  local g = (require("vimado.tokens").rgba[palette.theme] or {}).grain
  if g then tc:set_source_rgba(g[1] / 255, g[2] / 255, g[3] / 255, g[4])
  else tc:set_source_rgb(rgb(palette.role.grain)) end
  -- unrounded: dpx would snap 0.6 to 1 (2.8x the dot area)
  tc:arc(step / 2, step / 2, 0.6 * palette.metrics.dpi_scale, 0, 2 * math.pi)
  tc:fill()
  local pat = cairo.Pattern.create_for_surface(tile)
  pat:set_extend(cairo.Extend.REPEAT)
  cr:set_source(pat)
  cr:paint()
  tile:finish()
  return img and path or nil
end

-- -> the surface, the mode drawn (an image that can't load falls back to the
-- pattern), the path of the image drawn (nil: none)
local function render(w, h, sfx_text, sfx_jp, wall)
  local surf = cairo.ImageSurface.create(cairo.Format.RGB24, w, h)
  local cr = cairo.Context(surf)
  if palette.skin == "nahui" then
    local image = draw_nahui(cr, w, h, wall)
    return surf, wall.mode, image
  end

  local ax, ay, aw, ah = desk_area(w, h, wall.aux, wall.zen, wall.gutter_w)
  local mode, img = wall.mode, nil
  local kx, ky, kw, kh
  if mode == "panel" then
    kx, ky, kw, kh = vimado_box(w, h, ax, ay, aw, ah)
    img = wall_image(wall, kw, kh)
  elseif mode == "full" then
    img = wall_image(wall, aw, ah)
  end
  if not img then mode = "pattern" end

  -- paper + halftone: the desk shows through transparent images too
  cr:set_source_surface(pattern_layer(w, h), 0, 0); cr:paint()
  if mode == "full" then
    draw_full(cr, img, ax, ay, aw, ah)
  elseif mode == "panel" then
    local caption = ("fig. %02d · %s"):format(wall.tag or 0, wall.custom and "tag" or "desk")
    draw_panel(cr, img, kx, ky, kw, kh, caption)
  end

  draw_sfx(cr, w, h, sfx_text, jp_in_surface(mode) and sfx_jp or nil, sfx_styles(mode))
  -- manga frames the stage in a 3px ink border (components/Desktop); it shows
  -- in the screen-edge gap, over the wallpaper and the SFX. nahui is borderless
  if palette.skin == "manga" then
    local bw = palette.px(3)
    cr:set_source_rgb(rgb(palette.role.fg_1))
    cr:set_line_width(bw)
    cr:rectangle(ax + bw / 2, ay + bw / 2, aw - bw, ah - bw)
    cr:stroke()
  end
  return surf, mode, img and wall.image or nil
end

local painted = setmetatable({}, { __mode = "k" })  -- screen -> { key, mode drawn, image drawn }

-- W.set(screen, ink_state, sfx_text?, stamp?, wall?) — paint the wallpaper, unless
-- what it shows is unchanged, and the corner stamp over it; stamp false: none.
-- wall: { mode, image, stock, custom, tag, aux, zen, slot } (settings.wallpaper + tag index,
-- whether the gutter is shown, zen, wallcycle's cache slot); nil paints the pattern.
function W.set(s, ink_state, sfx_text, stamp, wall)
  s = s or (screen and screen.primary) or (screen and screen[1])
  if not s then return end
  wall = wall or { mode = "pattern" }
  wall.gutter_w = gutter.width(s) -- the drawn bar's, not the metrics minimum (#721)
  local geo = s.geometry
  local text = sfx_text or config.wallpaper_sfx
  local jp = config.wallpaper_sfx_jp[text]
  local accent = (ink_state and ink_state.color) or palette.ansi.red
  local root_w, root_h = root.size()
  local key = wallkey.key({ skin = palette.skin, x = geo.x, y = geo.y, w = geo.width, h = geo.height,
    root_w = root_w, root_h = root_h, text = text, jp = jp,
    ink_print = config.wallpaper_ink_print }, wall)
  local last = painted[s]
  if not last or last.key ~= key then
    local surf, mode, image = render(geo.width, geo.height, text, jp, wall)
    compat.wallpaper(surf, s)
    surf:finish()
    last = { key = key, mode = mode, image = image }
    painted[s] = last
  end
  set_stamp(s, stamp ~= false and (stamp or "DESK"), last.mode, accent)
  -- draw_sfx's condition: the Japanese line goes with the word
  local own = palette.skin ~= "nahui" and text and text ~= "" and not jp_in_surface(last.mode)
  set_jp(s, own and jp or nil, last.mode, accent)
end

-- the path of the image s shows; nil when none is drawn, whatever the config asks for
function W.image(s)
  return painted[s] and painted[s].image
end

return W
