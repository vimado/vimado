-- vimado/markbubble.lua — the letter-mark bubble (#164): a small chip with the
-- client's mark letters, fg-1 on surface-3 in a task-mark ring (text never takes
-- task-mark), square in both skins. Hidden while the client has no mark.
-- Runtime: requires wibox.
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
  return {
    {
      {
        { id = "mark_text", font = palette.fonts.mark, [compat.ALIGN] = "center", widget = wibox.widget.textbox },
        left = palette.px(3), right = palette.px(3), widget = wibox.container.margin,
      },
      bg = palette.role.surface_3, shape = gears.shape.rectangle, forced_height = palette.px(14),
      [compat.BORDER_W] = palette.dpx(1), [compat.BORDER_C] = palette.role.task_mark,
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
  -- one letter is narrower than the chip's 14px minimum: 8px + the 3px paddings
  text.forced_width = on and #letters == 1 and palette.px(8) or nil
  text.markup = on and ("<span font_weight='700' foreground='" .. palette.role.fg_1 .. "'>" .. letters .. "</span>") or ""
end

-- the pick list (#330): while normal mode's `'` waits for a letter, a small box
-- on the focused screen lists the marks and their lines. rows() -> marks:rows
-- output for the focused screen's document (vimado/modes/cmd.lua). Hidden when
-- the letter is typed, the key is cancelled or the mode exits (vimado::modal).
function B.list_setup(rows)
  local tb = wibox.widget{ font = palette.fonts.mono_sm, valign = "top", widget = wibox.widget.textbox }
  local box = wibox{
    visible = false, ontop = true, type = "dock", bg = palette.role.surface_3, fg = palette.role.fg_1,
    -- the ring is a container's: a wibox ignores shape_border_*
    widget = wibox.widget{
      { tb, left = palette.px(12), right = palette.px(12), top = palette.px(8),
        bottom = palette.px(8), widget = wibox.container.margin },
      shape = gears.shape.rectangle,
      [compat.BORDER_W] = palette.dpx(1), [compat.BORDER_C] = palette.role.task_mark,
      widget = wibox.container.background,
    },
  }
  local function show()
    local list = rows()
    local out = {}
    for i, r in ipairs(list) do
      out[i] = ui.esc(r.letter) .. "  <span foreground='" .. palette.role.fg_2 .. "'>" .. r.line .. "</span>"
        .. (r.label ~= "" and ("  " .. ui.esc(r.label)) or "")
    end
    if #out == 0 then out[1] = "<span foreground='" .. palette.role.fg_2 .. "'>" .. T("mark_none") .. "</span>" end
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
