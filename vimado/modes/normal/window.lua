-- vimado/modes/normal/window.lua — <C-w>, vim's window commands (#190): the
-- spatial ones (focus and swap by direction, exchange, swap with master,
-- master and columns, maximize as vim's "only", close, next screen) and
-- pointer mode. Its global is mod+w (ADR 0016): the window prefix wins over
-- the w motion. Floating,
-- layout cycling and client mode moved out (client z, root space). Pure.
local M = {}

local function times(ctx) return ctx.count or 1 end

function M.keys(cmd)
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
  return {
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
end

return M
