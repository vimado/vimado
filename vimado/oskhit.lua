-- vimado/oskhit.lua — is a pointer press over a shown on-screen keyboard (#805)?
-- The command palette's outside-press grab (#763) must not close it there, and
-- a tap on vimado's own keyboard (#464) must be fed to it by hand, since the grab
-- sees no widget events. Boxes are the keyboards' screen rectangles,
-- { x, y, width, height }; a caller may hang its own field on one (`kind`, the
-- #805 code's oskbar | ext). Right and bottom edges are outside, like a wibox's
-- own hit test. Pure.
local M = {}

-- the first box holding (x, y), or nil; nil boxes, nil coordinates and an empty
-- list are no keyboard
function M.over(boxes, x, y)
  if not boxes or x == nil or y == nil then return nil end
  for _, b in ipairs(boxes) do
    if x >= b.x and y >= b.y and x < b.x + b.width and y < b.y + b.height then return b end
  end
  return nil
end

return M
