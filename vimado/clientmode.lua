-- vimado/clientmode.lua — client mode (#161, ADR 0012, after vivid's
-- modes/client.moon): z in normal mode (ADR 0016), mod+z from insert;
-- Escape returns there. A keytable on vimado/modes.lua acting on the focused
-- client; every action about one client lives here:
--
--   h j k l   move a floating client (tiled: nothing; swaps are <C-w>HJKL)
--   H J K L   resize it (H narrower, L wider, K shorter, J taller); a tiled
--             client changes the master width (H / L) or its share of the
--             column (K / J; only the tile layouts have columns, #753)
--   f o       toggle floating, raise (maximize is <C-w>o)
--   m n z     toggle mark, minimize, freeze or thaw (#169)
--   {n}       a count multiplies the step
-- and the rest of vivid's (#218):
--   g1-g9     place the client on a 3x3 grid of the workarea (top-left ...
--             bottom-right); under g so digits stay counts
--   \ |       toggle maximized horizontal / vertical
--   y t b s   toggle fullscreen, ontop, below, sticky
-- From mod+z (a once-run) it stays until 1.5 s pass without a key, so a
-- move or resize can repeat; then back to insert.
--   - =       opacity down / up (needs a compositor: picom)
--   ,         toggle the titlebar (until the client floats or tiles again)
--   r         re-apply the rules
--   i         info toast: class, title, state
--   p h/j/k/l dock to the left / bottom / top / right screen edge (#646); p p undocks
-- Not ported: p pinned (p docks), / hide on hover (vivid's own properties), ` shapes
-- (the skin owns them), g focusable (a client that can't take focus can't be
-- toggled back from here and leaves the document), d kill (<C-w>c: no
-- destructive single key, ADR 0012).
--
-- The keytable builder is pure and takes the effects (the spec feeds it a
-- recorder); awful is required inside functions only.
local M = {}
local T = require("vimado.skin").t

M.STEP = 20  -- px at 96 dpi, scaled with palette.px
M.MIN = 60   -- px: the smallest a resize makes a floating client
M.WFACT = 0.05  -- a tiled J / K step, like <C-w>> and its master width

M.OPACITY = 0.1  -- an opacity step; it never goes below one step

-- the state the info toast lists, in order
M.INFO_PROPS = { "floating", "maximized", "maximized_horizontal", "maximized_vertical",
  "fullscreen", "ontop", "below", "sticky", "opacity" }

-- c (a client, or any table with its fields) -> the info toast's text
function M.info_text(c)
  local lines = { ("%s: %s"):format(tostring(c.class or "?"), tostring(c.name or "")) }
  for _, p in ipairs(M.INFO_PROPS) do lines[#lines + 1] = p .. ": " .. tostring(c[p]) end
  return table.concat(lines, "\n")
end

M.AFTER_TIMEOUT = 1.5  -- s: a once-run's idle time before insert

-- fx: move(dir, n), resize(dir, n), dock(edge), undock(), float(), raise(), place(n), toggle(prop),
-- fullscreen(), mark(), minimize(), freeze(), opacity(sign), titlebar(), rules(), info()
function M.keytable(fx)
  local function times(ctx) return ctx.count or 1 end
  local kt = { label = "client", after = "insert", after_timeout = M.AFTER_TIMEOUT }
  for key, dir in pairs({ h = "left", j = "down", k = "up", l = "right" }) do
    kt[key] = { function(ctx) fx.move(dir, times(ctx)) end, label = "move " .. dir }
  end
  for key, dir in pairs({ H = "left", J = "down", K = "up", L = "right" }) do
    kt[key] = { function(ctx) fx.resize(dir, times(ctx)) end, label = "resize " .. dir }
  end
  kt.f = { function() fx.float() end, label = "toggle floating" }
  kt.m = { function() fx.mark() end, label = "toggle mark" }
  kt.n = { function() fx.minimize() end, label = "minimize" }
  kt.z = { function() fx.freeze() end, label = "freeze or thaw client" }
  kt.o = { function() fx.raise() end, label = "raise" }
  local function toggle(prop, label) return { function() fx.toggle(prop) end, label = label } end
  kt["\\"] = toggle("maximized_horizontal", "maximize horizontally")
  kt["|"] = toggle("maximized_vertical", "maximize vertically")
  kt.t = toggle("ontop", "keep on top")
  kt.b = toggle("below", "keep below")
  kt.s = toggle("sticky", "sticky")
  kt.y = { function() fx.fullscreen() end, label = "fullscreen" }
  kt["-"] = { function() fx.opacity(-1) end, label = "more transparent" }
  kt["="] = { function() fx.opacity(1) end, label = "more opaque" }
  kt[","] = { function() fx.titlebar() end, label = "toggle titlebar" }
  kt.r = { function() fx.rules() end, label = "re-apply rules" }
  kt.i = { function() fx.info() end, label = "client info" }
  -- z p + h j k l docks to that edge of the screen (#646, ADR 0028); the same edge or p again undocks
  kt.p = { label = "dock" }
  for key, edge in pairs({ h = "left", j = "bottom", k = "top", l = "right" }) do
    kt.p[key] = { function() fx.dock(edge) end, label = "dock " .. edge }
  end
  kt.p.p = { function() fx.undock() end, label = "undock" }
  local CELLS = { "top left", "top", "top right", "left", "centre", "right", "bottom left", "bottom", "bottom right" }
  kt.g = { label = "place" }
  for n = 1, 9 do
    kt.g[tostring(n)] = { function() fx.place(n) end, label = CELLS[n] }
  end
  -- docs/KEYBINDINGS.md's rows (bin/gen-keys.lua, #272): the first key holds the doc
  local ROWS = {
    { "`h` `j` `k` `l`", "move a floating client left / down / up / right (tiled, maximized or fullscreen: nothing)",
      "h", "j", "k", "l" },
    { "`H` / `L`", "floating: narrower / wider (60 px minimum); tiled: master width −/+ 5 %; scroll: column width (a vertical strip's row height), next preset", "H", "L" },
    { "`K` / `J`", "floating: shorter / taller; tiled (tile layouts): the client's share of its column −/+ 5 %, never under 5 %; vertical scroll: row height, next preset", "K", "J" },
    { "`f` / `o`", "toggle floating / raise (maximize is `^W o`)", "f", "o" },
    { "`m` / `n`", "toggle the mark (the visual-mode selection; the flag survives a restart, #806) / minimize", "m", "n" },
    { "`z`", "freeze / thaw the client's process (SIGSTOP/SIGCONT; every client of that pid together; dashed "
      .. "border + `frozen` in the titlebar; thawed when its last window goes and on awesome exit/restart)", "z" },
    { "`\\` / `|`", "toggle maximized horizontally / vertically", "\\", "|" },
    { "`y` / `t` / `b` / `s`", "toggle fullscreen / keep on top / keep below / sticky (unpinning places it as `^W U`)", "y", "t", "b", "s" },
    { "`-` / `=`", "opacity −/+ 10 % (needs a compositor, picom)", "-", "=" },
    { "`,`", "toggle the titlebar (shown or hidden again when the client floats or tiles)", "," },
    { "`r` / `i`", "re-apply the rules / toast the client's class, title and state", "r", "i" },
  }
  for _, r in ipairs(ROWS) do
    kt[r[3]].doc = r[2]
    for i = 3, #r do kt[r[i]].row = r[1] end
  end
  kt.p.row = "`p` `h` `j` `k` `l`"
  kt.p.doc = "dock the client to the left / bottom / top / right screen edge: it floats, the layout tiles the "
    .. "rest (`dock.size`, 1/3, for a tiled client; a floating one keeps its size); the same key or `pp` "
    .. "undocks. `H` `L` / `K` `J` resize it at its edge; `h` `j` `k` `l` and `g1`…`g9` leave a dock be"
  kt.g.row = "`g1` … `g9`"
  kt.g.doc = "place on a 3x3 grid of the workarea, top left … bottom right, keeping the size (a tiled client "
    .. "floats first)"
  return kt
end

-- a client that can be placed freely: floating, or any client in the floating layout
local function free(awful, c)
  return c.floating or awful.layout.getname(awful.layout.get(c.screen)) == "floating"
end

-- cmd: vimado/modes/cmd (float, fullscreen, mark, minimize, freeze, mwfact)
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
      if require("vimado.docker").of(c) then return end  -- a dock stays at its edge (undock: z p p)
      local step = require("vimado.palette").px(M.STEP)
      apply(awful, c, require("vimado.clientgeom").move(c:geometry(), dir, n, step))
    end),
    resize = with_client(function(c, dir, n)
      local awful = require("awful")
      if c.maximized or c.fullscreen then return end
      local palette = require("vimado.palette")
      if require("vimado.docker").resize(c, dir, n, palette.px(M.STEP), palette.px(M.MIN)) then return end
      if free(awful, c) then
        apply(awful, c, require("vimado.clientgeom").resize(c:geometry(), dir, n,
          palette.px(M.STEP), palette.px(M.MIN)))
      elseif dir == "left" or dir == "right" then
        -- the scroll layout's columns step through preset widths (#609)
        if require("vimado.layouts.scroll").active(c.screen) then
          for _ = 1, n do cmd.scroll_width(dir == "right" and 1 or -1) end
          return
        end
        cmd.mwfact(dir == "right" and n or -n)
      elseif require("vimado.layouts.scroll").active(c.screen) and require("vimado.layouts.scroll").vertical(c.screen) then
        -- a vertical strip's rows step through the same presets (#630)
        for _ = 1, n do cmd.scroll_width(dir == "down" and 1 or -1) end
      else
        -- not awful.client.incwfact: it raises on a column tile has not seeded
        -- yet and on every layout without columns (#753)
        local geom = require("vimado.clientgeom")
        local t = c.screen.selected_tag
        if not t or not geom.COLUMN_LAYOUTS[awful.layout.getname(t.layout)] then return end
        local w = awful.client.idx(c)
        if not w then return end
        local num = w.num
        if w.col == 0 then num = math.min(num, #awful.client.tiled(c.screen)) end  -- tile caps nmaster too
        local data = t.windowfact or {}
        local col = geom.wfact(data[w.col] or {}, w.idx, num,
          (dir == "down" and 1 or -1) * M.WFACT * n, M.WFACT)
        if not col then return end
        data[w.col] = col
        t.windowfact = data
        t:emit_signal("property::windowfact")  -- the same table: the setter alone stays quiet
      end
    end),
    dock = with_client(function(c, edge) require("vimado.docker").toggle(c, edge) end),
    undock = with_client(function(c) require("vimado.docker").undock(c) end),
    float = function() cmd.float() end,
    mark = function() cmd.mark() end,
    minimize = function() cmd.minimize() end,
    freeze = function() cmd.freeze() end,
    raise = with_client(function(c) c:raise() end),
    -- a tiled client floats first (like MCP move_window): the layout would take it back
    place = with_client(function(c, n)
      local awful = require("awful")
      if c.maximized or c.fullscreen or require("vimado.docker").of(c) then return end
      if not free(awful, c) then c.floating = true end
      c:geometry(require("vimado.clientgeom").place(c:geometry(), c.screen.workarea, n, c.border_width))
    end),
    -- sticky goes through cmd.sticky: an unpin places the client (#737)
    toggle = with_client(function(c, prop)
      if prop == "sticky" then return cmd.sticky(c) end
      c[prop] = not c[prop]
    end),
    fullscreen = function() cmd.fullscreen() end,
    opacity = with_client(function(c, sign)
      c.opacity = math.max(M.OPACITY, math.min(1, (c.opacity or 1) + sign * M.OPACITY))
    end),
    -- init.lua's update_titlebar shows / hides them again on a floating change
    titlebar = with_client(function(c)
      local awful = require("awful")
      local config = require("vimado.config")
      local sides = require("vimado.clientbar").positions(config.titlebar.foot, config.zen.titlebar)
      for _, pos in ipairs(sides) do awful.titlebar.toggle(c, pos) end
      c:emit_signal("vimado::titlebar")
    end),
    rules = with_client(function(c) require("awful").rules.apply(c) end),
    info = with_client(function(c)
      -- titles are the program's text: escape them for naughty's markup
      local text = require("gears").string.xml_escape(M.info_text(c))
      require("naughty").notify({ title = T("t_client"), text = text, screen = c.screen })
    end),
  }
end

function M.register(modes, cmd)
  modes.register("client", M.keytable(M.effects(cmd)), { parent = "normal" })
end

return M
