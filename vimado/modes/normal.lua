-- vimado/modes/normal.lua — normal mode's keytable (#157), after vivid's
-- vivace/movements: keys -> the commands in `cmd` (vimado/modes/cmd.lua at
-- runtime, fakes in spec/modes_normal_spec.lua). Counts collect at the root
-- (vimado/modal.lua): 3j, 2gg, 5G, 3t. Keypad digits (KP_1) aren't counts.
-- Every entry has a label for the keyhint.
-- Tags are fixed slots (their index carries the ink): no tag create, delete
-- or yank. Pure: no AwesomeWM requires.
local M = {}

local function times(ctx) return ctx.count or 1 end

-- an entry calling cmd[name](), the count ignored
local function call(cmd, name, label)
  return { function() cmd[name]() end, label = label }
end

-- cmd -> the keytable vimado.modes registers as "normal"
function M.keytable(cmd)
  local function focus(dir)
    return { function(ctx) cmd.focus(dir, times(ctx)) end, label = "focus " .. dir }
  end
  -- signed steps scale by the count: 3t. widens the master three steps
  local function step(name, sign, label)
    return { function(ctx) cmd[name](sign * times(ctx)) end, label = label }
  end
  return {
    label = "normal",
    h = focus("left"), j = focus("down"), k = focus("up"), l = focus("right"),
    g = {
      label = "go",
      -- 3gg, like vim's line 3: the third client
      g = { function(ctx) cmd.client(ctx.count or 1) end, label = "first client" },
      patterns = { { "%d", function(ctx) cmd.tag(tonumber(ctx.captures[1])) end, label = "view tag n" } },
    },
    -- 5G is the fifth client, G alone the last
    G = { function(ctx) cmd.client(ctx.count or -1) end, label = "last client" },
    d = { label = "delete", d = call(cmd, "close", "close client") },
    t = {
      label = "tag",
      ["."] = step("mwfact", 1, "wider master"),
      [","] = step("mwfact", -1, "narrower master"),
      m = step("nmaster", 1, "more masters"),
      n = step("nmaster", -1, "fewer masters"),
      ["]"] = step("ncol", 1, "more columns"),
      ["["] = step("ncol", -1, "fewer columns"),
      l = step("layout", 1, "next layout"),
      L = step("layout", -1, "previous layout"),
    },
    s = {
      label = "screen",
      s = step("screen", 1, "next screen"),
      a = step("screen", -1, "previous screen"),
      m = call(cmd, "client_to_screen", "move client to next screen"),
    },
    Z = {
      label = "quit",
      Z = { function() end, exit = true, label = "leave normal mode" },
      -- ZQ means leave: a cancelled dialog shouldn't drop back into the mode
      Q = { function() cmd.session() end, exit = true, label = "session dialog" },
    },
    -- cmdpalette's grabber stacks over the mode: Escape hands the keys back,
    -- a row leaves the mode before it runs (a launcher row needs rofi's grab)
    ["/"] = call(cmd, "palette", "command palette"),
    -- media mode (vimado/mediamode.lua); its Escape comes back here. Not m:
    -- m<letter> and '<letter> are the client marks (#164)
    M = call(cmd, "media", "media mode"),
    -- pointer mode (vimado/pointer.lua), the same shape: P mirrors mod+shift+p
    P = call(cmd, "pointer", "pointer mode"),
    -- rofi can't grab the keyboard while the mode holds it (vimado/modes.lua)
    o = { function() cmd.launcher() end, exit = true, label = "launcher" },
  }
end

return M
