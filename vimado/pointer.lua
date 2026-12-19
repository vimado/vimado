-- vimado/pointer.lua — the mouseless pointer mode (#166, after vivid's mouseless.moon):
-- a recursive 3x3 grid (vimado/pointergrid.lua) over the screen holding the
-- pointer, drawn in mode-pointer. u i o / j k l / m , . pick a cell: the grid
-- narrows into it and the pointer moves to its centre. space / Enter click
-- left, r right; Escape puts the pointer back.
-- Runtime module: nothing is built until the mode is entered.
--
-- The grid is one input-passthrough wibox over the screen, shaped to just its
-- strokes and key pills: with no compositor there is no transparency, so the
-- window is only the pixels it draws.
local idiv = require("vimado.luacompat").idiv
local compat = require("vimado.compat")
local grid = require("vimado.pointergrid")
local palette = require("vimado.palette")

local M = {}

local box, state, saved, clicked, geo

local function px(n) return palette.px(n) end

local function min_cell() return px(24) end

-- the strokes and key pills of the current state, in screen-wide box coordinates
local function shape_rects()
  local rects = {}
  for _, r in ipairs(grid.lines(state, px(2), px(1))) do
    rects[#rects + 1] = { x = state.rect.x - geo.x + r.x, y = state.rect.y - geo.y + r.y, w = r.w, h = r.h }
  end
  return rects, grid.cells(state)
end

local PILL_W, PILL_H = 26, 20

local function pill_rect(c)
  local w, h = px(PILL_W), px(PILL_H)
  return { x = c.x - geo.x + idiv(c.w - w, 2), y = c.y - geo.y + idiv(c.h - h, 2), w = w, h = h, key = c.key }
end

local function build()
  local wibox = require("wibox")
  local role = palette.role
  box = wibox{ x = geo.x, y = geo.y, width = geo.width, height = geo.height, visible = false,
    ontop = true, type = "dock", input_passthrough = true, bg = role.mode_pointer }
  local manual = wibox.layout.manual()
  box:set_widget(manual)
  return manual
end

local function redraw(manual)
  local wibox = require("wibox")
  local role = palette.role
  local rects, cells = shape_rects()
  local pills = {}
  manual:reset()
  for _, c in ipairs(cells) do
    local p = pill_rect(c)
    pills[#pills + 1] = p
    manual:add_at(wibox.widget{
      { { text = c.key, [compat.ALIGN] = "center", valign = "center", font = palette.fonts.pill,
          widget = wibox.widget.textbox },
        fg = role.fg_1, widget = wibox.container.background },
      forced_width = p.w, forced_height = p.h, bg = role.surface_4,
      -- 4.3's background container strokes the border only around a shape
      shape = require("gears.shape").rectangle,
      [compat.BORDER_W] = px(1), [compat.BORDER_C] = role.mode_pointer,
      widget = wibox.container.background,
    }, { x = p.x, y = p.y })
  end
  -- the window is the union of the strokes and the pills
  box.shape = function(cr)
    for _, r in ipairs(rects) do cr:rectangle(r.x, r.y, r.w, r.h) end
    for _, r in ipairs(pills) do cr:rectangle(r.x, r.y, r.w, r.h) end
  end
end

local manual_layout

local function show()
  redraw(manual_layout)
  box.visible = true
end

local function hide()
  if box then box.visible = false; box = nil end
  manual_layout = nil
end

local function move(x, y) mouse.coords({ x = x, y = y }, true) end

local function click(button)
  clicked = true
  hide()
  -- the grid is unmapped before the XTEST events: they reach the window below
  root.fake_input("button_press", button)
  root.fake_input("button_release", button)
  -- leave outright: the entry's exit = true would return to normal mode (the
  -- parent), whose grab would keep a launcher_cmd (rofi) from grabbing the keyboard
  require("vimado.modes").exit()
end

-- Enter the mode: remember the pointer, cover the screen it is on.
function M.on_enter()
  saved = mouse.coords()
  clicked = false
  geo = mouse.screen.geometry
  state = grid.start({ x = geo.x, y = geo.y, w = geo.width, h = geo.height })
  manual_layout = build()
  show()
end

-- Leave the mode: Escape puts the pointer back; a click keeps it.
function M.on_exit()
  hide()
  if not clicked and saved then move(saved.x, saved.y) end
  saved, state = nil, nil
end

local function pick(key)
  if not state or not box then return end
  local x, y
  state, x, y = grid.narrow(state, key, min_cell())
  move(x, y)
  show()
end

function M.keytable()
  -- from a once-run (mod+w p) it stays until the click: picking cells takes keys
  local kt = { label = "pointer", after = "insert" }
  for _, row in ipairs(grid.ROWS) do
    for _, key in ipairs(row) do kt[key] = { function() pick(key) end, label = "cell " .. key } end
  end
  kt.comma, kt.period = kt[","], kt["."]
  -- vimado/modal names space "space", by keysym or by character
  kt.space = { function() click(1) end, label = "click", exit = true }
  kt.Return = { function() click(1) end, label = "click", exit = true }
  kt.r = { function() click(3) end, label = "right click", exit = true }
  -- docs/KEYBINDINGS.md's rows (bin/gen-keys.lua, #272)
  for _, row in ipairs(grid.ROWS) do
    for _, key in ipairs(row) do kt[key].row = "`u` `i` `o` / `j` `k` `l` / `m` `,` `.`" end
  end
  kt.u.doc = "pick a cell (top / middle / bottom row)"
  kt.space.row, kt.Return.row = "`space` / `enter`", "`space` / `enter`"
  kt.space.doc = "left-click there, then leave every mode"
  kt.r.doc = "right-click there, then leave every mode"
  return kt
end

function M.register(modes)
  modes.register("pointer", M.keytable(), { on_enter = M.on_enter, on_exit = M.on_exit, parent = "normal" })
end

return M
