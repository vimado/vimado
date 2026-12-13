-- vimado/bsp.lua — binary space partitioning (#17): a tree per line whose
-- leaves are window ids. A new window splits the last focused leaf along its
-- longer side, new one second (right / below); a closed window's sibling takes
-- its parent's whole space; a swap exchanges two leaves' ids. The root split
-- follows the line's master width, inner splits halve. Pure;
-- vimado/layouts/bsp.lua is the awesome layout around it.
local M = {}

local MIN, MAX = 0.05, 0.95

local function clamp(r) return math.max(MIN, math.min(MAX, r or 0.5)) end

-- the tree without the leaves `keep` lacks (nil when none is left)
local function prune(node, keep)
  if not node then return nil end
  if node.id then return keep[node.id] and node or nil end
  local a, b = prune(node.a, keep), prune(node.b, keep)
  if a and b then return { dir = node.dir, a = a, b = b } end
  return a or b
end

local function last_leaf(node)
  while not node.id do node = node.b end
  return node.id
end

-- node with leaf `at` replaced by a split of it and `id`
local function split(node, at, id, dir)
  if node.id then
    if node.id ~= at then return node end
    return { dir = dir, a = node, b = { id = id } }
  end
  return { dir = node.dir, a = split(node.a, at, id, dir), b = split(node.b, at, id, dir) }
end

local function place(node, x, y, w, h, ratio, out)
  if node.id then
    out[node.id] = { x = x, y = y, width = w, height = h }
    return out
  end
  if node.dir == "v" then
    local wa = math.floor(w * ratio + 0.5)
    place(node.a, x, y, wa, h, 0.5, out)
    place(node.b, x + wa, y, w - wa, h, 0.5, out)
  else
    local ha = math.floor(h * ratio + 0.5)
    place(node.a, x, y, w, ha, 0.5, out)
    place(node.b, x, y + ha, w, h - ha, 0.5, out)
  end
  return out
end

-- tree, area {x, y, width, height}, root ratio -> { [id] = rect }; the rects
-- tile the area exactly (whole px)
function M.rects(tree, area, root_ratio)
  if not tree then return {} end
  return place(tree, area.x, area.y, area.width, area.height, clamp(root_ratio), {})
end

function M.ids(tree, out)
  out = out or {}
  if not tree then return out end
  if tree.id then out[tree.id] = true return out end
  M.ids(tree.a, out)
  M.ids(tree.b, out)
  return out
end

function M.has(tree, id) return id ~= nil and M.ids(tree)[id] == true end

-- the tree for the windows `ids` now shown: gone leaves dropped, new ids
-- (in order) inserted at `focus` (else the last leaf), each next one at the
-- one before it
function M.sync(tree, ids, focus, area, root_ratio)
  local keep = {}
  for _, id in ipairs(ids) do keep[id] = true end
  tree = prune(tree, keep)
  local have = M.ids(tree)
  local at = have[focus] and focus or nil
  for _, id in ipairs(ids) do
    if not have[id] then
      if not tree then
        tree = { id = id }
      else
        at = at or last_leaf(tree)
        local r = M.rects(tree, area, root_ratio)[at]
        tree = split(tree, at, id, r.width >= r.height and "v" or "h")
      end
      have[id], at = true, id
    end
  end
  return tree
end

-- leaves `a` and `b` exchange places (in place; either missing: no-op)
function M.swap(tree, a, b)
  local la, lb
  local function find(node)
    if not node then return end
    if node.id then
      if node.id == a then la = node elseif node.id == b then lb = node end
      return
    end
    find(node.a)
    find(node.b)
  end
  find(tree)
  if la and lb then la.id, lb.id = b, a end
  return tree
end

return M
