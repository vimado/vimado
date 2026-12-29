-- vimado/digitrow.lua — what the live keymap puts on the digit row, for the
-- mode grabber's pass-through (#214), and on which level a keysym sits, for
-- modal.key (#344). Runtime: reads the X keymap through Gdk 3 (lgi), the fold
-- cached until xkb reports a map or group change. On somewm Gdk would connect
-- to the compositor it runs in and block (#216): vimado.compat compiles the
-- keymap instead and vimado/xkbmap.lua reads it (#401).
--
-- awful.keygrabber (4.3) gives keysyms, the tag keys bind keycodes #10..#19:
-- bindings.digit_fold turns the keycodes' keysyms in the active group back
-- into digits. Without the Gdk 3.0 typelib (gtk3, which awesome doesn't
-- depend on) only a us layout folds, as before.

local luacompat = require("vimado.luacompat")
local utf8 = luacompat.utf8
local bindings = require("vimado.bindings")
local compat = require("vimado.compat")
local xkbmap = require("vimado.xkbmap")

local M = {}

local cache          -- the fold for the active group, until xkb changes
local gdk            -- { Gdk, keymap } | false (no typelib)
local km             -- somewm: xkbmap.parse's keymap | false (no xkbcli)
local hooked = false

local shifted = {}   -- base keysym -> the character Shift types on it | false

local function drop() cache, km, shifted = nil, nil, {} end

local function hook()
  if hooked then return end
  hooked = true
  awesome.connect_signal("xkb::map_changed", drop)
  awesome.connect_signal("xkb::group_changed", drop)
end

-- somewm's keymap, compiled once per map change
local function somewm_map()
  hook()
  if km == nil then km = compat.keymap() or false end
  return km or nil
end

local function active_group()
  return awesome.xkb_get_layout_group and awesome.xkb_get_layout_group() or 0
end

-- a keysym name's character, as somewm's keygrabber reports it
local function char(name)
  local _, c = awesome._get_key_name(name)
  return c
end

local function lib()
  if gdk == nil and compat.somewm then gdk = false end
  if gdk == nil then
    local ok, Gdk = pcall(function() return require("lgi").require("Gdk", "3.0") end)
    -- Gdk.init is a no-op once a display is open (vimado/mcp/grab.lua shares it)
    if ok then Gdk.init({}) end
    local display = ok and Gdk.Display.get_default()
    gdk = display and { Gdk = Gdk, keymap = Gdk.Keymap.get_for_display(display) } or false
  end
  return gdk
end

-- the strings the keygrabber may report for a keyval: its character and its
-- keysym name ("§", "section")
local function names(Gdk, kv, out)
  kv = luacompat.tointeger(kv)
  if not kv or kv == 0 then return end
  local u = Gdk.keyval_to_unicode(kv)
  if u and u > 0 then out[#out + 1] = utf8.char(u) end
  local n = Gdk.keyval_name(kv)
  if n then out[#out + 1] = n end
end

local function us_layout()
  if not (awesome.xkb_get_group_names and awesome.xkb_get_layout_group) then return false end
  local groups = require("vimado.xkb").groups(awesome.xkb_get_group_names())
  return groups[awesome.xkb_get_layout_group() + 1] == "us"
end

local function build()
  if compat.somewm then
    local m = somewm_map()
    if m then return bindings.digit_fold(xkbmap.syms(m, bindings.DIGIT_CODES, active_group(), char)) end
  end
  local g = lib()
  if not g then return us_layout() and bindings.US_FOLD or nil end
  local group = active_group()
  local syms = {}
  for _, code in ipairs(bindings.DIGIT_CODES) do
    local out = {}
    for _, state in ipairs({ {}, { SHIFT_MASK = true } }) do
      local kv = g.keymap:translate_keyboard_state(code, state, group)
      names(g.Gdk, kv, out)
    end
    syms[code] = out
  end
  return bindings.digit_fold(syms)
end

-- the active group's fold ({ [sym] = digit }), or nil (no keymap, not us)
function M.fold()
  hook()
  if cache == nil then cache = build() or false end
  return cache or nil
end

-- where the first group puts keysym `name`, for bindings.level_combo (#344):
-- { { level = 0|1, base = the key's unshifted keysym }, ... } by keycode, or
-- nil without the keymap. Group 0, not the active one: awesome matches root
-- keys against the core map's first column. (Gdk's get_entries_for_keyval
-- hands lgi a broken KeymapKey array, so the keycodes are scanned.)
-- somewm matches against the active group's first level (input.c), so its
-- group is the active one.
function M.levels(name)
  if compat.somewm then
    local m = somewm_map()
    return m and xkbmap.levels(m, name, active_group()) or nil
  end
  local g = lib()
  if not g then return nil end
  local want = luacompat.tointeger(g.Gdk.keyval_from_name(name))
  if not want or want == 0 then return nil end
  local out = {}
  for code = 8, 255 do
    local base = luacompat.tointeger(g.keymap:translate_keyboard_state(code, {}, 0))
    for level, state in ipairs({ {}, { SHIFT_MASK = true } }) do
      local kv = level == 1 and base or luacompat.tointeger(g.keymap:translate_keyboard_state(code, state, 0))
      if kv == want then out[#out + 1] = { level = level - 1, base = g.Gdk.keyval_name(base) } end
    end
  end
  return out
end

-- the character Shift types on the key whose unshifted keysym is `name`
-- ("semicolon" -> ":", on de "comma" -> ";"), in M.levels' group; nil without
-- the keymap or such a key. For bindings.typed; kept until xkb changes.
function M.shifted(name)
  hook()
  if shifted[name] ~= nil then return shifted[name] or nil end
  local out
  if compat.somewm then
    local m = somewm_map()
    local sym = m and xkbmap.shifted(m, name, active_group())
    out = sym and char(sym)
  else
    local g = lib()
    local want = g and luacompat.tointeger(g.Gdk.keyval_from_name(name))
    for code = 8, (want and want ~= 0) and 255 or 0 do
      if luacompat.tointeger(g.keymap:translate_keyboard_state(code, {}, 0)) == want then
        local kv = luacompat.tointeger(g.keymap:translate_keyboard_state(code, { SHIFT_MASK = true }, 0))
        local u = kv and kv ~= 0 and g.Gdk.keyval_to_unicode(kv)
        if u and u > 32 then out = utf8.char(u) end
        break
      end
    end
  end
  shifted[name] = out ~= "" and out or false
  return shifted[name] or nil
end

-- the whole keymap in xkbmap.parse's shape ({ [code] = { [group] = { plain,
-- shifted } } }), for vimado/osk.lua (#464): somewm's compiled one, on X11 read
-- through Gdk for every loaded group; nil without the keymap. Not cached: the
-- keyboard reads it on show and on keys changed.
function M.keymap()
  if compat.somewm then return somewm_map() or nil end
  local g = lib()
  if not g then return nil end
  local n = 1
  if awesome.xkb_get_group_names then
    local _, count = require("vimado.xkb").groups(awesome.xkb_get_group_names())
    n = math.max(1, count or 1)
  end
  local map = {}
  for code = 8, 255 do
    local groups, any = {}, false
    for group = 0, n - 1 do
      local lv = {}
      for level, state in ipairs({ {}, { SHIFT_MASK = true } }) do
        local kv = luacompat.tointeger(g.keymap:translate_keyboard_state(code, state, group))
        local name = kv and kv ~= 0 and g.Gdk.keyval_name(kv)
        lv[level] = name or "NoSymbol"
        any = any or name ~= nil
      end
      groups[group + 1] = lv
    end
    if any then map[code] = groups end
  end
  return map
end

-- the character keysym `name` types ("ntilde" -> "ñ"), or nil: a cap's label (#464)
function M.char(name)
  if compat.somewm then return char(name) end
  local g = lib()
  if not g then return nil end
  local kv = luacompat.tointeger(g.Gdk.keyval_from_name(name))
  if not kv or kv == 0 then return nil end
  local u = g.Gdk.keyval_to_unicode(kv)
  if u and u > 0 then return utf8.char(u) end
end

-- fn() after Gdk reads a new keymap (setxkbmap); false without the keymap.
-- Gdk's own signal, not xkb::map_changed: awesome may emit that before Gdk
-- has the new map. somewm: its xkb signals (map or group: levels follows the
-- active group), after the keymap is dropped.
function M.on_keys_changed(fn)
  if compat.somewm then
    if not somewm_map() then return false end
    local function changed() drop(); fn() end
    awesome.connect_signal("xkb::map_changed", changed)
    awesome.connect_signal("xkb::group_changed", changed)
    return true
  end
  local g = lib()
  if not g then return false end
  g.keymap.on_keys_changed = function() fn() end
  return true
end

return M
