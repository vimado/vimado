-- vimado/exrun.lua — runs the palette's shell ex commands (#709, vimado/excmd.lua): `:!`
-- detached with its output toasted, `:term` in a new terminal placed as a word after
-- the cursor (vimado/insert.lua's `a`), the $PATH names for completion, the history
-- file. Runtime: requires awful.
local awful = require("awful")
local gears = require("gears")
local excmd = require("vimado.excmd")
local compat = require("vimado.compat")

local M = {}

local names           -- $PATH names, last scan
local waiting         -- done callbacks while a scan runs (nil: none runs)
local history         -- entries, oldest first, read once

local function T() return require("vimado.skin").strings[require("vimado.palette").skin] end

local function history_path()
  return gears.filesystem.get_cache_dir() .. "vimado_ex_history"
end

function M.history()
  if not history then
    local f = io.open(history_path(), "r")
    history = excmd.parse_history(f and f:read("a"))
    if f then f:close() end
  end
  return history
end

local function remember(p)
  if p.line == "" then return end
  history = excmd.push(M.history(), excmd.text(p))
  local path = history_path()
  local tmp = path .. ".tmp"
  local f = io.open(tmp, "w")
  if not f then return end
  f:write(excmd.format_history(history))
  f:close()
  if not os.rename(tmp, path) then os.remove(tmp) end
end

-- the last scan's names ({} before the first lands); a call starts a rescan
-- unless one runs, and done(names) runs once it lands
function M.names(done)
  if not waiting then
    waiting = {}
    awful.spawn.easy_async(excmd.scan_argv(excmd.path_dirs(os.getenv("PATH"))), function(out)
      local fns = waiting
      waiting, names = nil, excmd.parse_names(out)
      for _, fn in ipairs(fns) do fn(names) end
    end)
  end
  if done then waiting[#waiting + 1] = done end
  return names or {}
end

-- `:!line`: sh -c, detached; the first lines and the exit status toast
function M.sh(line)
  remember({ kind = "sh", line = line, prefix = "!" })
  local out, more = {}, 0
  local function keep(l)
    if #out < excmd.TOAST_LINES then out[#out + 1] = l else more = more + 1 end
  end
  -- somewm's spawn reports the exit before the pipe's last lines are read
  -- (#803): build the toast once both the exit and the output are in, as
  -- awful.spawn.easy_async's own done_callback does, never from `exit` alone
  -- (a fast `echo` then toasted no output and the exit status was lost). A
  -- child can hold the pipe open (`:!sleep 30 &`) so output_done never comes:
  -- once the exit is in, toast the lines read so far after at most a second.
  local reason, code, exited, drained, done = nil, nil, false, false, false
  local fallback
  local function toast()
    if done or not exited then return end
    done = true
    if fallback then fallback:stop(); fallback = nil end
    local t = excmd.toast(line, out, more, reason, code, T())
    compat.notify{ title = t.title, text = gears.string.xml_escape(t.text),
      preset = t.critical and require("naughty").config.presets.critical or nil }
  end
  local pid = awful.spawn.with_line_callback(excmd.sh_argv(line), {
    stdout = keep, stderr = keep,
    output_done = function() drained = true; if exited then toast() end end,
    exit = function(r, c)
      reason, code, exited = r, c, true
      if drained then return toast() end
      fallback = gears.timer{ timeout = 1, single_shot = true, autostart = true,
        callback = function() fallback = nil; toast() end }
    end,
  })
  if type(pid) ~= "number" then require("vimado.spawn").failed(pid) end
  return pid
end

-- `:term line`: a new `terminal` running it, a new word after the cursor's
-- (vimado/insert.lua's `a` claim; a terminal that hands off to a running
-- instance still lands there). An empty line is the terminal alone.
function M.term(line)
  remember({ kind = "term", line = line, prefix = "term " })
  local cmd = require("vimado.modes.cmd")
  -- in the focused terminal's directory (#711); the focus is read before the palette closes.
  -- term_argv("", line) is the `-e ...` tail alone.
  local argv = require("vimado.spawn").terminal_argv(client.focus, excmd.term_argv("", line))
    or excmd.term_argv(require("vimado.config").terminal, line)
  local started
  require("vimado.insert").launch(cmd, "a", function(opts)
    local pid, snid = require("vimado.spawn").run(argv)
    if type(pid) == "number" then
      started = pid
      if opts.on_spawn then opts.on_spawn(pid, snid) end
    elseif opts.on_cancel then
      opts.on_cancel()
    end
  end)
  return started
end

-- the launcher's unmatched Enter (`palette.launcher_run`): the text by `sh -c`,
-- as awesome's mod+r prompt ran it; no toast (a GUI app's chatter isn't news)
function M.launch(line)
  return require("vimado.spawn").run(excmd.sh_argv(line))
end

return M
