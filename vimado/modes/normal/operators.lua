-- vimado/modes/normal/operators.lua — vim's operators over clients (#191, ADR
-- 0012): d{motion} / dd / x cut (the clients hide in a register), y{motion}
-- / yy copy, c{motion} / cc change (a cut, then #192's launch into the gap), p / P put,
-- J joins, "{a-z} names the register. Each runs cmd.operate(op, how,
-- register) and returns its undo closure for u; vimado/modes/operate records
-- the last change for `.` (#194). Pure.
local normal = require("vimado.modes.normal")

local M = {}

-- operator key -> cmd.operate's op, and its keyhint label
M.OPERATORS = {
  d = { op = "cut", label = "cut" },
  y = { op = "yank", label = "copy" },
  c = { op = "change", label = "change" },
}

-- the register a key sequence names: '"' then a letter or digit, else nil
-- (unnamed)
function M.register(keys)
  for i, k in ipairs(keys or {}) do
    if k == '"' and keys[i + 1] and keys[i + 1]:match("^%w$") then return keys[i + 1] end
  end
  return nil
end

function M.keys(cmd, shared)
  local function run(op, how, ctx)
    local reg = M.register(ctx and ctx.keys)
    return cmd.operate(op, how, reg)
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
  -- docs/KEYBINDINGS.md's rows (bin/gen-keys.lua, #272); a sub-state's row
  -- covers its keys (d{motion}, dd)
  ops.d.row, ops.x.row = "`d{motion}` / `dd` / `x`", "`d{motion}` / `dd` / `x`"
  ops.d.doc = "cut clients: they hide in a register, never closed (`3dw`, `dG`, `diw`, `dap`, `dic`); a line "
    .. "left empty goes, so `dd` takes the line (on an empty line, just the line); "
    .. "after a linewise cut the cursor lands on the line that moved up into its place, or on the new last line, as in vim"
  ops.y.row, ops.y.doc = "`y{motion}` / `yy`", "copy clients: a put adds the line (tag) to them, so they show on both"
  ops.c.row, ops.c.doc = "`c{motion}` / `cc`", "change: cut, then launch an app into the gap (as `a`; leaves normal mode)"
  ops.p.row, ops.P.row = "`p` / `P`", "`p` / `P`"
  ops.p.doc = "put after / before the focused client; a linewise cut or copy (`dd`, `yy`, `dj`, `dap`) comes "
    .. "back as new lines below / above the cursor line, with their names; `xp` swaps two"
  kt.J.doc = "join the next line's clients onto this one (`3J`: the next two); the joined lines go"
  ops.label = "register"
  cancelling(ops)
  kt['"'] = cancelling({ label = "register", patterns = { { "%w", ops, label = "register a-z (A-Z appends), 0-9" } },
    row = '`"{a-z}`',
    doc = 'name the register for the next `d` `y` `c` `x` `p` `P`; `"{A-Z}` appends; `"1`..`"9` hold the last '
      .. 'cuts, `"0` the last copy. A cut client no register holds any more shows again' })
  return kt
end

return M
