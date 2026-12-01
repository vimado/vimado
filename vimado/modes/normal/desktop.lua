-- vimado/modes/normal/desktop.lua — the `space` leader (ADR 0014): every global
-- key no other mode holds, as a normal-mode action carrying its global combo.
-- vimado/bindings.lua exports them; the description is the binding's id (what
-- list_keys, the palette and send_keys name). The mode key is the global
-- without mod, except: BackSpace for mod+Escape (a bound Escape wouldn't
-- cancel), >{n} for mod+shift+n (>o for mod+shift+o), ^Print for mod+Print.
-- Lines are dynamic (ADR 0015): Control+o makes one, >o / >O send the client
-- to a new one; the tag ids ("view tag 3") stay, send_keys keys on them. Pure.
local M = {}

function M.keys(cmd)
  local function act(fn, label, global, group, extra)
    local e = { function(ctx) return fn(ctx) end, label = label, global = global, group = group }
    for k, v in pairs(extra or {}) do e[k] = v end
    return e
  end
  -- a client key: ctx.client is the client awful hands a client binding
  -- (nil in the mode: cmd falls back to client.focus)
  local function on_client(name, label, global, group)
    return act(function(ctx) cmd[name](ctx.client) end, label, global, group or "client", { client = true })
  end
  local function call(name, label, global, group, ...)
    local args = table.pack(...)
    return act(function() cmd[name](table.unpack(args, 1, args.n)) end, label, global, group)
  end

  local t = {
    label = "desktop",
    -- rofi grabs the keyboard: leave the mode first
    r = act(function() cmd.launcher() end, "launcher", "mod+r", "launcher", { exit = true }),
    Return = call("terminal", "terminal", "mod+Return", "launcher"),
    space = call("layout_cycle", "next layout", "mod+space", "layout", 1),
    ["Shift+space"] = call("layout_cycle", "prev layout", "mod+Shift+space", "layout", -1),
    j = call("focus_idx", "focus next", "mod+j", "client", 1),
    k = call("focus_idx", "focus prev", "mod+k", "client", -1),
    J = call("swap_idx", "swap next", "mod+Shift+j", "client", 1),
    K = call("swap_idx", "swap prev", "mod+Shift+k", "client", -1),
    l = call("incmwfact", "grow master", "mod+l", "layout", 0.05),
    h = call("incmwfact", "shrink master", "mod+h", "layout", -0.05),
    Tab = call("focus_back", "focus previous client", "mod+Tab", "client"),
    -- the only way back for a minimized client where there is no tasklist (nahui)
    ["Control+n"] = call("restore", "restore minimized", "mod+Control+n", "client"),
    N = call("dismiss_all", "dismiss all notifications", "mod+Shift+n", "notify"),
    Left = call("tag_step", "view previous tag", "mod+Left", "tag", -1),
    Right = call("tag_step", "view next tag", "mod+Right", "tag", 1),
    BackSpace = call("tag_last", "view last tag", "mod+Escape", "tag"),
    u = call("urgent", "jump to urgent client", "mod+u", "client"),
    R = call("restart", "restart awesome", "mod+Shift+r", "awesome"),
    ["Control+q"] = call("quit", "quit awesome", "mod+Control+q", "awesome"),
    b = call("aux_bar", "toggle aux side bar", "mod+b", "awesome"),
    i = call("xkb_next", "next keyboard layout", "mod+i", "awesome"),
    s = call("help", "show keybinds", "mod+s", "awesome"),
    -- system keys, no modifier: outside the vimado keymap contract (#22, #80)
    XF86AudioRaiseVolume = call("volume", "volume up", "XF86AudioRaiseVolume", "media", "up"),
    XF86AudioLowerVolume = call("volume", "volume down", "XF86AudioLowerVolume", "media", "down"),
    XF86AudioMute = call("volume", "mute", "XF86AudioMute", "media", "mute"),
    XF86AudioPlay = call("player", "play / pause", "XF86AudioPlay", "media", "toggle"),
    XF86AudioNext = call("player", "next track", "XF86AudioNext", "media", "next"),
    XF86AudioPrev = call("player", "previous track", "XF86AudioPrev", "media", "prev"),
    XF86MonBrightnessUp = call("brightness", "brightness up", "XF86MonBrightnessUp", "media", "up"),
    XF86MonBrightnessDown = call("brightness", "brightness down", "XF86MonBrightnessDown", "media", "down"),
    -- Print keys (#140); screenshot_cmd replaces the region one
    Print = call("screenshot", "screenshot region", "Print", "media", "region"),
    ["Shift+Print"] = call("screenshot", "screenshot window", "Shift+Print", "media", "window"),
    ["Control+Print"] = call("screenshot", "screenshot screen", "mod+Print", "media", "full"),
    f = on_client("fullscreen", "fullscreen", "mod+f"),
    m = on_client("mark", "toggle mark", "mod+m"),
    n = on_client("minimize", "minimize", "mod+n"),
    t = on_client("ontop", "toggle keep on top", "mod+t"),
    -- SIGSTOP/SIGCONT the client's process (#169)
    Z = on_client("freeze", "freeze or thaw client", "mod+Shift+z"),
    ["Control+o"] = call("new_line", "new line", "mod+Control+o", "tag"),
    [">"] = {
      label = "move to line",
      o = call("send_new_line", "move to new line", "mod+Shift+o", "tag", 1),
      O = call("send_new_line", "move to new line above", nil, "tag", -1),
    },
  }
  -- the tag keys bind keycodes (#10..#18), so they hold on any layout
  for i = 1, 9 do
    local code = "#" .. (i + 9)
    t[tostring(i)] = call("view_tag", "view tag " .. i, "mod+" .. code, "tag", i)
    t["Control+" .. i] = call("toggle_tag", "view tag " .. i .. " alongside", "mod+Control+" .. code, "tag", i)
    t[">"][tostring(i)] = call("move_to_tag", "move to tag " .. i, "mod+Shift+" .. code, "tag", i)
  end
  return { space = t }
end

return M
