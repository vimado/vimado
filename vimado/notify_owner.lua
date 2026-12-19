-- vimado/notify_owner.lua — who owns org.freedesktop.Notifications. naughty
-- asks for the name and ignores the answer, so with dunst, mako or
-- xfce4-notifyd (or another awesome on the bus) there first, app
-- notifications silently go there instead (#78). The caller runs CMD; this
-- parses and describes the result. The state table is plain data so a later
-- MCP tool can return it as is.
-- Pure: no AwesomeWM requires.
local M = {}

M.NAME = "org.freedesktop.Notifications"
-- resolves the well-known name to its owner's pid in one call, no activation
M.CMD = { "busctl", "--user", "call", "org.freedesktop.DBus", "/org/freedesktop/DBus",
  "org.freedesktop.DBus", "GetConnectionUnixProcessID", "s", M.NAME }

function M.parse_pid(stdout) return tonumber((stdout or ""):match("^u (%d+)")) end

local function first_line(path)
  local f = io.open(path, "r")
  if not f then return nil end
  local l = f:read("l")
  f:close()
  return l
end

-- Lua 5.3 has no getpid; /proc/self is the reading process, awesome itself
function M.self_pid(stat)
  return tonumber((first_line(stat or "/proc/self/stat") or ""):match("^(%d+)"))
end

function M.read_comm(path) return first_line(path) end

local function trim(s) return (s or ""):gsub("^%s+", ""):gsub("%s+$", "") end

-- r: { stdout, stderr, code, self_pid, comm } -> { status = "vimado"|"other"|"unknown", pid?, comm?, error? }
-- by pid, not comm: a nested vimado shares the bus with the host's awesome
function M.classify(r)
  local pid = r.code == 0 and M.parse_pid(r.stdout) or nil
  if not pid then return { status = "unknown", error = trim(r.stderr) } end
  return { status = pid == r.self_pid and "vimado" or "other", pid = pid, comm = r.comm }
end

-- awesome's development branch takes the name later in startup (#588), so the
-- first answer can be "unknown" (nobody owns it yet). Seconds to wait before
-- asking again, or nil when the state is settled or the retries are spent.
-- A failed busctl start (no code) is not retried: it cannot get better.
M.RETRY_DELAYS = { 1, 2, 5 }

-- s: the state from classify; attempt: retries made so far (0 at the first answer)
function M.retry_delay(s, attempt)
  if s.status ~= "unknown" or s.no_busctl then return nil end
  return M.RETRY_DELAYS[(attempt or 0) + 1]
end

-- the warning for state s, or nil when there is nothing to tell the user
-- (an unknown owner is logged by the caller, not shown) or warn is false
function M.describe(s, warn)
  if warn == false or s.status ~= "other" then return nil end
  local who = s.comm and ("%s (pid %d)"):format(s.comm, s.pid) or ("pid %d"):format(s.pid)
  return ("%s owns %s, so app notifications go there instead of vimado. "
    .. "Stop it, or keep it from starting before awesome (docs/ASSETS.md), then restart awesome.")
    :format(who, M.NAME)
end

return M
