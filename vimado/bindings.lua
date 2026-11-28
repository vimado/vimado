-- vimado/bindings.lua — the global keys, derived from the mode keytables
-- (ADR 0014). A keytable entry (vimado/modal spec form) may carry its global:
--   { fn, label = "focus next", global = "mod+j", group = "client",
--     client = true, description = "..." }
-- global: X modifier names + a keysym, `mod` standing for modkey; group: the
-- hotkeys popup group; client: a per-client key (fn gets ctx.client);
-- description: the binding's id, default the label. Ids are the awful.key
-- descriptions send_keys, the palette and list_keys key on.
-- Pure: no AwesomeWM requires (vimado/init.lua makes the awful.keys).
local settings = require("vimado.settings")
local keymap = require("vimado.mcp.keymap")

local M = {}

-- the bindings vimado/init.lua installed (derive's list), for list_keys; nil before
M.installed = nil

local RESERVED = { label = true, timeout = true, single_shot = true, patterns = true }

local function is_spec(e) return type(e) == "table" and type(e[1]) == "function" end
local function is_sub(e)
  return type(e) == "table" and not is_spec(e) and e.press == nil and e.release == nil
end

local function sorted(t)
  local keys = {}
  for k in pairs(t) do if not RESERVED[k] then keys[#keys + 1] = k end end
  table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
  return keys
end

-- every entry of keytable kt that carries a global, sub-states included, in
-- key order: { { id, global, fn, group, client, exit, mode, keys }, ... }.
-- keys: the mode keys that reach the entry from the mode's root. A sub-state
-- that points back up is walked once per path.
function M.collect(kt, mode)
  local out = {}
  local function walk(t, path, seen)
    for _, k in ipairs(sorted(t)) do
      local e = t[k]
      local keys = { table.unpack(path) }
      keys[#keys + 1] = k
      if is_spec(e) and e.global then
        out[#out + 1] = { id = e.description or e.label, global = e.global, fn = e[1], group = e.group,
                          client = e.client or false, exit = e.exit or false, mode = mode, keys = keys }
      elseif is_sub(e) and not seen[e] then
        seen[e] = true
        walk(e, keys, seen)
        seen[e] = nil
      end
    end
  end
  walk(kt, {}, { [kt] = true })
  return out
end

-- "mod+Shift+j", "Mod4" -> { "Mod4", "Shift" }, "j"; nil, why for a bad combo
function M.resolve(global, modkey) return settings.key_combo(global, modkey) end

-- the tag keys bind keycodes "#10".."#19": read them as the digit row they
-- are on QWERTY-family layouts (on others, AZERTY, a clash can slip through)
function M.keysym(key)
  local code = tonumber(key:match("^#(%d+)$"))
  if code and code >= 10 and code <= 19 then return tostring((code - 9) % 10) end
  return key
end

-- collected entries -> bindings, warnings. opts: modkey, keys (the user's
-- `keys` knob: id -> combo | false), modal (false drops group "modal": the
-- mode entries), ignore (awful.key.ignore_modifiers).
-- A binding: the entry plus description, mods, key, combo (keymap.combo,
-- keysym-folded). A combo taken already (in its scope, or across global and
-- client: X fires the global one) skips the later binding with a warning.
-- The ids the user overrode go first, so an override beats a default and the
-- warning names the default that lost.
function M.derive(entries, opts)
  opts = opts or {}
  local over = opts.keys or {}
  local out, warnings, taken, known = {}, {}, {}, {}
  local ordered = {}
  for _, e in ipairs(entries) do if over[e.id] ~= nil then ordered[#ordered + 1] = e end end
  for _, e in ipairs(entries) do if over[e.id] == nil then ordered[#ordered + 1] = e end end
  for _, e in ipairs(ordered) do
    known[e.id] = true
    local global = e.global
    if over[e.id] ~= nil then global = over[e.id] end
    if global and (opts.modal or e.group ~= "modal") then
      local mods, key = M.resolve(global, opts.modkey or "Mod4")
      if not mods then
        warnings[#warnings + 1] = ("keys: %s: '%s' %s"):format(e.id, tostring(global), key)
      else
        local combo = keymap.combo(mods, M.keysym(key), opts.ignore)
        if taken[combo] then
          warnings[#warnings + 1] = ("keys: %s: %s is bound already (%s); not bound"):format(e.id, global, taken[combo])
        else
          taken[combo] = e.id
          local b = {}
          for k, v in pairs(e) do b[k] = v end
          b.description, b.mods, b.key, b.combo = e.id, mods, key, combo
          out[#out + 1] = b
        end
      end
    end
  end
  local unknown = {}
  for id in pairs(over) do if not known[id] then unknown[#unknown + 1] = id end end
  table.sort(unknown)
  for _, id in ipairs(unknown) do
    warnings[#warnings + 1] = ("keys: no action '%s' (an awful.key description, see mod+s)"):format(id)
  end
  return out, warnings
end

-- the US digit row's shifted symbols. awful.keygrabber (4.3) reports
-- keysyms, never keycodes, so mod+shift+1..9 can only be read back to the tag
-- keys (#10..#18) from the symbol, and only where the layout is known: on
-- QWERTZ shift+8 is "(", US's shift+9. Other layouts get no fold (no
-- pass-through for mod+shift+n in a mode: space >n still works). With
-- NumLock on, a keypad digit arrives as the digit, so mod+KP_1 passes through
-- as mod+1 in a mode (outside one, the keycode-bound tag keys ignore it).
local US_SHIFTED = { ["!"] = "1", ["@"] = "2", ["#"] = "3", ["$"] = "4", ["%"] = "5",
                     ["^"] = "6", ["&"] = "7", ["*"] = "8", ["("] = "9", [")"] = "0" }

-- a keygrabber press (mods, key) -> the combo derive() keys bindings by:
-- Shift+J is Shift+j; with us (the active xkb layout is "us"), Shift+! is Shift+1
function M.grabbed(mods, key, ignore, us)
  local shift = false
  for _, m in ipairs(mods or {}) do shift = shift or m == "Shift" end
  if key == " " then key = "space" end
  if shift and us and US_SHIFTED[key] then key = US_SHIFTED[key] end
  if utf8.len(key) == 1 then key = key:lower() end
  return keymap.combo(mods, key, ignore)
end

-- bindings -> { [combo] = binding }: the passthrough vimado/modes.lua runs
-- while a mode holds the keyboard
function M.index(bindings)
  local by = {}
  for _, b in ipairs(bindings) do by[b.combo] = b end
  return by
end

return M
