-- vimado/edgetab.lua — the scroll layout's edge tabs (#610, ADR 0027, the
-- artifact's Layouts card, .wm-edge-tab): vimado's chrome at a screen edge with
-- hidden words. A tab is hit_min wide and runs the strip's height; it shows a
-- chevron pointing out, the next hidden word as a gutter piece and "+n", the
-- hidden words on that side. A tap scrolls one column that way. On a vertical
-- strip (#630) the tabs are the same turned 90 degrees: hit_min high, across
-- the strip's width at the top and bottom edges. Pure;
-- vimado/edgetabs.lua draws them, vimado/layouts/scroll.lua lays the strip out.
local minimap = require("vimado.minimap")

local M = {}

M.SIDES = { "before", "after" } -- in strip terms: toward its start, its end

-- the screen side a strip side sits on: the start is the left edge, the right
-- one for a right to left strip, the top one for a vertical strip (never
-- mirrored)
function M.screen_side(side, rtl, vertical)
  if vertical then return side == "before" and "top" or "bottom" end
  if side == "before" then return rtl and "right" or "left" end
  return rtl and "left" or "right"
end

local CHEVRONS = { left = "‹", right = "›", top = "⌃", bottom = "⌄" }

-- the chevron points out of the screen (--wm-chev-before / -after)
function M.chevron(side, rtl, vertical)
  return CHEVRONS[M.screen_side(side, rtl, vertical)]
end

-- a tap: one column toward that side (vimado/layouts/scroll.lua M.scroll's n)
function M.step(side) return side == "before" and -1 or 1 end

-- the tab's rect on `area` (the strip's area: the workarea), w px wide (w px
-- high, the area's width, when vertical)
function M.rect(area, side, rtl, w, vertical)
  if vertical then
    local y = side == "before" and area.y or area.y + area.height - w
    return { x = area.x, y = y, width = area.width, height = w }
  end
  local x = M.screen_side(side, rtl) == "left" and area.x or area.x + area.width - w
  return { x = x, y = area.y, width = w, height = area.height }
end

-- view: vimado.scroller.layout's out; words: { [id] = { class, label?, agent?,
-- urgent?, marked?, frozen? } }; first: the line's first id (the master's
-- apex dot) -> { before = tab?, after = tab? }, a tab { side, count, cell }:
-- the cell is a minimap piece for the nearest hidden word. No tab on a side
-- with nothing beyond it, nor when `edge` is "cut" (the screen edge cuts)
function M.tabs(view, words, first, edge)
  local out = {}
  if edge == "cut" then return out end
  for _, side in ipairs(M.SIDES) do
    local ids = view[side] or {}
    if #ids > 0 then
      local w = words[ids[1]] or {}
      local cell = minimap.row({ {
        id = ids[1], class = w.class, label = w.label, agent = w.agent,
        urgent = w.urgent, marked = w.marked, frozen = w.frozen,
      } }, nil, 1).cells[1]
      cell.master = ids[1] == first
      out[side] = { side = side, count = #ids, cell = cell }
    end
  end
  return out
end

-- a tab as a string: an equal key draws the same tab
function M.key(tab)
  if not tab then return "" end
  local c = tab.cell
  return table.concat({ tab.side, tab.count, c.text, c.mark or "", c.state or "",
    (c.master and "m" or "") .. (c.frozen and "f" or "") }, "\0")
end

-- a tab as words for the MCP widget tree: "‹ k +2" (labels and initials only)
function M.text(tab, rtl, vertical)
  local c = tab.cell
  return ("%s %s +%d"):format(M.chevron(tab.side, rtl, vertical), c.mark and c.text .. "/" .. c.mark or c.text, tab.count)
end

-- the ids on screen, as a set, for the gutter's viewport mark: nil when every
-- word shows (nothing changes for a line whose words all fit)
function M.shown(view)
  if #(view.before or {}) == 0 and #(view.after or {}) == 0 then return nil end
  local set = {}
  for id in pairs(view.rects or {}) do set[id] = true end
  return set
end

return M
