-- vimado/modes/normal/session.lua — the rest of 0014's space leader, in vim's
-- quit family next to ZZ / ZQ (commands.lua; the Z sub-states merge, ADR
-- 0016): Zb gutter, Zi keyboard layout, Zs keybinds, Zn dismiss the
-- notifications, Zw next wallpaper (#289), Zt day/night theme (#286), Zc open the config (#332), Zf fold the
-- widgets (vim's z fold family, #326), ZR
-- restart, Z^Q quit awesome. Pure.
local M = {}

function M.keys(cmd)
  local function call(name, label, group)
    return { function() cmd[name]() end, label = label, group = group }
  end
  return {
    Z = {
      label = "quit",
      b = call("gutter", "toggle gutter", "awesome"),
      i = call("xkb_next", "next keyboard layout", "awesome"),
      s = call("help", "show keybinds", "awesome"),
      n = call("dismiss_all", "dismiss all notifications", "notify"),
      w = call("wallpaper_next", "next wallpaper", "awesome"),
      t = call("theme_toggle", "toggle day/night theme", "awesome"),
      c = call("open_config", "open vimado config", "awesome"),
      f = call("fold_toggle", "fold / open the widgets", "awesome"),
      R = call("restart", "restart awesome", "awesome"),
      ["Control+q"] = call("quit", "quit awesome", "awesome"),
    },
  }
end

return M
