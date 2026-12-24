-- vimado/insetmat.lua — the client frame drawn in its four titlebars: the inset
-- mat (#712, ADR 0031; the artifact's Insets card) and the layers (#733; its
-- Layers card). A GUI client sits in a tone mat beside the app (vimado/titlebars.lua
-- stacks the head and foot over the strips) and a hairline border that takes
-- the client's own width on focus. A lifted (floating) or pinned (sticky)
-- client is framed: its X border goes to 0 and the strips draw the border,
-- the lift past its right and bottom, the rule under its title and the
-- dog-ear; on awesome 4.3 the client's shape cuts the notches. Which clients
-- and the geometry are vimado/inset.lua's and vimado/layer.lua's. Runtime.
local config = require("vimado.config")
local palette = require("vimado.palette")
local inset = require("vimado.inset")
local layer = require("vimado.layer")
local draw = require("vimado.draw")
local ink = require("vimado.ink")

local M = {}

function M.on() return config.insets ~= false end
function M.layers() return config.layers ~= false end
-- the strips are built when either draws in them
function M.frames() return M.on() or M.layers() end
function M.is(c) return M.on() and inset.is(c, config) end
function M.applies(c) return M.on() and inset.mat(c, config) end
-- the mat's width, device px
function M.size() return palette.px(inset.MAT) end

function M.lifted(c) return M.layers() and layer.lifted(c, config) end
function M.pinned(c) return M.layers() and layer.pinned(c, config) end
-- a framed client draws its own border
function M.framed(c) return M.lifted(c) or M.pinned(c) end
-- the shape cuts the notches and the fold; somewm 2.1 ignores client shapes
local function notches() return not require("vimado.compat").somewm end

-- a role key (inset.tone's fg / bg, layer's fills) -> colour; "accent": the
-- line's ink
function M.colour(key)
  if key == "accent" then return ink.current().color end
  return palette.role[key]
end

-- paint t (inset.tone) in the box: the step the chips and cells share
function M.paint(cr, t, x, y, w, h, bg)
  draw.tone(cr, t, M.colour(t.fg), bg ~= false and M.colour(t.bg) or nil, x, y, w, h, palette.metrics.dpi_scale)
end

-- c's drawn border while framed: the mat's (a hairline, its width on focus),
-- else the client's own
local function frame_bw(c)
  local base = c.vimado_bw0 or 0
  if M.applies(c) then return inset.border(base, c == client.focus, palette.dpx(1)) end
  return base
end

-- the lift scaled to device px, or nil
local function lift(c)
  if not M.lifted(c) then return nil end
  local l = layer.lift(palette.skin, c.ontop)
  local out = { kind = l.kind, off = palette.px(l.off), fg = l.fg, bg = l.bg, line = palette.dpx(l.line or 0) }
  if l.echoes then
    out.echoes = {}
    for i, d in ipairs(l.echoes) do out.echoes[i] = palette.px(d) end
  end
  return out
end

