-- vimado/markbubble.lua — the letter-mark bubble (#164): a small chip with the
-- client's mark letters, task-mark ring on surface-3. Manga's is square, nahui's
-- rounded. Hidden while the client has no mark. Runtime: requires wibox.
-- template() is a widget template (a table, so each tasklist entry gets its own
-- copy); set(root, letters) updates the copy inside `root`.
local wibox = require("wibox")
local T = require("vimado.skin").t
local gears = require("gears")
local palette = require("vimado.palette")
local ui = require("vimado.ui")
local compat = require("vimado.compat")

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

-- the pick list (#330): while normal mode's `'` waits for a letter, a small box
-- on the focused screen lists the marks and their lines. rows() -> marks:rows
-- output for the focused screen's document (vimado/modes/cmd.lua). Hidden when
-- the letter is typed, the key is cancelled or the mode exits (vimado::modal).
function B.list_setup(rows)
  local tb = wibox.widget{ font = palette.fonts.mono_sm, valign = "top", widget = wibox.widget.textbox }
  local box = wibox{
    visible = false, ontop = true, type = "dock", bg = palette.role.surface_3, fg = palette.paper,
    shape_border_width = palette.dpx(1), shape_border_color = palette.role.task_mark,
    widget = wibox.widget{ tb, left = palette.px(12), right = palette.px(12), top = palette.px(8),
                           bottom = palette.px(8), widget = wibox.container.margin },
  }
  local function show()
    local list = rows()
    local out = {}
    for i, r in ipairs(list) do
      out[i] = "<span foreground='" .. palette.role.task_mark .. "'>" .. ui.esc(r.letter) .. "</span>"
        .. "  <span foreground='" .. palette.ink_4 .. "'>" .. r.line .. "</span>"
        .. (r.label ~= "" and ("  " .. ui.esc(r.label)) or "")
    end
    if #out == 0 then out[1] = "<span foreground='" .. palette.ink_4 .. "'>" .. T("mark_none") .. "</span>" end
    tb.markup = table.concat(out, "\n")
    local s = require("awful").screen.focused()
    local wa = s.workarea
    local room = wa.width - 2 * palette.metrics.gap_outer
    local w, h = compat.fit({ screen = s, dpi = s.dpi }, box.widget, room, wa.height)
    box.screen = s
    box.width, box.height = math.max(1, w), math.max(1, h)
    box.x = wa.x + math.floor((wa.width - box.width) / 2)
    box.y = wa.y + math.floor((wa.height - box.height) / 2)
    box.visible = true
  end
  awesome.connect_signal("vimado::modal", function(ev, info)
    if ev ~= "exit" and info and info.mode == "normal" and info.pending == "'" then
      if not box.visible then show() end
    elseif box.visible then
      box.visible = false
    end
  end)
end

return B
