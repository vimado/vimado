-- vimado/modes/normal/scroll.lua — the scroll layout's view keys (#609, epic #593,
-- ADR 0027): under g, vim's nowrap view keys. gh / gl scroll one column toward
-- the strip's start / end ({n}gh: n columns; the start is the left edge in
-- both skins), gk / gj one row up / down a portrait screen's vertical strip
-- (#630, top to bottom in both skins); each pair acts on its own axis only.
-- gs / ge put the cursor's word at the start / end edge, gm centres it, on
-- either axis. They act only when the focused line's layout is scroll, and
-- move the view, never the document's cursor except to keep it on screen.
-- Column width is client mode's z H / z L, a row's height also z K / z J
-- (vimado/clientmode.lua). Pure.
local M = {}

function M.keys(cmd)
  local function scroll(dir, axis)
    return function(ctx) cmd.scroll_view(dir * (ctx.count or 1), axis) end
  end
  local function align(where) return function() cmd.scroll_align(where) end end
  local ROW = "`gh` / `gl` / `gk` / `gj` / `gs` / `ge` / `gm`"
  local DOC = "scroll layout: scroll the strip one column left / right (`{n}gh`: n columns), one row up / down "
    .. "on a portrait screen's vertical strip (`{n}gk`: n rows), put the cursor's word at the start / end edge, "
    .. "centre it (no-op in other layouts; width: client mode `z H` / `z L`, a row's height also `z K` / `z J`)"
  return {
    g = {
      h = { scroll(-1, "horizontal"), label = "scroll strip to its start",
        description = "scroll the scroll layout's strip back", group = "scroll", row = ROW, doc = DOC },
      l = { scroll(1, "horizontal"), label = "scroll strip to its end",
        description = "scroll the scroll layout's strip on", group = "scroll", row = ROW },
      k = { scroll(-1, "vertical"), label = "scroll strip up",
        description = "scroll the vertical strip one row up", group = "scroll", row = ROW },
      j = { scroll(1, "vertical"), label = "scroll strip down",
        description = "scroll the vertical strip one row down", group = "scroll", row = ROW },
      s = { align("start"), label = "word at start edge", description = "put the word at the strip's start edge",
        group = "scroll", row = ROW },
      e = { align("end"), label = "word at end edge", description = "put the word at the strip's end edge",
        group = "scroll", row = ROW },
      m = { align("centre"), label = "centre word", description = "centre the word in the scroll layout",
        group = "scroll", row = ROW },
    },
  }
end

return M
