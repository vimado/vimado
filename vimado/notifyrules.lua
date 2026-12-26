-- vimado/notifyrules.lua — the `notifications` knob (#654): per-app rules and
-- per-skin toast templates. check validates it, urgency names a toast's
-- urgency, match picks the first rule a toast meets. Pure: no AwesomeWM
-- requires; vimado/notifications.lua applies the rule and calls the template.
local skin = require("vimado.skin")

local M = {}

M.KEYS = { rules = true, template = true }
M.URGENCIES = { low = true, normal = true, critical = true }

-- a rule's fields: matchers, then what a match sets
M.MATCHERS = { app = "string", title = "string", urgency = "string" }
M.EFFECTS = { preset = "string", ink = "string", timeout = "number", ignore = "boolean" }

local function sorted_keys(t)
  local keys = {}
  for k in pairs(t) do keys[#keys + 1] = tostring(k) end
  table.sort(keys)
  return keys
end

local function one_of(set) return table.concat(sorted_keys(set), ", ") end

local function check_rule(r, at, inks)
  if type(r) ~= "table" then return ("'%s' must be a table"):format(at) end
  for _, k in ipairs(sorted_keys(r)) do
    local want = M.MATCHERS[k] or M.EFFECTS[k]
    if not want then
      return ("'%s': unknown field '%s' (one of: %s, %s)"):format(at, k, one_of(M.MATCHERS), one_of(M.EFFECTS))
    end
    if type(r[k]) ~= want then return ("'%s.%s' must be a %s"):format(at, k, want) end
  end
  if r.title and not pcall(string.find, "", r.title) then
    return ("'%s.title' is not a valid Lua pattern"):format(at)
  end
  for _, k in ipairs{ "urgency", "preset" } do
    if r[k] and not M.URGENCIES[r[k]] then
      return ("'%s.%s' must be one of: %s"):format(at, k, one_of(M.URGENCIES))
    end
  end
  if r.ink and not inks[r.ink] then return ("'%s.ink' must be one of: %s"):format(at, one_of(inks)) end
  if r.timeout and r.timeout < 0 then return ("'%s.timeout' must be 0 (stays) or more seconds"):format(at) end
end

-- v: the merged `notifications` table; inks: palette.ansi (the ink names)
-- -> nil | error message
function M.check(v, inks)
  if type(v) ~= "table" then return "'notifications' must be a table" end
  for _, k in ipairs(sorted_keys(v)) do
    if not M.KEYS[k] then
      return ("unknown key 'notifications.%s' (one of: rules, template)"):format(k)
    end
  end
  local rules = v.rules or {}
  if type(rules) ~= "table" then return "'notifications.rules' must be a list of rules" end
  for k in pairs(rules) do
    if type(k) ~= "number" or k % 1 ~= 0 or k < 1 or k > #rules then
      return "'notifications.rules' must be a list of rules"
    end
  end
  for i, r in ipairs(rules) do
    local err = check_rule(r, ("notifications.rules[%d]"):format(i), inks)
    if err then return err end
  end
  local tpl = v.template or {}
  if type(tpl) ~= "table" then return "'notifications.template' must be a table of skin = function" end
  local skins = {}
  for _, s in ipairs(skin.NAMES) do skins[s] = true end
  for _, k in ipairs(sorted_keys(tpl)) do
    if not skins[k] then
      return ("unknown key 'notifications.template.%s' (one of: %s)"):format(k, one_of(skins))
    end
    if type(tpl[k]) ~= "function" then return ("'notifications.template.%s' must be a function"):format(k) end
  end
end

local BYTE = { [0] = "low", [1] = "normal", [2] = "critical" }

-- a toast's urgency name from what the backend has: a name (somewm, git), the
-- D-Bus hint (4.3: a one-byte string, or a number) or nothing ("normal")
function M.urgency(u)
  if type(u) == "string" and M.URGENCIES[u] then return u end
  if type(u) == "string" and #u == 1 then u = u:byte() end
  return type(u) == "number" and BYTE[u] or "normal"
end

-- rules, { app, title, urgency } -> the first rule whose every matcher holds
-- (app exact, title a Lua pattern, urgency a name), its index; nil if none
function M.match(rules, n)
  for i, r in ipairs(rules or {}) do
    if (r.app == nil or r.app == n.app)
        and (r.title == nil or (n.title or ""):find(r.title) ~= nil)
        and (r.urgency == nil or r.urgency == n.urgency) then
      return r, i
    end
  end
end

return M
