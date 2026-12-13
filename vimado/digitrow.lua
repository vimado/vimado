-- vimado/digitrow.lua — what the live keymap puts on the digit row, for the
-- mode grabber's pass-through (#214), and on which level a keysym sits, for
-- modal.key (#344). Runtime: reads the X keymap through Gdk 3 (lgi), the fold
-- cached until xkb reports a map or group change.
--
-- awful.keygrabber (4.3) gives keysyms, the tag keys bind keycodes #10..#19:
-- bindings.digit_fold turns the keycodes' keysyms in the active group back
-- into digits. Without the Gdk 3.0 typelib (gtk3, which awesome doesn't
-- depend on) only a us layout folds, as before.

local bindings = require("vimado.bindings")

local M = {}

local cache          -- the fold for the active group, until xkb changes
local gdk            -- { Gdk, keymap } | false (no typelib)
local hooked = false

local function lib()
  -- somewm: Gdk would open a Wayland connection to the compositor it runs
  -- inside and block on it (#216); fall back as without the typelib
  if gdk == nil and require("vimado.compat").somewm then gdk = false end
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
  kv = math.tointeger(kv)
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
  local g = lib()
  if not g then return us_layout() and bindings.US_FOLD or nil end
  local group = awesome.xkb_get_layout_group and awesome.xkb_get_layout_group() or 0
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
  if not hooked then
    hooked = true
    local function drop() cache = nil end
    awesome.connect_signal("xkb::map_changed", drop)
    awesome.connect_signal("xkb::group_changed", drop)
  end
  if cache == nil then cache = build() or false end
  return cache or nil
end

-- where the first group puts keysym `name`, for bindings.level_combo (#344):
-- { { level = 0|1, base = the key's unshifted keysym }, ... } by keycode, or
-- nil without the keymap. Group 0, not the active one: awesome matches root
-- keys against the core map's first column. (Gdk's get_entries_for_keyval
-- hands lgi a broken KeymapKey array, so the keycodes are scanned.)
function M.levels(name)
  local g = lib()
  if not g then return nil end
  local want = math.tointeger(g.Gdk.keyval_from_name(name))
  if not want or want == 0 then return nil end
  local out = {}
  for code = 8, 255 do
    local base = math.tointeger(g.keymap:translate_keyboard_state(code, {}, 0))
    for level, state in ipairs({ {}, { SHIFT_MASK = true } }) do
      local kv = level == 1 and base or math.tointeger(g.keymap:translate_keyboard_state(code, state, 0))
      if kv == want then out[#out + 1] = { level = level - 1, base = g.Gdk.keyval_name(base) } end
    end
  end
  return out
end

-- fn() after Gdk reads a new keymap (setxkbmap); false without the keymap.
-- Gdk's own signal, not xkb::map_changed: awesome may emit that before Gdk
-- has the new map.
function M.on_keys_changed(fn)
  local g = lib()
  if not g then return false end
  g.keymap.on_keys_changed = function() fn() end
  return true
end

return M
