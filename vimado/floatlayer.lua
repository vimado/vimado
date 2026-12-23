-- vimado/floatlayer.lua — the float layer's keys (#736, epic #731): which
-- clients a key reaches and where gather puts them. The layers: tiled (the
-- page), floating (lifted over it), sticky (pinned on every line). A client
-- here is a plain record the runtime (vimado/floater.lua) builds:
--   { id, floating, sticky, scratch, dock, minimized, hidden, stashed,
--     geo = { x, y, width, height }, bw }
-- Pure: no AwesomeWM requires.
local M = {}

-- the floating layer: floating clients, but not a scratchpad (its own
-- toggle, ` key) nor a dock (a panel at an edge, ADR 0028)
function M.floating(r) return r.floating and not (r.scratch or r.dock) or false end

-- the pin board: sticky clients, scratchpads aside
function M.pinned(r) return r.sticky and not r.scratch or false end

-- shown: a key can focus it
local function shown(r) return not (r.minimized or r.hidden) end

-- list (mod+j order), the focused client's id, n (+next / -previous), pred
-- -> the client n steps from the focused one among the shown clients pred
-- keeps, wrapping; from outside them, n = 1 is the first, n = -1 the last.
-- nil when none.
function M.cycle(list, focused, n, pred)
  local in_layer, at = {}, nil
  for _, r in ipairs(list) do
    if pred(r) and shown(r) then
      in_layer[#in_layer + 1] = r
      if r.id == focused then at = #in_layer end
    end
  end
  local k = #in_layer
  if k == 0 then return nil end
  if not at then at = n > 0 and 0 or 1 end
  return in_layer[(at - 1 + n) % k + 1]
end

-- recent (shown clients, most recently focused first), the focused record or
-- nil -> the client of the other layer to focus (i3's focus mode_toggle):
-- from a floating client the last tiled one, from a tiled one (or none) the
-- last floating one; nil when that layer is empty
function M.toggle(recent, focused)
  local want_floating = not (focused and M.floating(focused))
  for _, r in ipairs(recent) do
    if shown(r) and (r.id ~= (focused and focused.id)) and M.floating(r) == want_floating
      and not (r.scratch or r.dock) then
      return r
    end
  end
  return nil
end

-- is the client, border included, wholly inside area?
function M.inside(geo, bw, area)
  local w, h = geo.width + 2 * bw, geo.height + 2 * bw
  return geo.x >= area.x and geo.y >= area.y
    and geo.x + w <= area.x + area.width and geo.y + h <= area.y + area.height
end

-- geo moved (and shrunk when it is larger) into area, border included; the
-- nearest place, so a client half off the edge slides in at that edge
function M.clamp(geo, bw, area)
  local function axis(pos, size, start, span)
    local outer = size + 2 * bw
    if outer > span then return start, math.max(1, span - 2 * bw) end
    return math.max(start, math.min(pos, start + span - outer)), size
  end
  local x, w = axis(geo.x, geo.width, area.x, area.width)
  local y, h = axis(geo.y, geo.height, area.y, area.height)
  return { x = x, y = y, width = w, height = h }
end

-- list: the clients gather may take, each with `here` (on the focused line)
-- -> { { id, geo, move } } for the shown floating ones a key brings back: on
-- the line, those not wholly inside area; elsewhere (another screen: ^W G),
-- every one but the sticky (that screen's pin board), with move = true (to
-- the focused line first)
function M.gather(list, area)
  local out = {}
  for _, r in ipairs(list) do
    if M.floating(r) and shown(r) and (r.here or not r.sticky) then
      if not r.here then
        out[#out + 1] = { id = r.id, geo = M.clamp(r.geo, r.bw or 0, area), move = true }
      elseif not M.inside(r.geo, r.bw or 0, area) then
        out[#out + 1] = { id = r.id, geo = M.clamp(r.geo, r.bw or 0, area), move = false }
      end
    end
  end
  return out
end

-- line: the clients on the line -> "show", ids when some are stashed (the
-- layer is hidden: bring them all back), else "hide", ids of its shown
-- floating clients; nil when there is nothing to do
function M.stash(line)
  local stashed, floating = {}, {}
  for _, r in ipairs(line) do
    if r.stashed then stashed[#stashed + 1] = r.id
    elseif M.floating(r) and shown(r) and not r.sticky then floating[#floating + 1] = r.id end
  end
  if #stashed > 0 then return "show", stashed end
  if #floating > 0 then return "hide", floating end
  return nil
end

return M
