-- vimado/wibar_gradient.lua — the bar's top-edge gradient (vivid's vital taskbar,
-- #158). Pure: returns stops over the bar height; wibar.lua paints them.
-- vital faded the body to transparent too; vimado can't count on a compositor
-- (picom is opt-in), so the body stays opaque. Positions are vital's 0 / .12 / .20.
local G = {}

G.EDGE_SOLID = 0.12 -- fraction of the bar height drawn in wibar_edge
G.EDGE_FADE  = 0.20 -- ... by which it has blended into wibar_bg

-- Stops { { pos, "#rrggbb" }, ... } for a theme's roles, or nil when the bar
-- stays flat: the theme's wibar_edge is its wibar_bg (every theme but the
-- forest ones), or either is not a plain #rrggbb.
function G.stops(role)
  local edge, body = role.wibar_edge, role.wibar_bg
  if type(edge) ~= "string" or type(body) ~= "string" or edge == body then return nil end
  return {
    { 0, edge }, { G.EDGE_SOLID, edge }, { G.EDGE_FADE, body }, { 1, body },
  }
end

return G
