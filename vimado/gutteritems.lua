-- vimado/gutteritems.lua — the bar's items that move into the gutter while it
-- shows (#766, BarSpace 1A): the launcher in the corner (#790), the palette / osk
-- buttons, the keyboard-layout cell, the tray and the clock at the foot. An
-- item moves only while both `wibar.*` and `gutter_sections` list it, so a
-- user who drops one from either keeps it where they put it (a tray left out
-- of the bar for another tray program never comes back in the gutter). Pure.
local M = {}

-- the movable ids, in the foot's top-to-bottom order after the head's launcher
M.IDS = { "launcher", "palette", "osk", "kbd", "tray", "clock" }
local MOVABLE = {}
for _, id in ipairs(M.IDS) do MOVABLE[id] = true end

function M.movable(id) return MOVABLE[id] == true end

-- wibar (the merged knob), sections (gutter_sections), orient (vimado.aux
-- mode's) -> the set of ids that sit in the gutter while it shows. The
-- portrait gutter (a bottom row) keeps them in the bar: the card draws the
-- side gutter only.
function M.moved(wibar, sections, orient)
  local out = {}
  if orient == "horizontal" then return out end
  local bar = {}
  for _, side in ipairs{ "left", "center", "right" } do
    for _, v in ipairs(wibar[side] or {}) do
      if type(v) == "string" then bar[v] = true end
    end
  end
  for _, v in ipairs(sections or {}) do
    if MOVABLE[v] and bar[v] then out[v] = true end
  end
  return out
end

-- the moved id the corner draws, never a gutter block (#790)
M.CORNER = "launcher"

-- aux.sections' head or tail list -> the same with each run of moved ids
-- folded into one block { block = { id, ... }, i } (i: the run's first
-- knob index); movable ids not in `moved` drop out (they stay in the bar),
-- and so does the corner's launcher
function M.blocks(secs, moved)
  local out, run = {}, nil
  for _, sec in ipairs(secs) do
    if sec.id and MOVABLE[sec.id] then
      if moved[sec.id] and sec.id ~= M.CORNER then
        if not run then
          run = { block = {}, i = sec.i }
          out[#out + 1] = run
        end
        run.block[#run.block + 1] = sec.id
      end
    else
      run = nil
      out[#out + 1] = sec
    end
  end
  return out
end

-- whether the bar hides its `id` cell: the gutter on s shows and holds it
-- (items: the set the gutter built, nil before it did)
function M.in_gutter(shown, items, id)
  return shown == true and items ~= nil and items[id] == true
end

-- the corner (#790, FullGutter 1A): the side gutter's head, gutter-wide and
-- bar-high with the launcher's mark, drawn as the bar's outer cell while the
-- gutter shows and holds the launcher (items: the set the gutter built, nil
-- before it did; orient: vimado.aux mode's). Else the bar's own launcher keeps
-- the corner: the hidden gutter, the portrait row, a launcher left out of
-- gutter_sections.
function M.corner(shown, items, orient)
  return shown == true and items ~= nil and items[M.CORNER] == true and orient == "vertical"
end

-- the launcher mark's ground (#797): manga follows the line's ink, like
-- the bar's launcher; nahui's mark is an accent hairline on the corner's own
-- ground, so it takes none.
function M.mark_ground(skin, ink)
  if skin == "manga" then return ink end
  return nil
end

-- the systray's look (4.3 keeps it in module globals, one for every systray
-- widget): while it sits in the shown gutter one centred column of 16px
-- icons, 4px apart, on the gutter's ground (aux_bg); else `bar`'s, the look
-- the bar had ({ horizontal, base_size, spacing, bg }). px: 96-dpi px -> px.
function M.tray_look(in_gutter, aux_bg, bar, px)
  if in_gutter then
    return { horizontal = false, base_size = px(16), spacing = px(4), bg = aux_bg }
  end
  return { horizontal = bar.horizontal, base_size = bar.base_size, spacing = bar.spacing, bg = bar.bg }
end

-- the manga clock block's side padding: 7px as drawn, giving way (to 1px)
-- when the gutter's room `avail` is narrower than the digits plus 14px
function M.clock_pad(avail, text_w)
  local p = math.floor(((avail or 0) - (text_w or 0)) / 2)
  if p > 7 then return 7 end
  if p < 1 then return 1 end
  return p
end

-- nahui's bar compaction while the gutter shows (#769, BarSpace 4A): the
-- gutter's sys section replaces the bar's `sys` cell, the "Mod+r launcher"
-- hint is one glyph, side padding 8 -> 6px and gaps 4 -> 2px. The gutter
-- hidden: today's bar.
M.TIGHT = { pad = 6, gap = 2 }

-- aux.sections' head and tail lists -> whether the gutter draws the sys
-- section (it drops on a short screen, or when gutter_sections omits it)
function M.holds_sys(head, tail)
  for _, list in ipairs{ head or {}, tail or {} } do
    for _, sec in ipairs(list) do
      if sec.id == "sys" then return true end
    end
  end
  return false
end

-- whether nahui's bar drops its `sys` cell: the shown gutter holds it
function M.sys_gone(shown, holds_sys)
  return shown == true and holds_sys == true
end

-- whether the bar takes the tighter cells: the gutter on its screen shows
function M.compact(shown) return shown == true end

-- n: the loose side padding / gap (px) -> the tight one while compact
function M.fit(compact, n)
  if not compact then return n end
  if n == 8 then return M.TIGHT.pad end
  if n == 4 then return M.TIGHT.gap end
  return n
end

return M
