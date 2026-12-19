-- vimado/modes/normal/repeat.lua — `.` repeats the last change (#194): an
-- operator with its motion, object or selection, a put or a join, from any
-- mode (vimado/modes/operate records it). {n}. replaces the change's count.
-- A repeated c launches again (vimado/insert); a repeated close asks again
-- (#595), its key the `.`. Pure.
local M = {}

function M.keys(cmd)
  return {
    ["."] = { function(ctx) return cmd.repeat_change(ctx.count, ctx.key) end, label = "repeat last change",
      doc = "repeat the last change (`3.`: with count 3); a visual change repeats on as many clients / lines; "
        .. "a repeated `c` launches again; a repeated close (`^W C`) of several clients asks again, `.` or `enter` runs it" },
  }
end

return M
