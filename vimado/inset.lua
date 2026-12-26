-- vimado/inset.lua — GUI clients as insets in a terminal page (#712, ADR 0031
-- TUI first; the artifact's Insets card): a client whose class isn't a
-- terminal's sits in a tone mat, as a photo inlaid in a manga page. Which
-- clients, the `insets` knob's check, the mat's side sizes, the
-- tone per skin, the border width. Pure; vimado/insetmat.lua draws the mat in
-- side titlebars and sets the border, vimado/bartabs.lua and the gutter tone
-- an inset's chip and minimap cell.
local termcwd = require("vimado.termcwd")

local M = {}

-- `insets = true`'s list; defaults.lua holds the same one
M.TERMINALS = { "Alacritty", "foot", "org.wezfurlong.wezterm", "XTerm", "st" }
M.KEYS = { terminals = true }
-- the mat, 96-dpi px (palette.px scales it)
M.MAT = 5

-- v: the merged `insets` knob -> nil, or the error naming the key
function M.check(v)
  if v == false or v == true then return nil end
  if type(v) ~= "table" then return "'insets' must be false, true or a table { terminals = { ... } }" end
  for k in pairs(v) do
    if not M.KEYS[k] then return ("unknown key 'insets.%s' (one of: terminals)"):format(tostring(k)) end
  end
  local list = v.terminals
  if list == nil then return nil end
  local bad = type(list) ~= "table"
  if not bad then
    for k, name in pairs(list) do
      if type(k) ~= "number" or type(name) ~= "string" or name == "" then bad = true end
    end
  end
  if bad then return "'insets.terminals' must be a list of class names, e.g. { \"Alacritty\", \"foot\" }" end
end

-- the terminals' classes, lower case: the `terminal` knob's program and the
-- knob's list (true: M.TERMINALS); none while insets are off
function M.terminals(knob, terminal)
  local set = {}
  if knob == false or knob == nil then return set end
  local list = knob == true and M.TERMINALS or knob.terminals or M.TERMINALS
  for _, name in ipairs(list) do set[name:lower()] = true end
  local p = termcwd.program(terminal):lower()
  if p ~= "" then set[p] = true end
  return set
end

-- is c (class, type, transient_for) an inset under cfg (insets, terminal)?
-- A terminal's dialogs and transients are: they are the GUI in it.
function M.is(c, cfg)
  if cfg.insets == false then return false end
  if c.type == "dialog" or c.transient_for then return true end
  local class = type(c.class) == "string" and c.class:lower() or ""
  return not M.terminals(cfg.insets, cfg.terminal)[class]
end

-- does c get the mat? An inset, unless it fills the screen (fullscreen,
-- maximized both ways) or is a scratchpad (#287, a bare dropdown)
function M.mat(c, cfg)
  if c.fullscreen or c.maximized or (c.maximized_horizontal and c.maximized_vertical) then return false end
  if c.vimado_scratch then return false end
  return M.is(c, cfg)
end

-- o: { top, bottom = the bars' px (0: hidden), mat = px (0 or nil: none),
-- edge = { top, left, right, bottom } px outside both (vimado/layer.lua's
-- border and lift; nil: none) } -> per side { bar, mat, edge, size }: the
-- titlebar on that side holds the bar (top and bottom only), the mat beside
-- the app, the edge outermost
function M.sizes(o)
  local mat, edges = o.mat or 0, o.edge or {}
  local out = {}
  for _, side in ipairs({ "top", "bottom", "left", "right" }) do
    local bar, edge = o[side] or 0, edges[side] or 0
    out[side] = { bar = bar, mat = mat, edge = edge, size = bar + mat + edge }
  end
  return out
end

-- do a and b (M.sizes' parts, or nil) give every side the same parts?
function M.same(a, b)
  if not a or not b then return false end
  for _, side in ipairs({ "top", "bottom", "left", "right" }) do
    local x, y = a[side], b[side]
    if x.bar ~= y.bar or x.mat ~= y.mat or x.edge ~= y.edge then return false end
  end
  return true
end

-- the mat's tone: kind dots (screentone) | hatch (135° hairlines), its pitch,
-- dot radius or line width in 96-dpi px, fg / bg as palette.role keys
-- ("accent": the line's ink). manga: ht-15, ht-30 on focus; nahui has no
-- screentone (its halftone-ink is clear), a hatch in fg-4, accent on focus.
function M.tone(skin, focused)
  if skin == "nahui" then
    return { kind = "hatch", pitch = 4, line = 1, fg = focused and "accent" or "fg_4", bg = "surface_1" }
  end
  if focused then return { kind = "dots", pitch = 3, radius = 1, fg = "halftone_ink", bg = "bg" } end
  return { kind = "dots", pitch = 4, radius = 0.75, fg = "halftone_ink", bg = "bg" }
end

-- an inset's bar chip or tab (vimado/bartabs.lua): manga the tone behind the
-- whole chip in the bar's ink, the label on a plate of the chip's own ground;
-- nahui a `band`-px hatched underline in fg-3
function M.chip_tone(skin)
  if skin == "nahui" then return { kind = "hatch", pitch = 3, line = 1, fg = "fg_3", band = 3 } end
  return { kind = "dots", pitch = 3, radius = 0.6, fg = "wibar_fg", plate = true }
end

-- an inset's minimap cell (vimado/piece.lua): the piece's body toned in the
-- cell's ink (the caller's), at `alpha` so its label still reads
function M.cell_tone(skin)
  if skin == "nahui" then return { kind = "hatch", pitch = 3, line = 1, alpha = 0.55 } end
  return { kind = "dots", pitch = 3, radius = 0.6, alpha = 0.55 }
end

-- an inset's border: a hairline (`hair` px), the client's own width `bw` on
-- focus, so the mat reads as the frame and focus still shows
function M.border(bw, focused, hair)
  if focused then return bw end
  return math.min(bw, hair)
end

return M
