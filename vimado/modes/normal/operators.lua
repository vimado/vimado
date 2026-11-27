-- vimado/modes/normal/operators.lua — vim's operators over clients (#191, ADR
-- 0012): d{motion} / dd / x cut (the clients hide in a register), y{motion}
-- / yy copy, c{motion} / cc change (a cut, then #192's launch into the gap), p / P put,
-- J joins, "{a-z} names the register. Each runs cmd.operate(op, how,
-- register) and returns its undo closure for u. Pure.
--
-- For #194's `.`: every change leaves shared.change = { op, how, register }
-- (yanks don't); replaying cmd.operate(change.op, change.how, change.register)
-- repeats it.
local normal = require("vimado.modes.normal")

local M = {}

-- operator key -> cmd.operate's op, and its keyhint label
M.OPERATORS = {
  d = { op = "cut", label = "cut" },
  y = { op = "yank", label = "copy" },
  c = { op = "change", label = "change" },
}

-- the register a key sequence names: '"' then a letter, else nil (unnamed)
function M.register(keys)
  for i, k in ipairs(keys or {}) do
    if k == '"' and keys[i + 1] and keys[i + 1]:match("^%a$") then return keys[i + 1] end
  end
  return nil
end

function M.keys(cmd, shared)
  local function run(op, how, ctx)
    local reg = M.register(ctx and ctx.keys)
    local undo = cmd.operate(op, how, reg)
    -- only a change that happened is worth repeating
    if undo and op ~= "yank" then shared.change = { op = op, how = how, register = reg } end
    return undo
  end

  -- an unbound key cancels an operator, as in vim, instead of dropping to
  -- the parent table and running there (dx isn't x; "aj isn't register j).
  -- The last pattern, not "*": modal tries exact keys and patterns first,
  -- so the motion pattern %* (d*) still wins. A count goes first: 3dj,
  -- 3"ayy (d3j cancels at the 3).
  local function cancelling(kt)
    kt.patterns = kt.patterns or {}
    table.insert(kt.patterns, { ".*", function() end })
    return kt
  end

  -- d / y / c: an operator-pending table of every motion and text object,
  -- plus the doubled key for whole lines (dd)
  local function pending(key, op, label)
    local kt = normal.motion_keys(function(name, count, arg, ctx)
      return run(op, { motion = name, count = count, arg = arg }, ctx)
    end, shared)
    normal.merge(kt, normal.object_keys(function(name, count, ctx)
      return run(op, { object = name, count = count }, ctx)
    end))
    kt.label = label
    cancelling(kt)
    kt[key] = { function(ctx) return run(op, { line = true, count = ctx.count }, ctx) end, label = label .. " line" }
    return kt
  end

  -- one set of operator keys, at the root and again after "{a-z}
  local ops = {}
  for key, o in pairs(M.OPERATORS) do ops[key] = pending(key, o.op, o.label) end
  ops.x = { function(ctx) return run("cut", { object = "iw", count = ctx.count }, ctx) end, label = "cut client" }
  ops.p = { function(ctx) return run("put", { where = "after" }, ctx) end, label = "put after" }
  ops.P = { function(ctx) return run("put", { where = "before" }, ctx) end, label = "put before" }

  local kt = {}
  for k, v in pairs(ops) do kt[k] = v end
  kt.J = { function(ctx) return run("join", { count = ctx.count }, ctx) end, label = "join lines" }
  ops.label = "register"
  cancelling(ops)
  kt['"'] = cancelling({ label = "register", patterns = { { "%a", ops, label = "register a-z (A-Z appends)" } } })
  return kt
end

return M
