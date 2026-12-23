-- vimado/insetmat.lua — the inset mat (#712, ADR 0031; the artifact's Insets
-- card): a GUI client sits in a tone mat drawn in its four titlebars, beside
-- the app (vimado/titlebars.lua places a strip under the head and over the
-- foot), and in a hairline border that takes the client's own width on
-- focus. Which clients and the geometry are vimado/inset.lua's. Runtime.
local config = require("vimado.config")
local palette = require("vimado.palette")
local inset = require("vimado.inset")
local draw = require("vimado.draw")
local ink = require("vimado.ink")

local M = {}

function M.on() return config.insets ~= false end
function M.is(c) return M.on() and inset.is(c, config) end
function M.applies(c) return M.on() and inset.mat(c, config) end
-- the mat's width, device px
function M.size() return palette.px(inset.MAT) end

-- a role key (inset.tone's fg / bg) -> colour; "accent": the line's ink
function M.colour(key)
  if key == "accent" then return ink.current().color end
  return palette.role[key]
end

-- paint t (inset.tone) in the box: the step the chips and cells share
function M.paint(cr, t, x, y, w, h, bg)
  draw.tone(cr, t, M.colour(t.fg), bg ~= false and M.colour(t.bg) or nil, x, y, w, h, palette.metrics.dpi_scale)
end

-- c's mat strip on `side` (top | bottom | left | right): fills what its
-- titlebar gives it, the keyline on the app's edge
function M.strip(c, side)
  local w = draw.canvas{ name = "vimado.insetmat." .. side, screen = c.screen,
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
    paint = function(_, cr, w, h)
      if not (c.valid and M.applies(c)) then return end
      local t = inset.tone(palette.skin, c == client.focus)
      M.paint(cr, t, 0, 0, w, h)
      local lw = palette.dpx(1)
      local r = inset.keyline(side, w, h, M.size(), lw)
      cr:set_source(require("gears").color(palette.skin == "nahui" and palette.role.border_default or palette.role.fg_1))
      cr:rectangle(r[1], r[2], r[3], r[4])
      cr:fill()
    end }
  if require("vimado.compat").somewm then
    c:connect_signal("property::size", function() if c.valid then w:relayout() end end)
  end
  return w
end

-- the border: a hairline, the client's own width on focus; restored when the
-- mat goes (maximized, insets off by class). Never touched while fullscreen:
-- the width the client had before is what it gets back.
function M.border(c)
  if not c.valid or c.fullscreen then return end
  local base = c.vimado_bw0
  -- recorded a tick after manage (setup): awful.rules' border_width lands
  -- after the handlers connected here, the X window's own before it
  if base == nil then return end
  local want = base
  if M.applies(c) then want = inset.border(base, c == client.focus, palette.dpx(1)) end
  if c.border_width ~= want then c.border_width = want end
end

-- the strips repaint on focus and the line's ink; the border follows focus
-- and what decides the mat. update: vimado/init.lua's update_titlebar (sizes).
function M.setup(update)
  if not M.on() then return end
  local function both(c) update(c); M.border(c) end
  client.connect_signal("focus", M.border)
  client.connect_signal("unfocus", M.border)
  for _, sig in ipairs({ "property::fullscreen", "property::maximized", "property::maximized_horizontal",
      "property::maximized_vertical", "property::class", "property::transient_for", "property::type" }) do
    client.connect_signal(sig, both)
  end
  client.connect_signal(require("vimado.compat").signal("manage"), function(c)
    require("gears").timer.delayed_call(function()
      if not c.valid then return end
      c.vimado_bw0 = c.border_width or 0
      M.border(c)
    end)
  end)
end

return M
