-- vimado/mcp/policy.lua — which MCP tools an agent may call. Every tool has a
-- tier; config.mcp.allow lists tiers and/or tool names. No eval tool exists,
-- in any tier (vimado also skips awful.remote: least privilege).
-- Pure: no AwesomeWM requires.
local M = {}

M.ORDER = { "read", "act", "screen", "danger" }
M.TIERS = {
  read   = { "list_windows", "list_tags", "list_screens", "vimado_state", "vimado_config_validate" },
  act    = { "focus_window", "move_window", "resize_window", "move_to_tag", "view_tag",
             "set_layout", "vimado_ui", "vimado_notify", "vimado_config_apply" },
  -- the screen can show secrets (password managers, mail)
  screen = { "screenshot" },
  -- data loss and arbitrary exec
  danger = { "kill_window", "spawn" },
}
M.DEFAULT_ALLOW = { "read", "act" }

local tier_of = {}
for tier, names in pairs(M.TIERS) do
  for _, n in ipairs(names) do tier_of[n] = tier end
end

function M.tier_of(name) return tier_of[name] end

-- config.mcp (a table) -> nil, or the first error naming the key
function M.validate(t)
  for k in pairs(t) do
    if k ~= "allow" then return ("unknown key 'mcp.%s'"):format(tostring(k)) end
  end
  local allow = t.allow
  if allow == nil then return nil end
  if type(allow) ~= "table" then return "'mcp.allow' must be a list of strings" end
  local n = 0
  for _ in pairs(allow) do n = n + 1 end
  for i = 1, n do
    if type(allow[i]) ~= "string" then return "'mcp.allow' must be a list of strings" end
    if not (M.TIERS[allow[i]] or tier_of[allow[i]]) then
      return ("'mcp.allow[%d]' '%s' is not a tier (%s) or a tool"):format(i, allow[i], table.concat(M.ORDER, ", "))
    end
  end
  return nil
end

-- a validated allow list -> set of tool names
function M.allowed_set(allow)
  local set = {}
  for _, entry in ipairs(allow) do
    for _, n in ipairs(M.TIERS[entry] or { entry }) do set[n] = true end
  end
  return set
end

return M
