-- vimado/palettebody.lua — the palette body's lines as one canvas paints them
-- (#578): section titles, rows and the group breaks, scrolled so the
-- selection shows, stacked into y offsets, the line under a pointer, and the
-- card kept inside the workarea.
-- Pure; vimado/cmdpalette.lua measures the heights and paints.
local M = {}

-- groups ({ title, note?, items }) -> lines, the selection's line, row count.
-- A line is { sep = true } (between groups), { group = g } or { it = item,
-- index = n } (n counts rows across the groups, as the selection does).
function M.lines(groups, sel)
  local lines, sel_line, n = {}, 1, 0
  for gi, g in ipairs(groups) do
    if gi > 1 then lines[#lines + 1] = { sep = true } end
    lines[#lines + 1] = { group = g }
    for _, it in ipairs(g.items) do
      n = n + 1
      lines[#lines + 1] = { it = it, index = n }
      if n == sel then sel_line = #lines end
    end
  end
  return lines, sel_line, n
end

-- the first line shown, `shown` lines a screen, so sel_line stays on it: one
-- line of context above when scrolling up (its section title), none below
function M.scroll(top, sel_line, shown)
  if sel_line < top then top = math.max(1, sel_line - 1) end
  if sel_line >= top + shown then top = sel_line - shown + 1 end
  return top
end

-- lines top .. top + shown - 1 stacked from y 0: height(line) -> px.
-- -> { { line, y, h } ... }, total height
function M.place(lines, top, shown, height)
  local out, y = {}, 0
  for i = top, math.min(#lines, top + shown - 1) do
    local h = height(lines[i])
    out[#out + 1] = { line = lines[i], y = y, h = h }
    y = y + h
  end
  return out, y
end

-- how many lines to show when a card `height` tall outgrows `room`: `shown`
-- less the overflow in lines of at least `step` px, at least one
function M.fewer(shown, height, room, step)
  if height <= room then return shown end
  return math.max(1, shown - math.ceil((height - room) / step))
end

-- the card's top in an area { y, height }: centred when it opens (y nil), then
-- where it was, so the search box stays put while typing changes the list. A
-- list that grew past the area's bottom (the app scan landing, taller rows
-- scrolled in) moves it up. Whole px: manga's 1.5px rules make heights fractional
function M.top(y, height, area)
  y = y or area.y + math.floor((area.height - height) / 2)
  return math.max(area.y, math.min(y, math.floor(area.y + area.height - height)))
end

-- the placed entry under y, nil outside them
function M.hit(placed, y)
  for _, p in ipairs(placed) do
    if y >= p.y and y < p.y + p.h then return p end
  end
end

return M
