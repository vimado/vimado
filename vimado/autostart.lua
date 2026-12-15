-- vimado/autostart.lua — the user's own commands at session start (`autostart`,
-- #458): the knob's check, and the marker that tells a session's first start
-- from an awesome.restart(). XDG autostart entries hang on the same answer
-- (bin/vimado-session.sh). Pure; vimado/spawn.lua keeps the marker and runs them.
--
-- The marker holds awesome's pid and start time: a restart keeps both (awesome
-- execs in place, somewm reloads in place), while one left by an earlier
-- session never matches, even when a lingering user manager kept the runtime
-- dir or the pid came around again.
local freeze = require("vimado.freeze")

local M = {}

-- a list without holes or other keys
local function list(t)
  if type(t) ~= "table" then return false end
  local n = 0
  for _ in pairs(t) do n = n + 1 end
  return n == #t
end

local function argv(t)
  if not list(t) or #t == 0 then return false end
  for _, a in ipairs(t) do if type(a) ~= "string" then return false end end
  return t[1]:match("%S") ~= nil
end

-- config.autostart -> nil or an error naming the entry
function M.check(v)
  if not list(v) then return "'autostart' must be a list of commands, like { \"kwalletd6\", { \"nextcloud\", \"--background\" } }" end
  for i, cmd in ipairs(v) do
    local at = ("'autostart[%d]'"):format(i)
    if type(cmd) == "string" and cmd:match("^%s*%-") then
      -- { "nextcloud", "--background" } is two commands
      return at .. " starts with '-': a command with arguments needs its own braces, { { \"nextcloud\", \"--background\" } }"
    end
    if not (type(cmd) == "string" and cmd:match("%S") or argv(cmd)) then
      return at .. " must be a shell command or an argv list of strings"
    end
  end
end

-- the marker file, one per display; nil without a runtime dir
function M.path(getenv)
  local run = getenv("XDG_RUNTIME_DIR")
  if not run or run == "" then return nil end
  return ("%s/vimado/autostart-%s"):format(run, ((getenv("DISPLAY") or ""):gsub("^.*:", ""):gsub("[^%w._-]", "_")))
end

-- /proc/self/stat -> "pid start", or nil
function M.id(stat)
  local pid, start = tostring(stat or ""):match("^(%d+)"), freeze.parse_start(stat)
  return pid and start and ("%s %d"):format(pid, start) or nil
end

-- is `id` another process than the one that left `marker` (nil: none did)?
function M.fresh(marker, id) return marker ~= id end

return M
