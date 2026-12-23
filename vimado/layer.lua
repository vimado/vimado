-- vimado/layer.lua — client layers on screen (#733, epic #731; the artifact's
-- Layers card): a floating client is lifted (a panel pasted over the page,
-- deeper ontop), a sticky one pinned (its top-right corner folded). Which
-- clients, the lift and rule per skin, the frame's
-- side sizes, its outline and the paint ops in frame coordinates. Pure;
-- vimado/insetmat.lua paints them in the four side titlebars beside the #712 mat
-- and cuts the notches with the client's shape (awesome 4.3; somewm has none).
local M = {}

-- the dog-ear, 96-dpi px (palette.px scales it)
M.PIN = 9

local function fills(c)
  return c.fullscreen or c.maximized or (c.maximized_horizontal and c.maximized_vertical)
end

-- is c (floating, fullscreen, maximized*, vimado_docked, vimado_scratch) lifted
-- under cfg (layers)? Docks sit flush on an edge, scratchpads are bare
function M.lifted(c, cfg)
  if cfg.layers == false or not c.floating then return false end
  if fills(c) or c.vimado_docked or c.vimado_scratch then return false end
  return true
end

-- is c (sticky, ...) pinned under cfg?
function M.pinned(c, cfg)
  if cfg.layers == false or not c.sticky then return false end
  if fills(c) or c.vimado_scratch then return false end
  return true
end

-- the lift, 96-dpi px; fg / bg are palette.role keys. manga: a solid ink
-- offset, the shadow-md / shadow-lg tokens' 4px / 6px; nahui (its shadows are
-- soft, and nothing blurs without a compositor): a 1px border-strong echo
-- on bg 3px behind, a second at 6px ontop.
function M.lift(skin, ontop)
  if skin == "nahui" then
    return { kind = "echo", off = ontop and 6 or 3, echoes = ontop and { 6, 3 } or { 3 }, line = 1,
      fg = "border_strong", bg = "bg" }
  end
  return { kind = "solid", off = ontop and 6 or 4, fg = "fg_1" }
end

-- the rule under a lifted client's title, in the lift's ink, 96-dpi px:
-- manga under a `gap` line of bg, so it reads on an inked titlebar
function M.rule(skin, ontop)
  if skin == "nahui" then return { width = ontop and 2 or 1, fg = "border_strong" } end
  return { width = ontop and 3 or 2, fg = "fg_1", gap = 1, gap_bg = "bg" }
end

-- the dog-ear's ink: a role key, "accent" the line's
function M.pin_ink(skin) return skin == "nahui" and "accent" or "fg_1" end

-- the frame outside the mat and bars, device px: o = { bw = the drawn
-- border, off = the lift, pin = the dog-ear, room = what the top strip holds
-- already (its bar + mat) } -> { top, left, right, bottom }. The border goes
-- round the box, the lift past its right and bottom; a pin with no bar to
-- fold over gets a band of its size on top.
function M.edges(o)
  local bw, off, pin = o.bw or 0, o.off or 0, o.pin or 0
  local top = bw
  if pin > 0 and bw + (o.room or 0) < pin then top = pin - (o.room or 0) end
  return { top = top, left = bw, right = bw + off, bottom = bw + off }
end

-- the client box (border included) w x h with its top-right corner cut by
-- `pin`, at (dx, dy): a flat list of points, clockwise
function M.outline(w, h, pin, dx, dy)
  dx, dy, pin = dx or 0, dy or 0, pin or 0
  if pin > 0 then
    return { dx, dy, dx + w - pin, dy, dx + w, dy + pin, dx + w, dy + h, dx, dy + h }
  end
  return { dx, dy, dx + w, dy, dx + w, dy + h, dx, dy + h }
end

