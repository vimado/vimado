-- vimado/userkeys.lua — runs a user action (#288): `keys` combos and
-- `mode_keys` entries bound to { label, run } (vimado/settings.lua
-- check_action, vimado/bindings.lua user_actions / user_merge). run: a
-- function(ctx), a shell command or an argv list. An error is caught and
-- toasted, so user code never breaks the keygrabber. Runtime.
local awful = require("awful")
local T = require("vimado.skin").t
local gears = require("gears")
local naughty = require("naughty")
local compat = require("vimado.compat")

local M = {}

local function toast(title, text)
  compat.notify{ preset = naughty.config.presets.critical, title = title, text = text }
end

-- action, ctx (modal's: key, keys, count, captures, label; a global's:
-- client) -> nothing. ctx gains client (the focused one when unset) and screen.
function M.run(action, ctx)
  local c = {}
  for k, v in pairs(ctx or {}) do c[k] = v end
  c.client = c.client or client.focus
  c.screen = awful.screen.focused()
  local ok, err = xpcall(function()
    local run = action.run
    if type(run) == "function" then return run(c) end
    -- the user's own command line, nothing interpolated into it
    local pid = require("vimado.spawn").spawn(run, type(run) == "string")
    if type(pid) == "string" then error(pid, 0) end
  end, function(e) return { msg = tostring(e), trace = debug.traceback(tostring(e), 2) } end)
  if not ok then
    gears.debug.print_warning(("vimado: keys: %s: %s"):format(action.label, err.trace))
    toast(T("t_keys"), ("%s: %s"):format(action.label, err.msg))
  end
end

-- the startup messages (user keys skipped: clashes, combos taken) -> one
-- toast; vimado/init.lua printed them to stderr already
function M.report(messages)
  if #messages == 0 then return end
  toast(T("t_keys"), table.concat(messages, "\n"))
end

return M