-- the frame outside the mat and bars (inset.sizes' `edge`); room: what the
-- top strip holds already (its bar + mat)
function M.edges(c, room)
  if not M.framed(c) then return nil end
  local l = lift(c)
  return layer.edges{ bw = frame_bw(c), off = l and l.off or 0,
    pin = M.pinned(c) and palette.px(layer.PIN) or 0, room = room }
end

-- what update_titlebar placed: { [c] = inset.sizes' parts }
local parts = {}
function M.place(c, p) parts[c] = p end
function M.placed(c) return parts[c] end

-- layer.frame's input for c as its titlebars stand, or nil
local function frame(c)
  local g = c:geometry()
  local _, t = c:titlebar_top()
  local _, b = c:titlebar_bottom()
  local _, l = c:titlebar_left()
  local _, r = c:titlebar_right()
  local p = parts[c]
  local framed = M.framed(c)
  local lf = lift(c)
  local rule = lf and layer.rule(palette.skin, c.ontop)
  if rule then
    rule = { width = palette.dpx(rule.width), fg = rule.fg, gap = rule.gap and palette.dpx(rule.gap), gap_bg = rule.gap_bg }
  end
  return { w = g.width, h = g.height, l = l, t = t, r = r, b = b,
    bw = framed and frame_bw(c) or 0, off = lf and lf.off or 0, lift = lf,
    pin = M.pinned(c) and palette.px(layer.PIN) or 0, pin_ink = layer.pin_ink(palette.skin),
    mat = M.applies(c) and M.size() or 0, lw = palette.dpx(1),
    head = p and p.top.bar or 0, foot = p and p.bottom.bar or 0, edge_top = p and p.top.edge or 0,
    rule = rule, notches = notches() }
end

local function fill_of(c, key)
  if key == "border" then return c.border_color or palette.role.client_border_normal end
  if key == "keyline" then return palette.skin == "nahui" and palette.role.border_default or palette.role.fg_1 end
  return M.colour(key)
end

local function path(cr, pts)
  cr:move_to(pts[1], pts[2])
  for i = 3, #pts, 2 do cr:line_to(pts[i], pts[i + 1]) end
  cr:close_path()
end

local function run(c, cr, ops, W, H)
  local cairo = require("lgi").cairo
  local gcolor = require("gears").color
  for _, op in ipairs(ops) do
    cr:save()
    if op.op == "tone" then
      M.paint(cr, inset.tone(palette.skin, c == client.focus), op.x, op.y, op.w, op.h)
    else
      if op.outside then
        cr:rectangle(0, 0, W, H)
        path(cr, op.outside)
        cr.fill_rule = cairo.FillRule.EVEN_ODD
        cr:clip()
      end
      cr:set_source(gcolor(fill_of(c, op.fill)))
      if op.op == "rect" then cr:rectangle(op.x, op.y, op.w, op.h) else path(cr, op.pts) end
      if op.hole then path(cr, op.hole) end
      cr.fill_rule = cairo.FillRule.EVEN_ODD
      cr:fill()
    end
    cr:restore()
  end
end

-- the strip's corner in frame coordinates
local function origin(c, side)
  if side == "top" then return 0, 0 end
  local g = c:geometry()
  local _, t = c:titlebar_top()
  if side == "left" then return 0, t end
  if side == "right" then
    local _, r = c:titlebar_right()
    return g.width - r, t
  end
  local _, b = c:titlebar_bottom()
  return 0, g.height - b
end

-- c's strip on `side` (top | bottom | left | right): fills what its titlebar
-- gives it with the frame's part there; `over`: the top strip's overlay, drawn
-- above the head (the title rule, the dog-ear)
function M.strip(c, side, over)
  local somewm = require("vimado.compat").somewm
  -- 4.3: the strip's last raster and what it was painted from (#776). A
  -- focus round trip (a line switch unfocuses the client as it hides and
  -- focuses it again on return) repaints every titlebar in full; an
  -- unchanged strip is then one copy, not the frame's ops again. Unpinned
  -- frames only: their ops are whole-px boxes, so the copy is the same pixels;
  -- the dog-ear's antialiased edge would round differently through it (and a
  -- sticky client never hides on a line switch). somewm's canvas is a raster
  -- already.
  -- 4.3: the strip's last rasters, keyed by what painted them (#776, #812).
  -- A focus change swaps between a few looks (the tone, the border, and the
  -- in-between before the titlebars resize), so keep the most recent, not one:
  -- an unfocused raster an earlier toggle made is reused, not rastered again.
  local kept, order = {}, {}
  local w = draw.canvas{ name = "vimado.insetmat." .. side .. (over and ".over" or ""), screen = c.screen,
    size = function(width, height)
      -- somewm offers a surface no size (draw.canvas): the strip reads the
      -- titlebar's from the client, re-rastered by place() and resizes
      if (width == math.huge or height == math.huge) and c.valid then
        local g = c:geometry()
        local _, n = c["titlebar_" .. side](c)
        if side == "top" or side == "bottom" then return g.width, n end
        local _, t = c:titlebar_top()
        local _, b = c:titlebar_bottom()
        return n, math.max(0, g.height - t - b)
      end
      return width, height
    end,
    paint = function(_, cr, width, height)
      if not c.valid then return end
      local f = frame(c)
      local x, y = origin(c, side)
      local function paint_on(to)
        local back, top = layer.frame(f)
        to:translate(-x, -y)
        run(c, to, over and top or back, f.w, f.h)
      end
      if somewm or f.pin > 0 then return paint_on(cr) end
      if width <= 0 or height <= 0 then return end
      -- run's other inputs: the mat's tone (focus), the fills' colours
      local key = table.concat({ layer.frame_key(f), x, y, width, height, tostring(c == client.focus),
        tostring(c.border_color), ink.current().color, palette.skin }, "|")
      local entry = kept[key]
      if not entry then
        local cairo = require("lgi").cairo
        local surf = cairo.ImageSurface(cairo.Format.ARGB32, math.ceil(width), math.ceil(height))
        paint_on(cairo.Context(surf))
        entry = { surf = surf }
        kept[key] = entry
        order[#order + 1] = key
        if #order > 8 then kept[table.remove(order, 1)] = nil end
      end
      cr:set_source_surface(entry.surf, 0, 0)
      cr:paint()
    end }
  if somewm then
    c:connect_signal("property::size", function() if c.valid then w:relayout() end end)
  end
  -- a framed client's border is drawn here, in vimado/init.lua's state colour
  c:connect_signal("property::border_color", function()
    if c.valid and M.framed(c) then if somewm then w:relayout() else w:redraw() end end
  end)
  return w
end

-- the bounding shape: the box with its fold and lift copies; nil unframed
local function shape_fn(c)
  return function(cr, w, h)
    local f = frame(c)
    f.w, f.h = w, h
    for _, pts in ipairs(layer.shape(f)) do path(cr, pts) end
  end
end

-- c's mask as layer.shape_key: what it was last rastered from
local function mask_key(c)
  return layer.shape_key(frame(c), c.border_width or 0)
end

-- the mask, once a tick: placing the four sides resizes the client up to four
-- times, each a shape.update.all (an A1 raster of the whole frame); a focus
-- change that moves nothing rasters none (#771)
local due = {}
-- clients whose sizes or mask wait for them to show (setup's arrange): a line
-- switch unfocuses the line's client as it hides, and focuses it again as it
-- comes back, so neither needs the in-between frame
local hidden = {}
local function shape_now(c)
  due[c] = nil
  if not c.valid then return end
  if not c:isvisible() then hidden[c] = true; return end
  if M.framed(c) then
    local k = mask_key(c)
    if c.vimado_layer_shape == k then return end
    local first = not c.vimado_layer_shape
    c.vimado_layer_shape = k
    if first then c.shape = shape_fn(c) else require("awful").client.shape.update.all(c) end
  elseif c.vimado_layer_shape then
    c.vimado_layer_shape = nil
    c.shape = nil
  end
end

-- cut c's notches and fold (4.3), or give the shape back
function M.reshape(c)
  if not c.valid or not notches() or due[c] then return end
  due[c] = true
  require("gears").timer.delayed_call(shape_now, c)
end

-- awful.client.shape rasters every shaped client's mask on each property::size
-- and property::border_width: a framed client's goes through reshape (keyed,
-- once a tick), every other client's stays as awful does it
local function own_resizes()
  local update = require("awful").client.shape.update
  local function resized(c)
    if c.vimado_layer_shape then M.reshape(c) else update.all(c) end
  end
  for _, sig in ipairs({ "property::size", "property::border_width" }) do
    client.disconnect_signal(sig, update.all)
    client.connect_signal(sig, resized)
  end
end

-- the X border: none while framed (the strips draw it), a hairline under the
-- mat, the client's own width on focus; restored when both go. Never touched
-- while fullscreen: the width the client had before is what it gets back.
function M.border(c)
  if not c.valid or c.fullscreen then return end
  local base = c.vimado_bw0
  -- recorded a tick after manage (setup): awful.rules' border_width lands
  -- after the handlers connected here, the X window's own before it
  if base == nil then return end
  local want = base
  if M.framed(c) then want = 0
  elseif M.applies(c) then want = inset.border(base, c == client.focus, palette.dpx(1)) end
  if c.border_width ~= want then c.border_width = want end
end

-- the strips repaint on focus and the line's ink; the border, sizes and shape
-- follow focus and what decides the mat and the layers. update: vimado/init.lua's
-- update_titlebar (sizes); refocus: the same on focus, a no-op while the sizes
-- stay (#770).
function M.setup(update, refocus)
  if not M.frames() then return end
  if notches() then own_resizes() end
  local function both(c)
    if not c.valid then return end
    update(c); M.border(c); M.reshape(c)
  end
  -- focus changes a framed mat client's drawn border width, so maybe its
  -- sizes (a resize reshapes it, own_resizes): once a tick, once it shows
  local settling = {}
  local function settle(c)
    settling[c] = nil
    if not c.valid then return end
    if not c:isvisible() then hidden[c] = true; return end
    if M.framed(c) and M.applies(c) then refocus(c) end
  end
  local function focus(c)
    if not c.valid then return end
    M.border(c)
    if M.framed(c) and M.applies(c) and not settling[c] then
      settling[c] = true
      require("gears").timer.delayed_call(settle, c)
    end
  end
  client.connect_signal("focus", focus)
  client.connect_signal("unfocus", focus)
  -- every way a client comes into view (a line, a minimized or moved client)
  -- arranges its screen, after the focus it lands on
  require("awful").screen.connect_for_each_screen(function(s)
    s:connect_signal("arrange", function()
      for c in pairs(hidden) do
        if not c.valid then hidden[c] = nil
        elseif c:isvisible() then hidden[c] = nil; settle(c); M.reshape(c) end
      end
    end)
  end)
  for _, sig in ipairs({ "property::fullscreen", "property::maximized", "property::maximized_horizontal",
      "property::maximized_vertical", "property::class", "property::transient_for", "property::type",
      "property::floating", "property::sticky", "property::ontop", "property::vimado_docked",
      "property::vimado_scratch" }) do
    client.connect_signal(sig, both)
  end
  client.connect_signal(require("vimado.compat").signal("manage"), function(c)
    require("gears").timer.delayed_call(function()
      if not c.valid then return end
      c.vimado_bw0 = c.border_width or 0
      both(c)
    end)
  end)
  client.connect_signal(require("vimado.compat").signal("unmanage"), function(c)
    parts[c], hidden[c], due[c], settling[c] = nil, nil, nil, nil
  end)
end

return M
