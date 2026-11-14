-- vimado/mcp/keymap.lua — vimado's keybindings for list_keys: every awful.key
-- record (description, group: what keyhint and the palette read) with its
-- scope, and the combos bound twice in one scope. Pure: no AwesomeWM
-- requires; key objects are duck-typed ({ modifiers, key }).
local M = {}

-- modifiers + key -> "Control+Mod4+q": ignored modifiers (Lock, Mod2) dropped,
-- the rest sorted, so a key object and its awful.key record compare equal
function M.combo(mods, key, ignore)
  local skip, list = {}, {}
  for _, m in ipairs(ignore or {}) do skip[m] = true end
  for _, m in ipairs(mods or {}) do
    if not skip[m] then list[#list + 1] = m end
  end
  table.sort(list)
  list[#list + 1] = key
  return table.concat(list, "+")
end

local function set_of(objs, ignore)
  local set = {}
  for _, k in ipairs(objs or {}) do set[M.combo(k.modifiers, k.key, ignore)] = true end
  return set
end

-- hotkeys: awful.key.hotkeys ({ mod, key, description?, group? }); global:
-- root.keys(); client: the clientkeys a rule hands out; ignore:
-- awful.key.ignore_modifiers. A record in neither set is "other" (a binding
-- built but never installed); a combo installed in both is "both" (key
-- objects don't say which record they came from) and always a conflict,
-- scope "global+client": X activates the grab nearest the root, so the global
-- binding wins and the client one never fires.
-- -> { keys = { { combo, mods, key, description, group, scope } },
--      conflicts = { { scope, combo, descriptions } } }
function M.list(hotkeys, global, client, ignore)
  local g, c = set_of(global, ignore), set_of(client, ignore)
  local keys, by = {}, {}
  for _, hk in ipairs(hotkeys or {}) do
    local combo = M.combo(hk.mod, hk.key, ignore)
    local scope = g[combo] and c[combo] and "both" or g[combo] and "global"
      or c[combo] and "client" or "other"
    keys[#keys + 1] = { combo = combo, mods = hk.mod or {}, key = hk.key,
                        description = hk.description, group = hk.group, scope = scope }
    if scope ~= "other" then
      local cscope = scope == "both" and "global+client" or scope
      local id = cscope .. " " .. combo
      by[id] = by[id] or { scope = cscope, combo = combo, descriptions = {} }
      table.insert(by[id].descriptions, hk.description or "?")
    end
  end
  local conflicts = {}
  for _, e in pairs(by) do
    if #e.descriptions > 1 or e.scope == "global+client" then conflicts[#conflicts + 1] = e end
  end
  table.sort(conflicts, function(a, b) return a.scope .. a.combo < b.scope .. b.combo end)
  return { keys = keys, conflicts = conflicts }
end

return M
