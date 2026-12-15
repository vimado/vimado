-- vimado/mcp/schema.lua — the JSON Schema subset vimado's MCP tools use: build
-- inputSchemas and check tool arguments against them before a handler runs.
-- Pure: no AwesomeWM requires.
local utf8 = require("vimado.luacompat").utf8
local M = {}

-- dkjson encodes an empty table as []: mark maps that must stay {}
local function map(t) return setmetatable(t or {}, { __jsontype = "object" }) end

-- an object schema that rejects unknown keys
function M.object(props, required)
  local p = map{}
  for k, v in pairs(props) do p[k] = v end
  return { type = "object", properties = p, required = required, additionalProperties = false }
end

-- a property that takes any JSON value
function M.any() return map{} end

-- dkjson tags decoded tables; an untagged one (built in Lua) is a list if it has [1]
local function json_type(v)
  local t = type(v)
  if t == "string" or t == "boolean" then return t end
  if t == "number" then return v % 1 == 0 and "integer" or "number" end
  if t == "table" then
    local mt = getmetatable(v)
    if mt and mt.__jsontype then return mt.__jsontype end
    if next(v) == nil then return "empty" end
    return v[1] ~= nil and "array" or "object"
  end
  return t
end

local function fits(want, got)
  return want == got or (want == "number" and got == "integer")
    or (got == "empty" and (want == "object" or want == "array"))
end

local ARTICLE = { object = "an", array = "an", integer = "an" }

local function check(s, v, path)
  local name = path == "" and "value" or ("'%s'"):format(path)
  if s.type and not fits(s.type, json_type(v)) then
    return ("%s must be %s %s"):format(name, ARTICLE[s.type] or "a", s.type)
  end
  if s.enum then
    local hit = false
    for _, e in ipairs(s.enum) do hit = hit or e == v end
    if not hit then return ("%s must be one of: %s"):format(name, table.concat(s.enum, ", ")) end
  end
  if s.minimum and v < s.minimum then return ("%s must be >= %s"):format(name, s.minimum) end
  if s.maximum and v > s.maximum then return ("%s must be <= %s"):format(name, s.maximum) end
  -- characters, not bytes; invalid UTF-8 falls back to bytes
  local len = (s.minLength or s.maxLength) and (utf8.len(v) or #v)
  if s.minLength and len < s.minLength then return ("%s must have at least %d characters"):format(name, s.minLength) end
  if s.maxLength and len > s.maxLength then return ("%s must have at most %d characters"):format(name, s.maxLength) end
  if s.maxItems and #v > s.maxItems then return ("%s must have at most %d items"):format(name, s.maxItems) end
  if s.items then
    for i, item in ipairs(v) do
      local err = check(s.items, item, ("%s[%d]"):format(path, i))
      if err then return err end
    end
  end
  if s.type == "object" then
    local pre = path == "" and "" or path .. "."
    for _, k in ipairs(s.required or {}) do
      if v[k] == nil then return ("missing required '%s%s'"):format(pre, k) end
    end
    local keys = {}
    for k in pairs(v) do keys[#keys + 1] = tostring(k) end
    table.sort(keys)
    for _, k in ipairs(keys) do
      local sub = s.properties and s.properties[k]
      if sub then
        local err = check(sub, v[k], pre .. k)
        if err then return err end
      elseif s.additionalProperties == false then
        return ("unknown key '%s%s'"):format(pre, k)
      end
    end
  end
  return nil
end

-- nil if `v` matches schema `s`, else the first error, naming the key
function M.check(s, v) return check(s, v, "") end

return M
