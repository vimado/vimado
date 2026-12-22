-- vimado/wibar_gradient.lua — the bar's top-edge gradient (vivid's vital taskbar,
-- #158). Pure: returns stops over the bar height; wibar.lua paints them.
-- vital faded the body to transparent too; vimado can't count on a compositor
-- (picom is opt-in), so the body stays opaque. Positions are vital's 0 / .12 / .20.
local G = {}

G.EDGE_SOLID = 0.12 -- fraction of the bar height drawn in wibar_edge
G.EDGE_FADE  = 0.20 -- ... by which it has blended into wibar_bg

-- Stops { { pos, "#rrggbb" }, ... } for a theme's roles, or nil when the bar
-- stays flat: the theme's wibar_edge is its wibar_bg (every theme but vivid,
-- aero and vaporwave; the token says whether the theme has a gradient), or either
-- colour is not a plain #rrggbb. body_role names the body: wibar_bg for the
-- top bar (default), aux_bg for the sidebar.
function G.stops(role, body_role)
  local edge, body = role.wibar_edge, role[body_role or "wibar_bg"]
  if type(edge) ~= "string" or type(body) ~= "string" or edge == role.wibar_bg then return nil end
  return G.edge_stops(edge, body)
end

-- the same stops for any edge colour (the focused screen's accent, #519)
function G.edge_stops(edge, body)
  return {
    { 0, edge }, { G.EDGE_SOLID, edge }, { G.EDGE_FADE, body }, { 1, body },
  }
end

-- A rule along the bottom instead (manga's mode edge, #518): `body` down to
-- 1 - frac of the height, then `color`; nil for frac outside (0, 1).
function G.rule_stops(color, body, frac)
  if not (frac > 0 and frac < 1) then return nil end
  return {
    { 0, body }, { 1 - frac, body }, { 1 - frac, color }, { 1, color },
  }
end

return G
