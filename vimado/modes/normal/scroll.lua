-- vimado/modes/normal/scroll.lua — the scroll layout's view keys (#609, epic #593,
-- ADR 0027): under g, vim's nowrap view keys. gh / gl scroll one column toward
-- the strip's start / end ({n}gh: n columns; mirrored on manga's screen, the
-- strip's direction is the skin's), gs / ge put the cursor's word at the start /
-- end edge, gm centres it. They act only when the focused line's layout is
-- scroll, and move the view, never the document's cursor except to keep it on
-- screen. Column width is client mode's z H / z L (vimado/clientmode.lua). Pure.
local M = {}

function M.keys(cmd)
  local function scroll(dir)
    return function(ctx) cmd.scroll_view(dir * (ctx.count or 1)) end
  end
  local function align(where) return function() cmd.scroll_align(where) end end
  local ROW = "`gh` / `gl` / `gs` / `ge` / `gm`"
  local DOC = "scroll layout: scroll the strip one column toward its start / end (`{n}gh`: n columns), put the "
    .. "cursor's word at the start / end edge, centre it (no-op in other layouts; width: client mode `z H` / `z L`)"
  return {
    g = {
      h = { scroll(-1), label = "scroll strip to its start", description = "scroll the scroll layout's strip back",
        group = "scroll", row = ROW, doc = DOC },
      l = { scroll(1), label = "scroll strip to its end", description = "scroll the scroll layout's strip on",
        group = "scroll", row = ROW },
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
