-- vimado/modes/normal/session.lua — the rest of 0014's space leader, in vim's
-- quit family next to ZZ / ZQ (commands.lua; the Z sub-states merge, ADR
-- 0016): Zb gutter, Zi keyboard layout, Zk on-screen keyboard (#464), Zs keybinds, Zn dismiss the
-- notifications, Zh the docs (#509), Zw next wallpaper (#289), Zt day/night theme (#286), Zc open the config (#332), Zf fold the
-- widgets (vim's z fold family, #326), Zz zen mode (#331), ZR
-- restart, Z^Q quit awesome. Pure.
local M = {}

function M.keys(cmd)
  local function call(name, label, group)
    return { function() cmd[name]() end, label = label, group = group }
  end
  local kt = {
    Z = {
      label = "quit",
      b = call("gutter", "toggle gutter", "awesome"),
      i = call("xkb_next", "next keyboard layout", "awesome"),
      k = call("osk_toggle", "toggle the on-screen keyboard", "awesome"),
      s = call("help", "show keybinds", "awesome"),
      h = call("open_doc", "open the docs", "awesome"),
      n = call("dismiss_all", "dismiss all notifications", "notify"),
      w = call("wallpaper_next", "next wallpaper", "awesome"),
      t = call("theme_toggle", "toggle day/night theme", "awesome"),
      c = call("open_config", "open vimado config", "awesome"),
      f = call("fold_toggle", "fold / open the widgets", "awesome"),
      z = call("zen_toggle", "toggle zen mode", "awesome"),
      R = call("restart", "restart awesome", "awesome"),
      ["Control+q"] = call("quit", "quit awesome", "awesome"),
    },
  }
  -- docs/KEYBINDINGS.md's rows (bin/gen-keys.lua, #272)
  local Z = kt.Z
  for _, k in ipairs({ "b", "i", "s", "n" }) do Z[k].row = "`Zb` / `Zi` / `Zs` / `Zn`" end
  Z.b.doc = "toggle the gutter / next keyboard layout (with more than one loaded) / keybinding help / dismiss all "
    .. "notifications"
  Z.w.doc = "next wallpaper, when the screen's `wallpaper_images` entry rotates a directory (`mod+shift+z w`)"
  Z.t.doc = "toggle a day/night theme pair: restarts awesome in the other theme until the next scheduled switch "
    .. "(`mod+shift+z t`; [THEMES.md](THEMES.md#day-and-night))"
  Z.c.doc = "open the vimado config (`$VIMADO_CONFIG`, else `~/.config/vimado/config.lua`) in the `editor` knob, in "
    .. "the `terminal`; also the palette's `open vimado config`. No global by default: "
    .. "`keys = { [\"mod+F2\"] = { \"Z\", \"c\" } }`"
  Z.f.doc = "fold / open the monitoring widgets (gutter and nahui bar; the `fold` knob says which fold, "
    .. "[CUSTOMIZING.md](CUSTOMIZING.md)); kept across a restart (`mod+shift+z f`)"
  Z.z.doc = "zen mode: hide the bars, the gutter and the idle keyhint; a hover on the screen edge or any mode "
    .. "brings them back, clients keep one slim title strip. Global, or per line with `zen.scope = \"line\"` "
    .. "([CUSTOMIZING.md](CUSTOMIZING.md)); kept across a restart (`mod+shift+z z`)"
  Z.k.doc = "show / hide the on-screen keyboard, docked under the focused screen (`mod+shift+z k`; also the "
    .. "palette's `osk` and the bar button at touch / tv; [CUSTOMIZING.md](CUSTOMIZING.md#on-screen-keyboard))"
  Z.h.doc = "open vimado's docs (README first) in the `docs.viewer`, in the `terminal`; the palette's "
    .. "`help [doc [section]]` picks a doc, `help adr [n|words]` an ADR from the `docs/adr` branch "
    .. "([CUSTOMIZING.md](CUSTOMIZING.md))"
  Z.R.row, Z["Control+q"].row = "`ZR` / `Z^Q`", "`ZR` / `Z^Q`"
  Z.R.doc = "restart / quit awesome"
  return kt
end

return M
