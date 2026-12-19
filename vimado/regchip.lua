-- vimado/regchip.lua — the bar's register chip (#596): while some register
-- holds a cut, hidden client, the held count and the first class glyphs,
-- `" 3 ◇▢◐ +1`. Gone when nothing is held. Pure; vimado/wibar.lua draws it on
-- the "vimado::registers" signal (vimado/modes/operate.lua), never by polling.
--
-- Look (proposed: neither the Bar nor the Modal card has one): manga an
-- outlined pocket, a 1px wibar-fg frame on the bar's own ground, so it never
-- reads as the inverted mode chip or a focused task; nahui a soft chip, a
-- surface-2 ground with 4px corners, the count in fg-1 and the glyphs in
-- fg-2. Neither takes the accent (the Bar card's accent budget).
local glyphs = require("vimado.glyphs")

local C = {}

-- class glyphs shown before "+n"
C.GLYPHS = 3

-- list: vimado/registers list() ({ { name, entry } }), hidden: id -> true for
-- the clients a cut hides now, classes: id -> class. -> nil when none is held,
-- else { count, glyphs = { glyph, ... } (at most C.GLYPHS), more }, each held
-- client once, in :registers order.
function C.state(list, hidden, classes)
  local seen, ids = {}, {}
  for _, r in ipairs(list or {}) do
    for _, id in ipairs(r.entry.ids) do
      if r.entry.cut[id] and hidden[id] and not seen[id] then
        seen[id] = true
        ids[#ids + 1] = id
      end
    end
  end
  if #ids == 0 then return nil end
  local out = {}
  for i = 1, math.min(#ids, C.GLYPHS) do out[i] = glyphs.app(classes[ids[i]]) end
  return { count = #ids, glyphs = out, more = #ids - #out }
end

-- st (C.state's) -> { mark, count, glyphs } as text: `"`, "3", "◇▢◐ +1"
function C.words(st)
  local g = table.concat(st.glyphs)
  if st.more > 0 then g = g .. " +" .. st.more end
  return { mark = '"', count = tostring(st.count), glyphs = g }
end

-- the chip's colours per skin: { mark, count, glyph, bg, frame?, radius }
-- (frame: manga's 1px outline; radius in 96-dpi px)
function C.style(skin, role)
  if skin == "manga" then
    return { mark = role.wibar_fg, count = role.wibar_fg, glyph = role.wibar_fg, bg = role.wibar_bg,
      frame = role.wibar_fg, radius = 0 }
  end
  return { mark = role.fg_3, count = role.fg_1, glyph = role.fg_2, bg = role.surface_2, radius = 4 }
end

return C
