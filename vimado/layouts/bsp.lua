-- vimado/layouts/bsp.lua — the awesome layout around vimado.bsp (#17). One tree
-- per tag (awesome arranges the screen's selected tag's layout over every
-- shown tiled client), keyed weakly; leaves are client ids (vimado.compat.client_id). Insertions split
-- the tag's last focused leaf: a new client already has the focus when its
-- arrange runs, so the focus is recorded only for clients the tree holds.
local bsp = require("vimado.bsp")
local cid = require("vimado.compat").client_id

local trees = setmetatable({}, { __mode = "k" })
local focused = setmetatable({}, { __mode = "k" })

local M = { name = "bsp" }

local function tag_of(c) return c.screen and c.screen.selected_tag end

local function note_focus(c)
  local t = tag_of(c)
  if t and trees[t] and bsp.has(trees[t], cid(c)) then focused[t] = cid(c) end
end

function M.arrange(p)
  local t = screen[p.screen].selected_tag
  if not t then return end
  local ids, by_id = {}, {}
  for i, c in ipairs(p.clients) do ids[i], by_id[cid(c)] = cid(c), c end
  local wa = p.workarea
  trees[t] = bsp.sync(trees[t], ids, focused[t], wa, t.master_width_factor)
  for id, r in pairs(bsp.rects(trees[t], wa, t.master_width_factor)) do
    p.geometries[by_id[id]] = r
  end
  if client.focus then note_focus(client.focus) end
end

-- swap.byidx / swap.bydirection reorder clients; the tree swaps leaves
function M.setup()
  client.connect_signal("focus", note_focus)
  client.connect_signal("swapped", function(c, other, is_source)
    local t = is_source and tag_of(c)
    if t and trees[t] then bsp.swap(trees[t], cid(c), cid(other)) end
  end)
end

return M
