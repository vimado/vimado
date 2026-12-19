-- vimado/modes/normal/window.lua — <C-w>, vim's window commands (#190): the
-- spatial ones (focus and swap by direction, exchange, swap with master,
-- master and columns, maximize as vim's "only", close, next screen) and
-- pointer mode. Its global is mod+w (ADR 0016): the window prefix wins over
-- the w motion. Floating,
-- layout cycling and client mode moved out (client z, root space). #595
-- adds ^W C{motion}, the close operator, beside ^W c. Pure.
local normal = require("vimado.modes.normal")

local M = {}

local function times(ctx) return ctx.count or 1 end

function M.keys(cmd, shared)
  local function step(name, sign, label)
    return { function(ctx) cmd[name](sign * times(ctx)) end, label = label }
  end
  local function call(name, label, extra)
    local e = { function() cmd[name]() end, label = label }
    for k, v in pairs(extra or {}) do e[k] = v end
    return e
  end
  local function focus(dir)
    return { function(ctx) cmd.focus(dir, times(ctx)) end, label = "focus " .. dir }
  end
  local function swap(dir)
    return { function() cmd.swap(dir) end, label = "swap " .. dir }
  end
  local kt = {
    ["Control+w"] = {
      label = "window",
      global = "mod+w",
      h = focus("left"), j = focus("down"), k = focus("up"), l = focus("right"),
      H = swap("left"), J = swap("down"), K = swap("up"), L = swap("right"),
      -- vim: ^Wx exchanges with the next window (mod+j order)
      x = step("swap_idx", 1, "swap next"),
      X = step("swap_idx", -1, "swap prev"),
      -- vanilla's mod+Ctrl+Return, dwm's zoom: vim has no master (#269)
      Return = call("swap_master", "swap with master"),
      -- vim: ^Ww the next window, {n}^Ww window n (mod+j order)
      w = { function(ctx)
        if ctx.count then cmd.window_n(ctx.count) else cmd.cycle(1) end
      end, label = "next client (n: client n)" },
      c = call("close", "close client", { description = "close" }),
      o = call("maximize", "maximize"),
      [">"] = step("mwfact", 1, "wider master"),
      ["<"] = step("mwfact", -1, "narrower master"),
      ["+"] = step("nmaster", 1, "more masters"),
      ["-"] = step("nmaster", -1, "fewer masters"),
      ["]"] = step("ncol", 1, "more columns"),
      ["["] = step("ncol", -1, "fewer columns"),
      ["="] = call("reset", "reset master and columns"),
      T = call("client_to_screen", "move client to next screen"),
      -- pointer mode (vimado/pointer.lua); P is put-before (#191)
      p = call("pointer", "pointer mode", { group = "modal", enters = "pointer" }),
    },
  }
  -- ^W C{motion} (#595): close the clients a motion or text object covers,
  -- ^W CC the cursor line ({n}^W CC: n lines), as operators.lua's d. More
  -- than one client asks first (vimado/modes/operate); an unbound key cancels.
  local function close(how, ctx) return cmd.operate("close", how, nil, ctx and ctx.key) end
  local C = normal.motion_keys(function(name, count, arg, ctx)
    return close({ motion = name, count = count, arg = arg }, ctx)
  end, shared)
  normal.merge(C, normal.object_keys(function(name, count, ctx)
    return close({ object = name, count = count }, ctx)
  end))
  C.label = "close over"
  C.C = { function(ctx) return close({ line = true, count = ctx.count }, ctx) end, label = "close line" }
  C.patterns = C.patterns or {}
  table.insert(C.patterns, { ".*", function() end })
  kt["Control+w"].C = C
  -- docs/KEYBINDINGS.md's rows (bin/gen-keys.lua, #272): the first key holds the doc
  local w = kt["Control+w"]
  local ROWS = {
    { "`^W` `h` `j` `k` `l`", "focus by direction (`j` / `k` step through clients in max)", "h", "j", "k", "l" },
    { "`^W` `H` `J` `K` `L`", "swap with the client in that direction", "H", "J", "K", "L" },
    { "`^W` `w` / `c` / `o`", "next client (`{n}^W w`: client n) / close it (a frozen client is thawed first) / "
      .. "maximize (vim's \"only\")", "w", "c", "o" },
    { "`^W` `C{motion}` / `^W` `CC`", "close the clients a motion or text object covers (`^W C ip`, `^W C j`, "
      .. "`^W C G`), `^W CC` the cursor line (`3^W CC`: three); more than one asks first (`enter` or the last key "
      .. "again closes them, `esc` backs out). Closed clients can't come back: `u` restores only the lines that "
      .. "went. `.` repeats it, asking again", "C" },
    { "`^W` `x` / `X`", "swap with the next / previous client (vim's exchange)", "x", "X" },
    { "`^W` `enter`", "swap with the master (the master takes the focused client's place)", "Return" },
    { "`^W` `>` `<` / `+` `-` / `]` `[` / `=`", "master width (5 %, 5-95 %) / masters / columns / reset",
      ">", "<", "+", "-", "]", "[", "=" },
    { "`^W` `T` / `p`", "move the client to the next screen / [pointer mode](#pointer-mode)", "T", "p" },
  }
  for _, r in ipairs(ROWS) do
    w[r[3]].doc = r[2]
    for i = 3, #r do w[r[i]].row = r[1] end
  end
  return kt
end

return M
