-- vimado/knobref.lua — reads vimado/knobs.lua for the config reference (#815): resolves its "module#path"
-- pointers, finds each entry's type and default in the code, walks the nested entries. bin/gen-config.lua
-- renders what it returns, spec/knobs_spec.lua checks it. Pure; nothing at runtime loads it.
local unpack = require("vimado.luacompat").unpack
local defaults = require("vimado.defaults")
local settings = require("vimado.settings")
local knobs = require("vimado.knobs")

local M = { KNOBS = knobs }

-- type word -> the Lua type it stands for
M.LUA_TYPES = { boolean = "boolean", ["true"] = "boolean", ["false"] = "boolean", string = "string", number = "number",
  ["whole number"] = "number", table = "table", list = "table", ["function"] = "function" }

function M.sorted(set)
  local out = {}
  for k in pairs(set) do out[#out + 1] = tostring(k) end
  table.sort(out)
  return out
end

-- "vimado.zen#SCOPES" -> the value there; anything else is returned as it is.
-- A pointer to nothing raises: the code it named moved.
function M.resolve(v)
  if type(v) ~= "string" then return v end
  local mod, path = v:match("^(vimado[%w_.]*)#([%w_.]+)$")
  if not mod then return v end
  local at = require(mod)
  for k in path:gmatch("[^.]+") do
    if type(at) == "table" then at = at[k] else at = nil end
    if at == nil then error(("knobs: %s points at nothing"):format(v), 0) end
  end
  return at
end

-- a pointer or literal set / list -> its names: a list keeps its order (its
-- entries' `name` when they are tables), a set is sorted
function M.names(v)
  local t = M.resolve(v)
  if type(t) ~= "table" then error(("knobs: %s isn't a table"):format(tostring(v)), 0) end
  if t[1] == nil then return M.sorted(t) end
  local out = {}
  for i, x in ipairs(t) do out[i] = type(x) == "table" and x.name or x end
  return out
end

-- the default at a path of names below defaults.lua, or nil
local function at_path(path)
  local v = defaults
  for _, k in ipairs(path) do
    if type(v) ~= "table" then return nil end
    v = v[k]
  end
  return v
end

local function words(s)
  local out = {}
  for w in s:gmatch("[^|]+") do out[#out + 1] = w end
  return out
end

-- the entry's type words: its own, else what settings.lua accepts for the
-- knob, else the default's
local function types(e, name, value, top)
  if e.type then return words(e.type) end
  if top and settings.EITHER[name] then return M.sorted(settings.EITHER[name]) end
  if top and settings.OPTIONAL[name] then return { settings.OPTIONAL[name] } end
  if value == nil then return nil end
  if type(value) == "table" and value[1] ~= nil then return { "list" } end
  return { type(value) }
end

-- typed: the parent's key set names this key's type, which also makes "unset" plain
local function node(e, name, label, path, top, typed)
  local value = path and at_path(path)
  if e.default ~= nil then value = M.resolve(e.default) end
  local ts = types(e, name, value, top) or (typed and { typed })
  if not ts then error(("knobs: '%s' has no type and no default to take one from"):format(label), 0) end
  for _, t in ipairs(ts) do
    if not M.LUA_TYPES[t] then error(("knobs: '%s' has an unknown type %q"):format(label, t), 0) end
  end
  if value == nil and not e.required and not e.unset and not typed then
    error(("knobs: '%s' has no default: say what happens unset"):format(label), 0)
  end
  if value ~= nil and (e.required or e.unset) then
    error(("knobs: '%s' has a default, so no `unset` or `required`"):format(label), 0)
  end
  if type(e.text) ~= "string" or e.text == "" then error(("knobs: '%s' has no text"):format(label), 0) end
  local n = { entry = e, name = name, label = label, types = ts, default = value, children = {},
    min = M.resolve(e.min), max = M.resolve(e.max) }
  local is_list = ts[1] == "list" and #ts == 1
  local prefix = label .. (e.map and "." .. e.map or is_list and "[]" or "") .. "."
  local set = e.names and M.resolve(e.names) or {}
  for i, f in ipairs(e.fields or {}) do
    local below
    -- a list's or a map's entries have no default of their own in defaults.lua
    if path and not is_list and not e.map then
      below = { unpack(path) }
      below[#below + 1] = f[1]
    end
    local of = set[f[1]]
    n.children[i] = node(f, f[1], prefix .. f[1], below, false, M.LUA_TYPES[of] and of or nil)
  end
  return n
end

-- every knob as a node { entry, name, label, types, default, min, max, children }, by name. Raises
-- on an entry that is incomplete or points at nothing.
function M.nodes()
  local out = {}
  for _, name in ipairs(M.sorted(knobs)) do out[#out + 1] = node(knobs[name], name, name, { name }, true) end
  return out
end

-- the keys vimado accepts below a node, as a set: its `keys` / `names` pointer, its roles' sets, else
-- the default's own keys (where the check reads those); nil for a node with none
function M.accepts(n)
  local e, set = n.entry, {}
  local function add(v) for _, k in ipairs(M.names(v)) do set[k] = true end end
  if e.keys then add(e.keys)
  elseif e.roles then for _, r in ipairs(M.sorted(e.roles)) do add(e.roles[r]) end
  elseif e.names then add(e.names)
  elseif type(n.default) == "table" and n.default[1] == nil and next(n.default) ~= nil then
    for k in pairs(n.default) do set[k] = true end
  else return nil end
  return set
end

-- the role ("matcher") of a node's child, from the parent's `roles`
function M.role(parent, child)
  for _, r in ipairs(M.sorted(parent.entry.roles or {})) do
    if M.resolve(parent.entry.roles[r])[child.name] ~= nil then return r end
  end
end

return M
