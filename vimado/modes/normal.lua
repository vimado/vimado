-- vimado/modes/normal.lua — normal mode's keytable (#190, ADR 0012): the desktop
-- as a vim document. Tags are lines, clients are words (vimado/document.lua);
-- keys run the commands in `cmd` (vimado/modes/cmd.lua at runtime, fakes in
-- spec/modes_normal_spec.lua). Pure: no AwesomeWM requires.
--
-- Motion keys are generated from document.motions by motion_keys(handler),
-- the hook the other modes and operators reuse: normal mode's handler moves
-- the cursor; an operator (#191: d{motion}) or visual mode (#160) passes its
-- own handler(name, count, arg) and gets the same keys and labels.
-- Spatial commands live under <C-w> (vim's window commands); screens are
-- tabpages (gt / gT). Counts collect at the root (vimado/modal.lua): 3j, 5G,
-- 3<C-w>>; keypad digits aren't counts.
local document = require("vimado.document")

local M = {}

-- what the keyhint shows for each motion
M.LABELS = {
  j = "line down", k = "line up", G = "last line (n: line n)", gg = "first line (n: line n)",
  ["}"] = "next empty line", ["{"] = "previous empty line",
  h = "previous client", l = "next client", ["0"] = "first client", ["$"] = "last client",
  w = "next client, across lines", b = "previous client, across lines", e = "end of line",
  f = "find by class", F = "find by class, back", ["*"] = "next of this class", ["#"] = "previous of this class",
}

-- the motions that read one more key: f{c}, F{c}
M.TAKES_KEY = { f = true, F = true }

local function is_action(v) return type(v) == "function" or type(v[1]) == "function" end

-- deep-merge keytable fragments: sub-states merge, actions replace
local function merge(into, from)
  for k, v in pairs(from) do
    if type(v) == "table" and type(into[k]) == "table" and not is_action(v) and not is_action(into[k]) then
      merge(into[k], v)
    else
      into[k] = v
    end
  end
  return into
end
M.merge = merge

-- handler(name, count, arg) -> a keytable fragment with every motion of
-- document.motions under its keys ("gg" is g then g), labelled
function M.motion_keys(handler)
  local kt = {}
  for name in pairs(document.motions) do
    local label = M.LABELS[name] or name
    local entry
    if M.TAKES_KEY[name] then
      entry = { label = label,
        ["*"] = { function(ctx) handler(name, ctx.count, ctx.key) end, label = "class initial" } }
    else
      entry = { function(ctx) handler(name, ctx.count) end, label = label }
    end
    -- a name is its key sequence, one key per character
    local t = kt
    for i = 1, #name - 1 do
      local ch = name:sub(i, i)
      t[ch] = t[ch] or {}
      t = t[ch]
    end
    local last = name:sub(-1)
    if last == "*" then
      -- "*" is modal's catch-all: bind the key as an exact pattern instead
      t.patterns = t.patterns or {}
      table.insert(t.patterns, { "%*", entry, label = label })
    else
      t[last] = entry
    end
  end
  return kt
end

local function times(ctx) return ctx.count or 1 end

-- cmd -> the keytable vimado.modes registers as "normal"
function M.keytable(cmd)
  -- f / F remember the class letter for ; and , (vim)
  local last_find
  local function move(name, count, arg)
    if M.TAKES_KEY[name] then last_find = { name = name, arg = arg } end
    cmd.motion(name, count, arg)
  end
  local function refind(reverse)
    return function(ctx)
      if not last_find then return end
      local name = last_find.name
      if reverse then name = name == "f" and "F" or "f" end
      cmd.motion(name, ctx.count, last_find.arg)
    end
  end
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
  local layout_next = step("layout", 1, "next layout")

  local kt = merge(M.motion_keys(move), {
    label = "normal",
    [";"] = { refind(false), label = "repeat find" },
    [","] = { refind(true), label = "repeat find, reversed" },
    g = {
      label = "go",
      -- gt / gT: next / previous screen, {n}gt screen n (vim's tabpages)
      t = { function(ctx)
        if ctx.count then cmd.screen_to(ctx.count) else cmd.screen(1) end
      end, label = "next screen (n: screen n)" },
      T = step("screen", -1, "previous screen"),
    },
    ["Control+o"] = { function(ctx) cmd.jump_back(times(ctx)) end, label = "jump back" },
    ["Control+i"] = { function(ctx) cmd.jump_forward(times(ctx)) end, label = "jump forward" },
    -- '' now; #164 adds '<a> marks to this table
    ["'"] = { label = "mark", ["'"] = call("jump_previous", "previous position") },
    ["Control+w"] = {
      label = "window",
      h = focus("left"), j = focus("down"), k = focus("up"), l = focus("right"),
      H = swap("left"), J = swap("down"), K = swap("up"), L = swap("right"),
      w = { function(ctx) cmd.cycle(times(ctx)) end, label = "next client" },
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
      space = layout_next,
      ["Shift+space"] = step("layout", -1, "previous layout"),
      T = call("client_to_screen", "move client to next screen"),
      -- pointer mode (vimado/pointer.lua); P is put-before (#191). #161 adds m
      p = call("pointer", "pointer mode"),
    },
    -- vim's command line: the palette. Its grabber stacks over the mode:
    -- Escape hands the keys back, a row leaves the mode before it runs
    [":"] = call("palette", "command palette"),
    -- media mode (vimado/mediamode.lua); its Escape comes back here
    M = call("media", "media mode"),
    Z = {
      label = "quit",
      Z = { function() end, exit = true, label = "leave normal mode" },
      -- ZQ means leave: a cancelled dialog shouldn't drop back into the mode
      Q = { function() cmd.session() end, exit = true, label = "session dialog" },
    },
  })
  return kt
end

return M
