-- vimado/rawrules.lua — the `rules` knob (#657, ADR 0029): raw awful rules
-- appended after vimado's own and `client_rules`. Unvalidated beyond their
-- shape; vimado/guard.lua wraps every function in them. Pure: the guard is
-- injected.
local M = {}

M.MATCH_KEYS = { rule = true, rule_any = true, except = true, except_any = true }
M.KEYS = { rule = true, rule_any = true, except = true, except_any = true,
           properties = true, callback = true }

local function sorted(set)
  local keys = {}
  for k in pairs(set) do keys[#keys + 1] = k end
  table.sort(keys)
  return table.concat(keys, ", ")
end

-- nil or error string
function M.check(rules)
  if type(rules) ~= "table" then return "'rules' must be a table" end
  for k in pairs(rules) do
    if type(k) ~= "number" or k % 1 ~= 0 or k < 1 or k > #rules then
      return "'rules' must be a list of rules"
    end
  end
  for i, r in ipairs(rules) do
    local where = ("'rules[%d]'"):format(i)
    if type(r) ~= "table" then return where .. " must be a table" end
    for k in pairs(r) do
      if not M.KEYS[k] then
        return ("%s: unknown field '%s' (one of: %s)"):format(where, tostring(k), sorted(M.KEYS))
      end
    end
    for k in pairs(M.MATCH_KEYS) do
      if r[k] ~= nil and type(r[k]) ~= "table" then
        return ("%s.%s must be a table"):format(where, k)
      end
    end
    if r.properties ~= nil and type(r.properties) ~= "table" then
      return where .. ".properties must be a table"
    end
    if r.callback ~= nil and type(r.callback) ~= "function" then
      return where .. ".callback must be a function"
    end
  end
end

-- rules, wrap(fn, knob) -> a copy whose callback and function-valued
-- properties (awful calls those unprotected, so one raising would abort the
-- client's whole rule run) are wrapped; the user's tables stay untouched.
function M.guarded(rules, wrap)
  local out = {}
  for i, r in ipairs(rules) do
    local c = {}
    for k, v in pairs(r) do c[k] = v end
    if r.callback then c.callback = wrap(r.callback, ("rules[%d].callback"):format(i)) end
    if r.properties then
      c.properties = {}
      for k, v in pairs(r.properties) do
        if type(v) == "function" and k ~= "focus" then
          v = wrap(v, ("rules[%d].properties.%s"):format(i, k))
        end
        c.properties[k] = v
      end
    end
    out[i] = c
  end
  return out
end

-- vimado's own rules, the resolved client_rules, the raw ones: awful applies
-- matching rules in list order, so a later one wins a property.
function M.merge(own, client, raw)
  local out = {}
  for _, list in ipairs({ own, client or {}, raw or {} }) do
    for _, r in ipairs(list) do out[#out + 1] = r end
  end
  return out
end

return M
