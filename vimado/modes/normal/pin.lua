-- vimado/modes/normal/pin.lua — pin and unpin as document verbs (#737, epic
-- #731). ^W P{motion} pins the clients a motion or text object covers (they
-- leave the line's words for the pin board: sticky), ^W PP the cursor line,
-- as ^W C{motion} / ^W CC close (#595). ^W U unpins the focused sticky
-- client: it lands after the cursor's word on the cursor line, as `a` places
-- a launch. Both go through vimado/modes/operate, so `u` undoes them and `.`
-- repeats them. Under <C-w> beside the float layer's ^W s / S (#736), which
-- step through the pin board; P and U were free there (^W p is pointer
-- mode). Pure.
local normal = require("vimado.modes.normal")

local M = {}

function M.keys(cmd, shared)
  local function pin(how, ctx) return cmd.operate("pin", how, nil, ctx and ctx.key) end
  local P = normal.motion_keys(function(name, count, arg, ctx)
    return pin({ motion = name, count = count, arg = arg }, ctx)
  end, shared)
  normal.merge(P, normal.object_keys(function(name, count, ctx)
    return pin({ object = name, count = count }, ctx)
  end))
  P.label = "pin over"
  P.P = { function(ctx) return pin({ line = true, count = ctx.count }, ctx) end, label = "pin line" }
  P.patterns = P.patterns or {}
  table.insert(P.patterns, { ".*", function() end })
  -- docs/KEYBINDINGS.md's rows (bin/gen-keys.lua, #272): the first key holds the doc
  local ROW = "`^W` `P{motion}` / `^W` `PP` / `^W` `U`"
  P.row, P.P.row = ROW, ROW
  P.doc = "pin the clients a motion or text object covers (`^W P iw` the focused client, `^W P ip` the "
    .. "paragraph's), `^W PP` the cursor line (`{n}`: n lines): they leave the line's words for the pin board "
    .. "(sticky, on every line; `^W s` steps through them) / unpin the focused sticky client: it lands after the "
    .. "cursor's word on the line, as `a` places a launch. `u` undoes both, `.` repeats them"
  return { ["Control+w"] = {
    P = P,
    U = { function() return cmd.operate("unpin", {}) end, label = "unpin client", row = ROW },
  } }
end

return M
