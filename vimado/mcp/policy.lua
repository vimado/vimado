-- vimado/mcp/policy.lua — which MCP tools an agent may call. Every tool has a
-- tier; config.mcp.allow lists tiers and/or tool names. No eval tool exists,
-- in any tier (vimado also skips awful.remote: least privilege).
-- Pure: no AwesomeWM requires.
local M = {}

M.ORDER = { "read", "act", "private", "screen", "danger", "dev" }
M.TIERS = {
  read   = { "list_windows", "list_tags", "list_screens", "vimado_state", "vimado_config_validate",
             "vimado_log", "vimado_tokens", "vimado_contrast", "vimado_widget_tree", "vimado_widgets_state",
             "list_keys", "list_rules", "session_state" },
  act    = { "focus_window", "move_window", "resize_window", "move_to_tag", "view_tag",
             "set_layout", "add_tag", "delete_tag", "vimado_ui", "vimado_notify", "vimado_config_apply" },
  -- what other programs wrote for the user's eyes (messages, login codes)
  private = { "list_notifications" },
  -- the screen can show secrets (password managers, mail)
  screen = { "screenshot" },
  -- data loss and arbitrary exec
  danger = { "kill_window", "spawn" },
  -- reshapes the session for testing: served only in a nested (Xephyr/test)
  -- session, see allowed_set
  dev    = { "set_screen_size", "vimado_restart", "spawn_test_client", "send_keys", "screenshot_diff",
             "fake_screen" },
}
M.KEYS = { allow = true }
M.DEFAULT_ALLOW = { "read", "act" }

local tier_of = {}
for tier, names in pairs(M.TIERS) do
  for _, n in ipairs(names) do tier_of[n] = tier end
end

function M.tier_of(name) return tier_of[name] end

-- config.mcp (a table) -> nil, or the first error naming the key
function M.validate(t)
  for k in pairs(t) do
    if not M.KEYS[k] then return ("unknown key 'mcp.%s'"):format(tostring(k)) end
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

-- whether allow names `tier` itself (resources ride on the read tier; one
-- read tool named alone doesn't grant them)
function M.allows_tier(allow, tier)
  for _, entry in ipairs(allow) do
    if entry == tier then return true end
  end
  return false
end

-- whether read tools may show the fields other programs wrote for the user's
-- eyes (window titles, the player's track): only with the private tier itself
-- in config.mcp.allow, like list_notifications' tier (ADR 0007). Naming
-- list_notifications alone grants that tool, not these fields.
function M.reveals_private(mcp)
  return type(mcp) == "table" and type(mcp.allow) == "table" and M.allows_tier(mcp.allow, "private")
end

-- whether a tool other than screenshot may return screen pixels
-- (screenshot_diff's diff image): only where screenshot itself is granted,
-- as the screen tier or by name (ADR 0008); otherwise it answers numbers only
function M.shows_pixels(mcp)
  return type(mcp) == "table" and type(mcp.allow) == "table" and M.allowed_set(mcp.allow).screenshot == true
end

-- a validated allow list -> set of tool names, and the sorted dev tools it
-- dropped. Dev tools need opts.nested too: the same config.lua serves the
-- real session and nested test ones, and only the launcher knows which.
function M.allowed_set(allow, opts)
  local nested = opts and opts.nested
  local set, dropped = {}, {}
  for _, entry in ipairs(allow) do
    for _, n in ipairs(M.TIERS[entry] or { entry }) do
      if tier_of[n] == "dev" and not nested then dropped[n] = true else set[n] = true end
    end
  end
  local list = {}
  for n in pairs(dropped) do list[#list + 1] = n end
  table.sort(list)
  return set, list
end

return M
