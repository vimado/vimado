-- vimado/inhibit.lua — org.freedesktop.ScreenSaver inhibit bookkeeping (#146,
-- ADR 0019): cookies per caller, dropped when the caller's bus name vanishes
-- (a browser killed mid-video never calls UnInhibit), kept across
-- awesome.restart(). vimado/screensaver.lua serves the interface.
-- Pure: no AwesomeWM requires.
--
-- state = { next = cookie to try next, cookies = { [cookie] = { sender =
--   unique bus name, app = string, reason = string } } }
local luacompat = require("vimado.luacompat")
local json = require("vimado.vendor.dkjson")

local M = {}

M.VERSION = 1
-- cookies are D-Bus uint32; 0 is never handed out
M.MAX = 0xffffffff

function M.new() return { next = 1, cookies = {} } end

function M.active(st) return next(st.cookies) ~= nil end

-- -> cookie, whether this made the state active
function M.add(st, sender, app, reason)
  local was = M.active(st)
  local c = st.next
  while st.cookies[c] do c = c >= M.MAX and 1 or c + 1 end
  st.cookies[c] = { sender = sender, app = app or "", reason = reason or "" }
  st.next = c >= M.MAX and 1 or c + 1
  return c, not was
end

-- unknown cookies are ignored (as KDE does), whoever sends them: a caller's
-- cookies die with its connection anyway -> whether this made the state idle
function M.remove(st, cookie)
  if not st.cookies[cookie] then return false end
  st.cookies[cookie] = nil
  return not M.active(st)
end

-- a caller's bus name vanished -> cookies dropped, whether that made the state idle
function M.drop_sender(st, sender)
  local n = 0
  for c, h in pairs(st.cookies) do
    if h.sender == sender then st.cookies[c] = nil; n = n + 1 end
  end
  return n, n > 0 and not M.active(st)
end

-- does the state hold a cookie of this caller?
function M.watches(st, sender)
  for _, h in pairs(st.cookies) do
    if h.sender == sender then return true end
  end
  return false
end

-- { { cookie, sender, app, reason }, ... } in cookie order
function M.list(st)
  local out = {}
  for c, h in pairs(st.cookies) do
    out[#out + 1] = { cookie = c, sender = h.sender, app = h.app, reason = h.reason }
  end
  table.sort(out, function(a, b) return a.cookie < b.cookie end)
  return out
end

-- where the state lives across a restart: the runtime dir, one file per
-- display (as vimado/docstate.lua); nil without a runtime dir
function M.path(runtime_dir, display)
  if not runtime_dir or runtime_dir == "" then return nil end
  local id = tostring(display or ""):gsub("^.*:", ""):gsub("[^%w._-]", "_")
  return ("%s/vimado/inhibit-%s.json"):format(runtime_dir, id)
end

-- pid: the writing awesome's; restart execs in place and keeps it
function M.encode(st, pid)
  local cookies = setmetatable(M.list(st), { __jsontype = "array" })
  return json.encode({ version = M.VERSION, pid = pid, next = st.next, cookies = cookies })
end

local function valid(h)
  return type(h) == "table" and luacompat.math_type(h.cookie) == "integer" and h.cookie >= 1 and h.cookie <= M.MAX
    and type(h.sender) == "string"
    and (h.app == nil or type(h.app) == "string") and (h.reason == nil or type(h.reason) == "string")
end

-- the JSON text, this awesome's pid -> state, or nil + why (all or nothing)
function M.decode(text, pid)
  local t, _, err = json.decode(text or "")
  if type(t) ~= "table" then return nil, "not JSON: " .. tostring(err) end
  if t.version ~= M.VERSION then return nil, "version " .. tostring(t.version) end
  if t.pid ~= pid then
    return nil, ("written by another awesome (pid %s, this is %s)"):format(tostring(t.pid), tostring(pid))
  end
  if type(t.cookies) ~= "table" then return nil, "no cookies" end
  local st = M.new()
  local top = 0
  for _, h in ipairs(t.cookies) do
    if not valid(h) then return nil, "bad cookie entry" end
    st.cookies[h.cookie] = { sender = h.sender, app = h.app or "", reason = h.reason or "" }
    if h.cookie > top then top = h.cookie end
  end
  local n = luacompat.tointeger(t.next)
  st.next = (n and n >= 1 and n <= M.MAX) and n or (top >= M.MAX and 1 or top + 1)
  return st
end

-- may this vimado own org.freedesktop.ScreenSaver? A nested or capture vimado
-- (VIMADO_NESTED=1, VIMADO_SESSION=0) shares the host's session bus unless run
-- under its own (dbus-run-session); on the host's bus it would take the
-- host's inhibitors and pause its own display's screensaver instead.
function M.may_own(getenv)
  if getenv("VIMADO_NESTED") ~= "1" and getenv("VIMADO_SESSION") ~= "0" then return true end
  local run, addr = getenv("XDG_RUNTIME_DIR"), getenv("DBUS_SESSION_BUS_ADDRESS")
  if not addr or addr == "" then return false end
  if not run or run == "" then return true end
  local host = "unix:path=" .. run .. "/bus"
  return addr ~= host and addr:sub(1, #host + 1) ~= host .. ","
end

return M
