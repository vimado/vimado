-- vimado/pictograms.lua — 28x28 outline pictograms for the layout switcher,
-- keyed by AwesomeWM layout .name. Pure data: { "rect", x, y, w, h } and
-- { "poly", x1, y1, x2, y2, ... } in a 28-unit box, stroked, never filled.
-- The same in both skins: eleven are the design system's SVGs (bsp is vimado's)
-- (components/LayoutSwitcher), on one grid: 2-unit margin and gaps, halves of 11.
local P = {}

P.size = 28

P.shapes = {
  -- one whole column between two the frame cuts, their outer edges open
  scroll = {
    { "rect", 8, 2, 12, 24 }, { "poly", 1, 2, 6, 2, 6, 26, 1, 26 },
    { "poly", 27, 2, 22, 2, 22, 26, 27, 26 },
  },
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
  -- awesome's own geometry where the layout is unmistakable: fairh at 3
  -- clients (fairv's mirror: split row on top); spiral and dwindle at 5, as
  -- at 4 they are the same partition. Quarters stay on whole units (4.5
  -- renders blurred); the split column gets the wider 5.
  fairh = {
    { "rect", 2, 2, 11, 11 }, { "rect", 15, 2, 11, 11 }, { "rect", 2, 15, 24, 11 },
  },
  spiral = {
    { "rect", 2, 2, 11, 24 }, { "rect", 15, 2, 11, 11 }, { "rect", 22, 15, 4, 11 },
    { "rect", 15, 21, 5, 5 }, { "rect", 15, 15, 5, 4 },
  },
  -- vimado's own (#17), not in the design's set: 5 clients, both halves split,
  -- the bottom right one again (a tree, which spiral and dwindle never draw)
  bsp = {
    { "rect", 2, 2, 11, 11 }, { "rect", 2, 15, 11, 11 }, { "rect", 15, 2, 11, 11 },
    { "rect", 15, 15, 5, 11 }, { "rect", 22, 15, 4, 11 },
  },
  dwindle = {
    { "rect", 2, 2, 11, 24 }, { "rect", 15, 2, 11, 11 }, { "rect", 15, 15, 4, 11 },
    { "rect", 21, 15, 5, 4 }, { "rect", 21, 21, 5, 5 },
  },
}

-- the switcher shows the config vocabulary: AwesomeWM's "fairv" is `fair`
local LABEL = { fairv = "fair" }
function P.label(name) return LABEL[name] or name end

return P
