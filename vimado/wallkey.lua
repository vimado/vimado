-- vimado/wallkey.lua — what a screen's wallpaper surface is painted from, as one
-- string (#524): vimado/wallpaper.lua repaints only when it changes. Setting a
-- wallpaper is dear on awesome 4.3: every visible drawable repaints in full on
-- `wallpaper_changed`. The corner stamp is no input: it names the line, so it
-- lives in its own wibox and the surface stays the same across a tag switch.
-- Nor is the SFX word's Japanese line, in the line's ink: its own wibox too, so
-- an ink change keeps the surface (#787); the full mode paints it in paper, on
-- the surface.
-- Pure.
local K = {}

-- o: { skin, x, y, w, h (the screen), root_w, root_h, text, jp, ink_print };
-- wall: vimado/wallpaper.lua's `wall`. List every input render()
-- reads: one left out shows a stale wallpaper. Palette roles are no input,
-- a theme changes only on restart.
function K.key(o, wall)
  local parts = { o.skin, o.x, o.y, o.w, o.h, o.root_w, o.root_h, wall.mode, wall.image or "", wall.slot or "",
    wall.stock and "stock" or "" }
  local function add(v) parts[#parts + 1] = tostring(v) end
  -- nahui paints its picture in its own colours, full bleed, with no words
  if o.skin ~= "nahui" then
    add(wall.aux and true or false)
    add(wall.gutter_w or 0) -- the desk's inset (#721)
    add(wall.zen and true or false)
    add(o.ink_print and true or false)
    add(o.text or "")
    if wall.mode == "full" then add(o.jp or "") end
    -- the panel's caption names the line ("fig. 02 · desk")
    if wall.mode == "panel" then
      add(wall.tag or 0)
      add(wall.custom and true or false)
    end
  end
  return table.concat(parts, "\0")
end

return K
