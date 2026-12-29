-- vimado/xkbmap.lua — a compiled xkb keymap's symbols, for vimado/digitrow.lua on
-- somewm (#401). somewm has no keymap API (only keysym <-> name), and Gdk would
-- connect to the compositor it runs in, so vimado.compat compiles the same RMLVO
-- somewm compiles with `xkbcli compile-keymap` and this reads its text. Pure.
local X = {}

-- RMLVO (awful.input's xkb_* settings) -> xkbcli argv. Empty fields are left
-- out: libxkbcommon then takes XKB_DEFAULT_* / its defaults, as somewm does.
X.FIELDS = { "rules", "model", "layout", "variant", "options" }

function X.argv(names)
  local argv = { "xkbcli", "compile-keymap" }
  for _, f in ipairs(X.FIELDS) do
    local v = names and names[f]
    if type(v) == "string" and v ~= "" then
      argv[#argv + 1] = "--" .. f
      argv[#argv + 1] = v
    end
  end
  return argv
end

-- "[ 1, exclam, onesuperior ]" -> { "1", "exclam", "onesuperior" }; a level
-- with several keysyms ({ a, b }) reads as NoSymbol
local function level_list(bracket)
  local out = {}
  for e in bracket:sub(2, -2):gsub("%b{}", "NoSymbol"):gmatch("[^,]+") do
    out[#out + 1] = e:match("^%s*(.-)%s*$")
  end
  return out
end

-- keymap text -> { [keycode] = { [group] = { level keysym names } } }, groups
-- 1-based as xkb_symbols writes them; nil when the text has no keycodes
function X.parse(text)
  if type(text) ~= "string" then return nil end
  local codes = {}
  local kc = text:match("xkb_keycodes[^{]*(%b{})")
  if not kc then return nil end
  for name, n in kc:gmatch("<([^>]+)>%s*=%s*(%d+)%s*;") do codes[name] = tonumber(n) end
  for alias, real in kc:gmatch("alias%s*<([^>]+)>%s*=%s*<([^>]+)>") do codes[alias] = codes[real] end
  local map = {}
  local sy = text:match("xkb_symbols[^{]*(%b{})") or ""
  for name, body in sy:gmatch("key%s*<([^>]+)>%s*(%b{})") do
    local code = codes[name]
    if code then
      body = body:gsub("actions%s*%[%s*%d+%s*%]%s*=%s*%b[]", "")
      local groups = {}
      for g, b in body:gmatch("symbols%s*%[%s*(%d+)%s*%]%s*=%s*(%b[])") do groups[tonumber(g)] = level_list(b) end
      if not next(groups) then
        local b = body:match("%b[]")
        if b then groups[1] = level_list(b) end
      end
      if next(groups) then map[code] = groups end
    end
  end
  return map
end

-- the key's levels in 0-based `group`; a group past the key's own wraps, as
-- xkb's default group redirect does
local function key_group(map, code, group)
  local groups = map[code]
  if not groups then return nil end
  local n = #groups
  if n == 0 then return nil end
  return groups[(group or 0) % n + 1]
end

-- the key's keysym names by level in 0-based `group` (wrapped as above), for
-- vimado/osk.lua: { "a", "A", ... } or nil
function X.group_levels(map, code, group) return key_group(map, code, group) end

-- level 0 and level 1 (Shift) of `code` in `group`. Level 1 is taken as the
-- Shift level for every key type: true of the digit row and punctuation, the
-- keys vimado asks about.
local function two_levels(map, code, group)
  local lv = key_group(map, code, group)
  if not lv then return nil, nil end
  local function sym(i) local s = lv[i]; return s ~= nil and s ~= "NoSymbol" and s or nil end
  return sym(1), sym(2)
end

-- the strings the keygrabber may report for `codes`' unshifted and shifted
-- keysyms in `group`: { [code] = { char, name, ... } }, for bindings.digit_fold.
-- char(name) -> the keysym's character or nil (somewm: awesome._get_key_name).
function X.syms(map, codes, group, char)
  local out = {}
  for _, code in ipairs(codes) do
    local list, names = {}, { two_levels(map, code, group) }
    for i = 1, 2 do
      local name = names[i]
      if name then
        local c = char and char(name)
        if c and c ~= "" then list[#list + 1] = c end
        list[#list + 1] = name
      end
    end
    out[code] = list
  end
  return out
end

-- where `group` puts keysym `name`, for bindings.level_combo (#344):
-- { { level = 0|1, base = the key's unshifted keysym }, ... } by keycode
function X.levels(map, name, group)
  local out, codes = {}, {}
  for code in pairs(map) do codes[#codes + 1] = code end
  table.sort(codes)
  for _, code in ipairs(codes) do
    local base, shifted = two_levels(map, code, group)
    if base == name then out[#out + 1] = { level = 0, base = base } end
    if shifted == name and base then out[#out + 1] = { level = 1, base = base } end
  end
  return out
end

-- the shifted keysym of the key whose unshifted one is `name` in `group`, or nil
function X.shifted(map, name, group)
  local first
  for code in pairs(map) do
    local base, sym = two_levels(map, code, group)
    if base == name and sym and (not first or code < first.code) then first = { code = code, sym = sym } end
  end
  return first and first.sym
end

return X
