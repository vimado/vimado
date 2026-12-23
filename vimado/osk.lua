-- vimado/osk.lua — the on-screen keyboard's model (#463, ADR 0026). Pure: the
-- widget (vimado/oskbar.lua, #464) draws `rows`' keys at `geometry`'s rects and
-- sends the `ops` a tap returns through compat.fake_key (root.fake_input).
--
-- A key has a kind:
--   char    a keysym the active xkb group may lack (sym; `optional`: the key is
--           left out of the row then, else it is shown disabled)
--   named   a layout-independent key (Tab, BackSpace, arrows; evdev keycodes)
--   mod     a sticky modifier (id): tap = latched (the next key), tap again =
--           locked (held down), tap again = off
--   layer   swaps the character rows (base <-> `to`)
--   action  a vimado call, not a key (`action`), run by the widget: the vimado row
--   spacer  empty room in a row (not hit)
--
-- The state is a table `new` makes and every function returns anew:
-- { layer, mods = { [id] = "latched" | "locked" }, index, group_name }.
-- A tap returns state, ops, repeat_ops: ops are { "down", keycode } /
-- { "up", keycode } / { "action", name }; repeat_ops (nil for keys that do not
-- repeat) is what a held key sends every tick after REPEAT.delay.
--
-- The keymap is xkbmap.parse's { [keycode] = { [group] = { level keysyms } } }
-- (digitrow.lua's source on somewm; the X11 side builds the same shape).
-- Only levels 0 and 1 (plain, Shift) are typed: a keysym the group lacks is
-- never typed and the keymap is never rewritten to reach it.
local luacompat = require("vimado.luacompat")
local density = require("vimado.density")
local xkb = require("vimado.xkb")
local xkbmap = require("vimado.xkbmap")

local K = {}

---- keys --------------------------------------------------------------------

-- X keycodes of the keys that do not depend on the layout (evdev: kernel + 8)
K.KEYCODES = {
  Escape = 9, BackSpace = 22, Tab = 23, Return = 36, Control_L = 37, Shift_L = 50,
  Alt_L = 64, space = 65, Super_L = 133, Home = 110, Up = 111, Prior = 112,
  Left = 113, Right = 114, End = 115, Down = 116, Next = 117, Insert = 118, Delete = 119,
}

K.MODS = { "shift", "ctrl", "alt", "super" } -- the order they go down in
local MOD_SYM = { shift = "Shift_L", ctrl = "Control_L", alt = "Alt_L", super = "Super_L" }

-- hold to repeat: the delay before the first repeat (ms) and the rate (keys/s)
K.REPEAT = { delay = 400, rate = 25 }

function K.repeat_interval() return math.floor(1000 / K.REPEAT.rate + 0.5) end

local function ch(sym, u, extra)
  local k = { kind = "char", sym = sym, u = u or 1 }
  for f, v in pairs(extra or {}) do k[f] = v end
  return k
end
local function named(sym, label, u, extra)
  local k = { kind = "named", sym = sym, label = label, u = u or 1 }
  for f, v in pairs(extra or {}) do k[f] = v end
  return k
end
local function mod(id, label, u, nahui) return { kind = "mod", id = id, label = label, nahui = nahui, u = u or 1 } end
local function action(name, label, nahui, u, extra)
  local k = { kind = "action", action = name, label = label, nahui = nahui or label, u = u or 1 }
  for f, v in pairs(extra or {}) do k[f] = v end
  return k
end
local function spacer(u) return { kind = "spacer", u = u } end

local function chars(list)
  local out = {}
  for sym in list:gmatch("%S+") do out[#out + 1] = ch(sym) end
  return out
end
local function row(...)
  local out = {}
  for _, part in ipairs({ ... }) do
    if part.kind then out[#out + 1] = part else for _, k in ipairs(part) do out[#out + 1] = k end end
  end
  return out
end

-- the vimado row (always shown, ADR 0026): mod, esc, the modal layer, the palette,
-- the launcher; at the right the keyboard layout and hide. Labels: manga's, and
-- nahui's where they differ (`nahui`).
K.vimado = row(
  mod("super", "mod", 1.5, "Mod"), named("Escape", "esc", 1.5, { nahui = "Esc", ["repeat"] = false }),
  action("normal", "normal", "Normal", 2, { mode = "normal" }),
  action("palette", "palette", "Palette", 2), action("launch", "apps", "Apps", 2),
  spacer(1), action("group", "", nil, 1.5), action("hide", "▾", nil, 1))

-- the terminal layout (*decided*, #462): the character rows under the vimado row
K.layers = {
  base = {
    row(chars("1 2 3 4 5 6 7 8 9 0"), named("BackSpace", "⌫", 1.5)),
    row(named("Tab", "⇥", 1.5), chars("q w e r t y u i o p")),
    row(chars("a s d f g h j k l"), ch("ntilde", 1, { optional = true }), named("Return", "⏎", 2)),
    row(mod("shift", "⇧", 1.5), chars("z x c v b n m comma period slash")),
  },
  symbols = {
    row(chars("exclam at numbersign dollar percent asciicircum ampersand asterisk parenleft parenright"),
      named("BackSpace", "⌫", 1.5)),
    row(named("Tab", "⇥", 1.5),
      chars("grave asciitilde bar backslash braceleft braceright bracketleft bracketright less greater")),
    row(chars("minus underscore plus equal quotedbl apostrophe colon semicolon question"),
      named("Return", "⏎", 2)),
    row(named("Home", "home", 2), named("End", "end", 2), named("Prior", "pgup", 2),
      named("Next", "pgdn", 2), named("Delete", "del", 2)),
  },
}

-- the bottom row, shared by the layers: `?123` is `abc` in the symbols layer
K.bottom = row(
  { kind = "layer", to = "symbols", label = "?123", back = "abc", u = 1.5 },
  mod("ctrl", "ctrl", 1.5), mod("alt", "alt", 1.5), named("space", "", 4),
  named("Left", "←"), named("Down", "↓"), named("Up", "↑"), named("Right", "→"))

---- the keymap --------------------------------------------------------------

-- keysym -> { code, level } over levels 0 and 1 of `group` (0-based), the
-- lowest keycode first and a plain keysym before a shifted one; and
-- codes[code] = { level 0 keysym, level 1 keysym }
local function build_index(map, group)
  local index, codes, list = {}, {}, {}
  for code in pairs(map or {}) do list[#list + 1] = code end
  table.sort(list)
  local function sym(lv, i) local s = lv and lv[i]; return s ~= nil and s ~= "NoSymbol" and s or nil end
  for _, code in ipairs(list) do
    local lv = xkbmap.group_levels(map, code, group)
    codes[code] = { sym(lv, 1), sym(lv, 2) }
  end
  for level = 0, 1 do
    for _, code in ipairs(list) do
      local s = codes[code][level + 1]
      if s and not index[s] then index[s] = { code = code, level = level } end
    end
  end
  return { sym = index, code = codes }
end

-- a fresh state: base layer, nothing held, the keymap of `group`
function K.new(map, group, group_name)
  return { layer = "base", mods = {}, index = build_index(map, group or 0), group_name = group_name }
end

-- the same state on another group or keymap (xkb::group_changed, map_changed);
-- latches and the layer stay. `names` is awesome.xkb_get_group_names()'s string
-- when given, for the layout key's label.
function K.follow(state, map, group, names)
  local out = {}
  for f, v in pairs(state) do out[f] = v end
  out.index = build_index(map, group or 0)
  if names then out.group_name = xkb.groups(names)[(group or 0) + 1] end
  return out
end

---- what the keys show ------------------------------------------------------

-- keysym names that are not their own character; a single character is
local CHARS = {
  space = " ", exclam = "!", quotedbl = '"', numbersign = "#", dollar = "$", percent = "%",
  ampersand = "&", apostrophe = "'", parenleft = "(", parenright = ")", asterisk = "*",
  plus = "+", comma = ",", minus = "-", period = ".", slash = "/", colon = ":",
  semicolon = ";", less = "<", equal = "=", greater = ">", question = "?", at = "@",
  bracketleft = "[", backslash = "\\", bracketright = "]", asciicircum = "^",
  underscore = "_", grave = "`", braceleft = "{", bar = "|", braceright = "}",
  asciitilde = "~", ntilde = "ñ", Ntilde = "Ñ", ccedilla = "ç", Ccedilla = "Ç",
}

-- the character a keysym name types: `char(name)` (the runtime's keymap lookup)
-- first, then the table, "U20AC" forms, one-character names
function K.glyph(name, char)
  if not name then return nil end
  local c = char and char(name)
  if c and c ~= "" then return c end
  if CHARS[name] then return CHARS[name] end
  local hex = name:match("^U(%x+)$")
  if hex then
    local ok, s = pcall(luacompat.utf8.char, tonumber(hex, 16))
    if ok then return s end
  end
  return name
end

local function shifted(state) return state.layer == "base" and state.mods.shift ~= nil end

-- the keysym a char key types now and its keycode: the shift level of its key
-- while Shift is latched or locked on the base layer
local function target(state, key)
  local e = state.index.sym[key.sym]
  if not e then return nil end
  if shifted(state) then
    local up = e.level == 0 and state.index.code[e.code][2]
    return up and { sym = up, code = e.code, level = 1 } or nil
  end
  return { sym = key.sym, code = e.code, level = e.level }
end

-- the keys of the character rows now: the layer's four rows and the bottom row;
-- an optional key the group lacks is dropped
function K.char_rows(state)
  local out = {}
  for _, r in ipairs(K.layers[state.layer]) do out[#out + 1] = r end
  out[#out + 1] = K.bottom
  for i, r in ipairs(out) do
    local keep = {}
    for _, k in ipairs(r) do
      if not (k.optional and not state.index.sym[k.sym]) then keep[#keep + 1] = k end
    end
    out[i] = keep
  end
  return out
end

-- every row: the vimado row first
function K.rows(state)
  local out = { K.vimado }
  for _, r in ipairs(K.char_rows(state)) do out[#out + 1] = r end
  return out
end

-- what to draw for `key`: { kind, label, enabled, state = "latched" | "locked" |
-- nil, mode }. `skin` picks the nahui labels; `char` is glyph's lookup.
function K.view(state, key, skin, char)
  local v = { kind = key.kind, enabled = true }
  local label = key.label
  if skin == "nahui" and key.nahui then label = key.nahui end
  if key.kind == "char" then
    local t = target(state, key)
    v.enabled = t ~= nil
    label = K.glyph(t and t.sym or key.sym, char)
  elseif key.kind == "mod" then
    v.state = state.mods[key.id]
  elseif key.kind == "layer" then
    label = state.layer == key.to and key.back or key.label
  elseif key.kind == "action" then
    v.mode = key.mode
    if key.action == "group" then label = state.group_name or "" end
  elseif key.kind == "spacer" then
    v.enabled = false
  end
  v.label = label or ""
  return v
end

---- taps --------------------------------------------------------------------

local function copy(state)
  local out = {}
  for f, v in pairs(state) do out[f] = v end
  out.mods = {}
  for id, s in pairs(state.mods) do out.mods[id] = s end
  return out
end

local function code_of(id) return K.KEYCODES[MOD_SYM[id]] end

-- a key press and release between the latched modifiers' (and `wrap`'s) down / up
local function wrapped(state, code, wrap)
  local ops, downs = {}, {}
  for _, id in ipairs(K.MODS) do
    if state.mods[id] == "latched" then downs[#downs + 1] = code_of(id) end
  end
  if wrap then downs[#downs + 1] = K.KEYCODES.Shift_L end
  for _, c in ipairs(downs) do ops[#ops + 1] = { "down", c } end
  ops[#ops + 1] = { "down", code }
  ops[#ops + 1] = { "up", code }
  for i = #downs, 1, -1 do ops[#ops + 1] = { "up", downs[i] } end
  return ops
end

local function drop_latches(state)
  for id, s in pairs(state.mods) do if s == "latched" then state.mods[id] = nil end end
end

-- releases of the locked modifiers (`only`: just that id), and clears them
local function unlock(state, only)
  local ops = {}
  for _, id in ipairs(K.MODS) do
    if state.mods[id] == "locked" and (not only or only == id) then
      ops[#ops + 1] = { "up", code_of(id) }
    end
    if not only or only == id then state.mods[id] = nil end
  end
  return ops
end

-- hide / reset: nothing stays held
function K.reset(state)
  local out = copy(state)
  out.layer = "base"
  return out, unlock(out)
end

-- a tap on `key`: state, ops, repeat_ops
function K.tap(state, key)
  local out = copy(state)
  local kind = key.kind
  if kind == "mod" then
    local s = out.mods[key.id]
    if s == nil then
      out.mods[key.id] = "latched"
      return out, {}
    elseif s == "latched" then
      out.mods[key.id] = "locked"
      return out, { { "down", code_of(key.id) } }
    end
    return out, unlock(out, key.id)
  elseif kind == "layer" then
    out.layer = out.layer == key.to and "base" or key.to
    -- Shift would turn the symbols layer's plain keys into others
    return out, unlock(out, "shift") , nil
  elseif kind == "action" then
    if key.action == "hide" then
      local o, ops = K.reset(out)
      ops[#ops + 1] = { "action", "hide" }
      return o, ops
    end
    drop_latches(out)
    return out, { { "action", key.action } }
  elseif kind == "named" or kind == "char" then
    local code, wrap
    if kind == "named" then
      code = K.KEYCODES[key.sym]
    else
      local t = target(state, key)
      if not t then return out, {} end
      code = t.code
      wrap = t.level == 1 and not shifted(state)
    end
    if not code then return out, {} end
    drop_latches(out)
    local ops = wrapped(state, code, wrap)
    return out, ops, key["repeat"] ~= false and ops or nil
  end
  return out, {}
end


---- geometry ----------------------------------------------------------------

-- design spec (card, ADR 0026), 96-dpi px per density: gap between keys,
-- padding round the strip, label size and the named keys' / vimado row's
K.metrics = {
  normal = { gap = 3, pad = 4, label = 11, small = 9 },
  touch  = { gap = 4, pad = 8, label = 15, small = 12 },
  tv     = { gap = 6, pad = 10, label = 20, small = 15 },
}

-- the strip's boxes. opts = { width (px), density = "normal"|"touch"|"tv",
-- scale = px scale (palette.px's chrome_scale, default 1) }. Returns
-- { width, height, key, gap, pad, rows = { { y, h } }, rects = { { key, row, x, y, w, h } } }:
-- a key's side is hit_min, a row stretches to the width with the key side as the
-- minimum (a row too narrow overflows), a key is `u` sides wide.
function K.geometry(rows, opts)
  local dname = opts.density or "normal"
  local m, d = K.metrics[dname], density.modes[dname]
  if not m then error(("vimado.osk: unknown density %q"):format(tostring(dname)), 2) end
  local scale = opts.scale or 1
  local function px(n) return density.px(n, scale) end
  local side, gap, pad = px(d.hit_min), px(m.gap), px(m.pad)
  local width = opts.width
  local avail = width - 2 * pad
  local out = { width = width, key = side, gap = gap, pad = pad, rows = {}, rects = {} }
  for r, keys in ipairs(rows) do
    local y = pad + (r - 1) * (side + gap)
    out.rows[r] = { y = y, h = side }
    local units = 0
    for _, k in ipairs(keys) do units = units + k.u end
    local unit = math.max(side, (avail - (#keys - 1) * gap) / units)
    local fx = pad
    for _, k in ipairs(keys) do
      local x0, x1 = math.floor(fx + 0.5), math.floor(fx + k.u * unit + 0.5)
      out.rects[#out.rects + 1] = { key = k, row = r, x = x0, y = y, w = x1 - x0, h = side }
      fx = fx + k.u * unit + gap
    end
  end
  out.height = 2 * pad + #rows * side + (#rows - 1) * gap
  return out
end

---- the look ------------------------------------------------------------------

-- the Keyboard card's colours per skin (tokens; vimado/oskbar.lua paints them):
-- strip, its top edge (`edge` px: nahui a 1px border, manga a 2px ink rule),
-- the vimado row's rule, the caps (nahui surface-2 with a border-default frame;
-- manga paper, an ink frame and the 1px hard shadow-press) and the states.
function K.look(skin, role)
  local manga = skin == "manga"
  return {
    strip = role.surface_1, edge_color = manga and role.fg_1 or role.border_default, edge = manga and 2 or 1,
    rule = manga and role.fg_1 or role.border_subtle,
    cap = manga and role.bg or role.surface_2, frame = manga and role.fg_1 or role.border_default,
    shadow = manga and role.fg_1 or nil, radius = manga and 0 or 4,
    fg = role.fg_1, name_fg = role.fg_2,
    press_bg = manga and role.fg_1 or role.accent_soft, press_fg = manga and role.bg or role.fg_1,
    press_frame = manga and role.fg_1 or role.border_default,
    accent = role.accent, accent_fg = role.accent_fg, mode = role.mode_normal,
  }
end

-- one key's paint from `look`, the key, its `view` (K.view) and whether a
-- finger holds it: { bg, fg, frame, bottom (the 2px bottom edge's colour),
-- shadow, under (the vimado row's 2px underline), small (the named keys' / vimado
-- row's size) }. The vimado row's keys are flat: no cap, no frame, only the
-- states' fills; its normal-mode key underlined in the mode's ink, the layout
-- cell in fg-1. One state at a time: pressed, then locked, then latched.
function K.paint(look, key, view, pressed, vimado_row)
  local small = vimado_row or view.kind ~= "char"
  local out = { fg = small and look.name_fg or look.fg, small = small }
  if not vimado_row then
    out.bg, out.frame, out.bottom, out.shadow = look.cap, look.frame, look.frame, look.shadow
  end
  if vimado_row and view.mode then out.under, out.fg = look.mode, look.fg end
  if vimado_row and key.action == "group" then out.fg = look.fg end
  if pressed then
    out.bg, out.fg, out.shadow = look.press_bg, look.press_fg, nil
    if not vimado_row then out.frame, out.bottom = look.press_frame, look.press_frame end
  elseif view.state == "locked" then
    out.bg, out.fg, out.shadow = look.accent, look.accent_fg, nil
    if not vimado_row then out.frame, out.bottom = look.accent, look.accent end
  elseif view.state == "latched" then
    if vimado_row then out.under, out.fg = look.accent, look.fg else out.bottom = look.accent end
  end
  if not view.enabled and view.kind ~= "spacer" then out.fg = look.name_fg end
  return out
end

-- the `osk` knob (#464, ADR 0026): { enabled, layout, cmd }. `cmd` (an
-- external keyboard, #466) is checked there; set, vimado draws nothing.
K.LAYOUTS = { terminal = true }
function K.check(over, cfg)
  local known = { enabled = true, layout = true, cmd = true }
  local names = {}
  if (over ~= nil and type(over) ~= "table") or type(cfg) ~= "table" then
    return "'osk' must be a table, like { enabled = true }"
  end
  for k in pairs(over or {}) do names[#names + 1] = tostring(k) end
  table.sort(names)
  for _, k in ipairs(names) do
    if not known[k] then return ("unknown key 'osk.%s' (one of: cmd, enabled, layout)"):format(k) end
  end
  if type(cfg.enabled) ~= "boolean" then return "'osk.enabled' must be a boolean" end
  if not K.LAYOUTS[cfg.layout] then return "'osk.layout' must be one of: terminal" end
end

-- the key under (x, y), or nil: the strip is hit as one, the gaps and padding
-- going to the nearest key, so a finger between two caps still lands. Spacers
-- are not keys. Returns the rect.
function K.hit(geo, x, y)
  if x < 0 or y < 0 or x >= geo.width or y >= geo.height then return nil end
  local row = #geo.rows
  for r, band in ipairs(geo.rows) do
    if y < band.y + band.h + geo.gap / 2 then row = r break end
  end
  local best, bx
  for _, rect in ipairs(geo.rects) do
    if rect.row == row and rect.key.kind ~= "spacer" then
      local dx = x < rect.x and rect.x - x or (x >= rect.x + rect.w and x - (rect.x + rect.w - 1) or 0)
      if not bx or dx < bx then best, bx = rect, dx end
    end
  end
  return best
end

return K
