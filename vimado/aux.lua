-- vimado/aux.lua — aux side wibar variant for a screen size. Pure.
-- Mirrors the mockup's @container awm queries (styles.css): the bar is a
-- 32px left column, compacted by screen height, and a bottom row in portrait.
local A = {}

function A.mode(w, h)
  if h > w then
    return { orient = "horizontal", compact = false, names = true, sys = true }
  end
  return {
    orient  = "vertical",
    compact = h < 860,
    names   = h >= 720,
    sys     = h >= 540,
  }
end

return A