-- the frame's bounding shape: the box and each lift copy behind it (their
-- union). f = M.frame's input.
function M.shape(f)
  local bw_, bh = f.w - f.off, f.h - f.off
  local polys = { M.outline(bw_, bh, f.pin) }
  if f.off > 0 then
    for _, d in ipairs(f.lift.echoes or { f.off }) do polys[#polys + 1] = M.outline(bw_, bh, f.pin, d, d) end
  end
  return polys
end

-- what M.shape draws for f, and bw (the X border the mask is cut with), as
-- one string: the mask is rastered again only when it changes (#771)
function M.shape_key(f, bw)
  local parts = { f.w, f.h, f.off, f.pin, bw or 0 }
  if f.off > 0 then
    for _, d in ipairs(f.lift and f.lift.echoes or {}) do parts[#parts + 1] = d end
  end
  return table.concat(parts, " ")
end

-- everything M.frame paints f from, as one string: a strip keeps its raster
-- while it holds (#776)
function M.frame_key(f)
  local parts = { f.w, f.h, f.l, f.t, f.r, f.b, f.bw, f.off, f.pin, tostring(f.pin_ink), f.mat, f.lw,
    f.head, f.foot, f.edge_top, tostring(f.notches) }
  local L, R = f.lift, f.rule
  parts[#parts + 1] = L and table.concat({ "lift", L.kind, L.off, tostring(L.fg), tostring(L.bg), L.line or 0,
    table.concat(L.echoes or {}, ",") }, ",") or "-"
  parts[#parts + 1] = R and table.concat({ "rule", R.width, tostring(R.fg), R.gap or 0, tostring(R.gap_bg) }, ",") or "-"
  return table.concat(parts, " ")
end

-- paint ops for the frame, device px, frame coordinates (0, 0 = the top
-- strip's corner). f = { w, h = the frame (geometry); l, t, r, b = the side
-- titlebars' sizes; bw, off, pin, mat, lw (the keyline); head, foot = the
-- bars' heights (0: none), edge_top = the frame above the head; lift =
-- M.lift(..) scaled, rule = M.rule(..) scaled or nil, pin_ink, notches = the
-- shape cuts them (else the lift fills the corners) }.
-- -> back (under the bars), over (above the head): lists of
-- { op = "poly", pts, fill, hole = pts (filled even-odd), outside = pts (clip
-- to outside them) } | { op = "rect", x, y, w, h, fill } | { op = "tone", x, y, w, h };
-- fill: a palette.role key, "border" (the client's border colour), "keyline"
-- or "accent". Inside the box only the mat is painted: the head and foot
-- keep their ground.
function M.frame(f)
  local back, over = {}, {}
  local W, H, off, bw, pin = f.w, f.h, f.off, f.bw, f.pin
  local bx, by = W - off, H - off
  local box = M.outline(bx, by, pin)
  local function add(list, op) list[#list + 1] = op end
  local function rect(list, x, y, w, h, fill)
    if w > 0 and h > 0 then add(list, { op = "rect", x = x, y = y, w = w, h = h, fill = fill }) end
  end
  if off > 0 then
    local L = f.lift
    if not f.notches then add(back, { op = "poly", pts = { 0, 0, W, 0, W, H, 0, H }, fill = L.fg, outside = box }) end
    if L.kind == "echo" then
      local n = L.line
      for _, d in ipairs(L.echoes) do
        add(back, { op = "poly", pts = M.outline(bx, by, pin, d, d), fill = L.fg, outside = box,
          hole = M.outline(bx - 2 * n, by - 2 * n, math.max(0, pin - n), d + n, d + n) })
      end
    else
      add(back, { op = "poly", pts = M.outline(bx, by, pin, off, off), fill = L.fg, outside = box })
    end
  end
  if bw > 0 then
    add(back, { op = "poly", pts = box, fill = "border",
      hole = M.outline(bx - 2 * bw, by - 2 * bw, math.max(0, pin - bw), bw, bw) })
  end
  if f.mat > 0 then
    local y0 = f.edge_top + f.head
    local y1 = by - bw - f.foot
    if y1 > y0 then add(back, { op = "tone", x = bw, y = y0, w = bx - 2 * bw, h = y1 - y0 }) end
    -- the keyline on the app's edge
    local lw, aw, ah = f.lw, W - f.l - f.r, H - f.t - f.b
    rect(back, f.l - lw, f.t - lw, aw + 2 * lw, lw, "keyline")
    rect(back, f.l - lw, f.t + ah, aw + 2 * lw, lw, "keyline")
    rect(back, f.l - lw, f.t, lw, ah, "keyline")
    rect(back, f.l + aw, f.t, lw, ah, "keyline")
  end
  local R = f.rule
  if R and off > 0 and f.head > 0 then
    local y = f.edge_top + f.head - R.width
    rect(over, bw, y, bx - 2 * bw, R.width, R.fg)
    if R.gap then rect(over, bw, y - R.gap, bx - 2 * bw, R.gap, R.gap_bg) end
  end
  if pin > 0 then
    if not f.notches then add(over, { op = "poly", pts = { bx - pin, 0, bx, 0, bx, pin }, fill = "bg" }) end
    add(over, { op = "poly", pts = { bx - pin, 0, bx, pin, bx - pin, pin }, fill = f.pin_ink })
  end
  return back, over
end

return M
