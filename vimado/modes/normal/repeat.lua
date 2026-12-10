-- vimado/modes/normal/repeat.lua — `.` repeats the last change (#194): an
-- operator with its motion, object or selection, a put or a join, from any
-- mode (vimado/modes/operate records it). {n}. replaces the change's count.
-- A repeated c launches again (vimado/insert). Pure.
local M = {}

function M.keys(cmd)
  return {
    ["."] = { function(ctx) return cmd.repeat_change(ctx.count) end, label = "repeat last change",
      doc = "repeat the last change (`3.`: with count 3); a visual change repeats on as many clients / lines; "
        .. "a repeated `c` launches again" },
  }
end

return M
