-- vimado/modes/normal/window.lua — <C-w>, vim's window commands (#190): the
-- spatial ones (focus and swap by direction, master and columns, layout,
-- float, maximize, close, next screen), pointer mode and client mode. Pure.
local M = {}

local function times(ctx) return ctx.count or 1 end

function M.keys(cmd)
  local function step(name, sign, label)
    return { function(ctx) cmd[name](sign * times(ctx)) end, label = label }
  end
  local function call(name, label)
    return { function() cmd[name]() end, label = label }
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
      h = focus("left"), j = focus("down"), k = focus("up"), l = focus("right"),
      H = swap("left"), J = swap("down"), K = swap("up"), L = swap("right"),
      -- vim: ^Ww the next window, {n}^Ww window n (mod+j order)
      w = { function(ctx)
        if ctx.count then cmd.window_n(ctx.count) else cmd.cycle(1) end
      end, label = "next client (n: client n)" },
      q = call("close", "close client"),
      c = call("close", "close client"),
      o = call("maximize", "maximize"),
      f = call("float", "toggle floating"),
      [">"] = step("mwfact", 1, "wider master"),
      ["<"] = step("mwfact", -1, "narrower master"),
      ["+"] = step("nmaster", 1, "more masters"),
      ["-"] = step("nmaster", -1, "fewer masters"),
      ["]"] = step("ncol", 1, "more columns"),
      ["["] = step("ncol", -1, "fewer columns"),
      ["="] = call("reset", "reset master and columns"),
      space = step("layout", 1, "next layout"),
      ["Shift+space"] = step("layout", -1, "previous layout"),
      T = call("client_to_screen", "move client to next screen"),
      -- pointer mode (vimado/pointer.lua); P is put-before (#191)
      p = call("pointer", "pointer mode"),
      -- client mode (vimado/clientmode.lua): move and resize floating clients
      m = call("client_mode", "client mode"),
    },
  }
end

return M
