-- vimado/states.lua — client/tag state colours (components/Client: is-focus,
-- is-agent, is-urgent, is-marked, is-frozen). Pure.
-- awesome 4.3 has no border_urgent and never paints marked clients, so the
-- runtime repaints from these on focus/urgent/mark changes.
local S = {}

-- focus wins: the client you're typing into must always read as focused.
-- vimado_frozen: its process is SIGSTOPped (#169); never colour alone, see
-- S.dashes and the titlebar's "frozen" word.
-- vimado_agent: an MCP agent just touched it (vimado/mcp/ack.lua, 800ms).
-- mode_color: a modal mode holds (#159): the focused border shows where the keys go.
function S.border(c, focused, theme, mode_color)
  if focused then return mode_color or theme.border_focus end
  if c.vimado_frozen then return theme.border_frozen end
  if c.vimado_agent then return theme.border_agent end
  if c.urgent then return theme.border_urgent end
  if c.marked then return theme.border_marked end
  return theme.border_normal
end

-- vimado_cut: the client waits hidden in a register (#191, vimado/modes/operate):
-- it neither occupies its tag nor lights it urgent
function S.tag_urgent(t)
  for _, c in ipairs(t:clients()) do
    if c.urgent and not c.vimado_cut then return true end
  end
  return false
end

function S.tag_occupied(t)
  for _, c in ipairs(t:clients()) do
    if not c.vimado_cut then return true end
  end
  return false
end

-- A frozen client's border is dashed: the gaps to cut from its bounding
-- shape, as { x, y, w, h } in the shape's own px (w + 2bw by h + 2bw, the
-- border band outermost). Each side runs `dash` solid then `gap` empty from
-- its start; the corners (bw squares) stay solid so the frame still closes.
function S.dashes(w, h, bw, dash, gap)
  local cuts = {}
  if bw < 1 or dash < 1 or gap < 1 then return cuts end
  local W, H = w + 2 * bw, h + 2 * bw
  local function side(horizontal, len, at)
    local pos = bw + dash
    while pos < len - bw do
      local n = math.min(gap, len - bw - pos)
      if horizontal then
        cuts[#cuts + 1] = { pos, at, n, bw }
      else
        cuts[#cuts + 1] = { at, pos, bw, n }
      end
      pos = pos + gap + dash
    end
  end
  side(true, W, 0); side(true, W, H - bw)
  side(false, H, 0); side(false, H, W - bw)
  return cuts
end

return S
