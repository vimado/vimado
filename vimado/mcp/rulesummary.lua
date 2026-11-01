-- vimado/mcp/rulesummary.lua — awful.rules.rules as JSON for list_rules: what
-- each rule matches, the properties it sets (functions and objects only
-- named by type), whether it runs a callback, and the app_tags routing vimado
-- marks on its rules (vimado_app_tag: the callback is a closure).
-- Pure: no AwesomeWM requires.
local M = {}

local function scalar(v) local t = type(v); return t == "string" or t == "number" or t == "boolean" end

-- a rule or property value -> JSON-safe: scalars and lists of scalars as
-- they are, anything else as "<type>"
local function value(v)
  if scalar(v) then return v end
  if type(v) == "table" and getmetatable(v) == nil then
    local n, list = 0, {}
    for _ in pairs(v) do n = n + 1 end
    for i = 1, n do
      if not scalar(v[i]) then return "<table>" end
      list[i] = v[i]
    end
    return list
  end
  return "<" .. type(v) .. ">"
end

local function map(t)
  if t == nil then return nil end
  local out = setmetatable({}, { __jsontype = "object" })
  for k, v in pairs(t) do out[tostring(k)] = value(v) end
  return out
end

-- rules: awful.rules.rules; tags: config.tags ({ name, ... })
function M.summary(rules, tags)
  local out = {}
  for i, r in ipairs(rules or {}) do
    local e = { index = i, rule = map(r.rule), rule_any = map(r.rule_any), except = map(r.except),
                except_any = map(r.except_any), properties = map(r.properties),
                callback = r.callback ~= nil }
    if r.vimado_app_tag then
      local t = (tags or {})[r.vimado_app_tag]
      e.app_tag = { tag = r.vimado_app_tag, name = t and t.name }
    end
    out[#out + 1] = e
  end
  return out
end

return M
