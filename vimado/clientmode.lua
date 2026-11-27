-- vimado/clientmode.lua — client mode (#161, ADR 0012, after vivid's
-- modes/client.moon): <C-w>m in normal mode; Escape returns there. A keytable
-- on vimado/modes.lua acting on the focused client:
--
--   h j k l   move a floating client (tiled: nothing; swaps are <C-w>HJKL)
--   H J K L   resize it (H narrower, L wider, K shorter, J taller); a tiled
--             client changes the master width (H / L) or its share of the
--             column (K / J)
--   f m o     toggle floating / maximize, raise
--   {n}       a count multiplies the step
--
-- The keytable builder is pure and takes the effects (the spec feeds it a
-- recorder); awful is required inside functions only.
local M = {}

M.STEP = 20  -- px at 96 dpi, scaled with palette.px
M.MIN = 60   -- px: the smallest a resize makes a floating client
M.WFACT = 0.05  -- a tiled J / K step, like <C-w>> and its master width

-- fx: move(dir, n), resize(dir, n), float(), maximize(), raise()
function M.keytable(fx)
  local function times(ctx) return ctx.count or 1 end
  local kt = { label = "client" }
  for key, dir in pairs({ h = "left", j = "down", k = "up", l = "right" }) do
    kt[key] = { function(ctx) fx.move(dir, times(ctx)) end, label = "move " .. dir }
  end
  for key, dir in pairs({ H = "left", J = "down", K = "up", L = "right" }) do
    kt[key] = { function(ctx) fx.resize(dir, times(ctx)) end, label = "resize " .. dir }
  end
  kt.f = { function() fx.float() end, label = "toggle floating" }
  kt.m = { function() fx.maximize() end, label = "maximize" }
  kt.o = { function() fx.raise() end, label = "raise" }
  return kt
end

-- a client that can be placed freely: floating, or any client in the floating layout
local function free(awful, c)
  return c.floating or awful.layout.getname(awful.layout.get(c.screen)) == "floating"
end

-- cmd: vimado/modes/cmd (float, maximize, mwfact)
function M.effects(cmd)
  local function with_client(fn)
    return function(...)
      local c = client.focus
      if c then fn(c, ...) end
    end
  end
  local function apply(awful, c, geo)
    c:geometry(geo)
    awful.placement.no_offscreen(c)
  end
  return {
    move = with_client(function(c, dir, n)
      local awful = require("awful")
      if not free(awful, c) or c.maximized or c.fullscreen then return end
      local step = require("vimado.palette").px(M.STEP)
      apply(awful, c, require("vimado.clientgeom").move(c:geometry(), dir, n, step))
    end),
    resize = with_client(function(c, dir, n)
      local awful = require("awful")
      if c.maximized or c.fullscreen then return end
      if free(awful, c) then
        local palette = require("vimado.palette")
        apply(awful, c, require("vimado.clientgeom").resize(c:geometry(), dir, n,
          palette.px(M.STEP), palette.px(M.MIN)))
      elseif dir == "left" or dir == "right" then
        cmd.mwfact(dir == "right" and n or -n)
      else
        awful.client.incwfact((dir == "down" and 1 or -1) * M.WFACT * n, c)
      end
    end),
    float = function() cmd.float() end,
    maximize = function() cmd.maximize() end,
    raise = with_client(function(c) c:raise() end),
  }
end

function M.register(modes, cmd)
  modes.register("client", M.keytable(M.effects(cmd)), { parent = "normal" })
end

return M
