-- vimado/zen.lua — zen mode's state (#331, design Zen): the shell hides and
-- each client keeps one slim title strip. Scope `global` keeps one flag for
-- every screen; scope `line` lets each line remember its own (nil: the
-- `zen.on` default) and a screen follows its primary line. The flags survive
-- awesome.restart() in vimado/docstate.lua. Pure; vimado/zenmode.lua holds the
-- state at runtime, vimado/revealer.lua hides and reveals the bars.
local M = {}

M.SCOPES = { global = true, line = true }
M.TITLEBARS = { top = true, bottom = true }
-- the strip's size bounds, 96-dpi px (palette.px scales it)
M.MIN_SIZE, M.MAX_SIZE = 4, 64

local function sorted_keys(t)
  local ks = {}
  for k in pairs(t) do ks[#ks + 1] = k end
  table.sort(ks)
  return ks
end

local function one_of(set) return table.concat(sorted_keys(set), ", ") end

-- over: the user's `zen` part (unknown keys), cfg: the merged one ->
-- nil, or the error naming the key
function M.check(over, cfg)
  local known = { on = true, scope = true, titlebar = true, size = true }
  for _, k in ipairs(sorted_keys(over or {})) do
    if not known[k] then return ("unknown key 'zen.%s' (one of: %s)"):format(k, one_of(known)) end
  end
  if type(cfg.on) ~= "boolean" then return "'zen.on' must be a boolean" end
  if not M.SCOPES[cfg.scope] then return ("'zen.scope' must be one of: %s"):format(one_of(M.SCOPES)) end
  if not M.TITLEBARS[cfg.titlebar] then
    return ("'zen.titlebar' must be one of: %s"):format(one_of(M.TITLEBARS))
  end
  local n = cfg.size
  if type(n) ~= "number" or n % 1 ~= 0 or n < M.MIN_SIZE or n > M.MAX_SIZE then
    return ("'zen.size' must be a whole number of px from %d to %d"):format(M.MIN_SIZE, M.MAX_SIZE)
  end
end

-- cfg: the `zen` knob; restored: the global flag a restart kept (or nil)
function M.new(cfg, restored)
  local global = cfg.on
  if restored ~= nil then global = restored end
  return { scope = cfg.scope, default = cfg.on, global = global }
end

-- whether a screen is in zen; line: its primary line's own flag (nil: unset)
function M.on(st, line)
  if st.scope == "global" then return st.global end
  if line == nil then return st.default end
  return line
end

-- Zz on a screen whose primary line has flag `line` -> the line's new flag
-- (scope line; nil in scope global, where the global flag flips instead)
function M.toggle(st, line)
  if st.scope == "global" then
    st.global = not st.global
    return nil
  end
  return not M.on(st, line)
end

-- the titlebar sizes of a client: zen -> the strip at its side, nothing on
-- the other; else nil (the skin's own bars). size: device px
function M.sizes(zen, side, size)
  if not zen then return nil end
  return { top = side == "top" and size or 0, bottom = side == "bottom" and size or 0 }
end

-- the global flag a restart kept: docstate screens -> true / false / nil
-- (every screen carries the same flag; the first one set wins)
function M.restored(screens)
  local idx = {}
  for si in pairs(screens or {}) do idx[#idx + 1] = si end
  table.sort(idx)
  for _, si in ipairs(idx) do
    if screens[si].zen ~= nil then return screens[si].zen end
  end
  return nil
end

return M
