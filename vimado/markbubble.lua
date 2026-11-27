-- vimado/markbubble.lua — the letter-mark bubble (#164): a small chip with the
-- client's mark letters, task-mark ring on surface-3. Manga's is square, nahui's
-- rounded. Hidden while the client has no mark. Runtime: requires wibox.
-- template() is a widget template (a table, so each tasklist entry gets its own
-- copy); set(root, letters) updates the copy inside `root`.
local wibox = require("wibox")
local gears = require("gears")
local palette = require("vimado.palette")

local B = {}

function B.template()
  local shape = palette.skin == "nahui" and gears.shape.rounded_rect or gears.shape.rectangle
  return {
    {
      {
        { id = "mark_text", font = palette.fonts.mono_xs, align = "center", widget = wibox.widget.textbox },
        left = palette.dpx(4), right = palette.dpx(4), widget = wibox.container.margin,
      },
      bg = palette.role.surface_3, shape = shape,
      shape_border_width = palette.dpx(1), shape_border_color = palette.role.task_mark,
      widget = wibox.container.background,
    },
    id = "mark", valign = "center", visible = false, widget = wibox.container.place,
  }
end

-- show `letters` (a string) in the bubble inside `root`, or hide it for nil / ""
function B.set(root, letters)
  local chip = root:get_children_by_id("mark")[1]
  local text = root:get_children_by_id("mark_text")[1]
  local on = letters ~= nil and letters ~= ""
  chip.visible = on
  text.markup = on and ("<span foreground='" .. palette.role.task_mark .. "'>" .. letters .. "</span>") or ""
end

return B
