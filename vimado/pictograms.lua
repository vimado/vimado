-- vimado/pictograms.lua — 28x28 outline pictograms for the layout switcher,
-- keyed by AwesomeWM layout .name. Pure data: { "rect", x, y, w, h } and
-- { "poly", x1, y1, x2, y2, ... } in a 28-unit box, stroked, never filled.
-- The same in both skins (components/LayoutSwitcher). tile..floating are the
-- design system's SVGs; fairh, spiral and dwindle are NOT in the spec's
-- preview and are derived here (see the PR).
local P = {}

P.size = 28

P.shapes = {
  tile = {
    { "rect", 2, 2, 14, 24 }, { "rect", 18, 2, 8, 11 }, { "rect", 18, 15, 8, 11 },
  },
  tileleft = {
    { "rect", 2, 2, 8, 11 }, { "rect", 2, 15, 8, 11 }, { "rect", 12, 2, 14, 24 },
  },
  tilebottom = {
    { "rect", 2, 2, 24, 14 }, { "rect", 2, 18, 11, 8 }, { "rect", 15, 18, 11, 8 },
  },
  fairv = {
    { "rect", 2, 2, 11, 11 }, { "rect", 15, 2, 11, 11 },
    { "rect", 2, 15, 11, 11 }, { "rect", 15, 15, 11, 11 },
  },
  max = { { "rect", 2, 2, 24, 24 } },
  fullscreen = {
    { "rect", 2, 2, 24, 24 },
    { "poly", 6, 10, 6, 6, 10, 6 }, { "poly", 22, 10, 22, 6, 18, 6 },
    { "poly", 6, 18, 6, 22, 10, 22 }, { "poly", 22, 18, 22, 22, 18, 22 },
  },
  floating = { { "rect", 3, 6, 14, 12 }, { "rect", 11, 11, 14, 12 } },
  -- derived, not in the spec: fairh = fair's rows; spiral and dwindle share
  -- the halving partition and differ in the order the last cell is split
  fairh = {
    { "rect", 2, 2, 24, 6 }, { "rect", 2, 11, 24, 6 }, { "rect", 2, 20, 24, 6 },
  },
  spiral = {
    { "rect", 2, 2, 11, 24 }, { "rect", 15, 2, 11, 11 },
    { "rect", 22, 15, 4, 11 }, { "rect", 15, 15, 5, 11 },
  },
  dwindle = {
    { "rect", 2, 2, 11, 24 }, { "rect", 15, 2, 11, 11 },
    { "rect", 15, 15, 5, 11 }, { "rect", 22, 15, 4, 11 },
  },
}

-- the switcher shows the config vocabulary: AwesomeWM's "fairv" is `fair`
local LABEL = { fairv = "fair" }
function P.label(name) return LABEL[name] or name end

return P
