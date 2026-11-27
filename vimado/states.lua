-- vimado/states.lua — client/tag state colours (components/Client: is-focus,
-- is-agent, is-urgent, is-marked). Pure.
-- awesome 4.3 has no border_urgent and never paints marked clients, so the
-- runtime repaints from these on focus/urgent/mark changes.
local S = {}

-- focus wins: the client you're typing into must always read as focused.
-- vimado_agent: an MCP agent just touched it (vimado/mcp/ack.lua, 800ms).
-- mode_color: a modal mode holds (#159): the focused border shows where the keys go.
function S.border(c, focused, theme, mode_color)
  if focused then return mode_color or theme.border_focus end
  if c.vimado_agent then return theme.border_agent end
  if c.urgent then return theme.border_urgent end
  if c.marked then return theme.border_marked end
  return theme.border_normal
end

function S.tag_urgent(t)
  for _, c in ipairs(t:clients()) do
    if c.urgent then return true end
  end
  return false
end

return S
