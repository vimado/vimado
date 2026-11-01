-- vimado/widgets/watchers.lua — what each polling cell (sidebar cpu/mem/gpu/
-- net/vol, the player) last ran and got back: command, interval, runs, last
-- output, error. Cells add themselves and report from their callbacks;
-- vimado_widgets_state reads list(). Always on, so an agent sees runs from
-- before it connected; bounded: one record per live cell, text truncated.
-- Pure: no AwesomeWM requires.
local M = {}

-- stored text cap (memory bound); the MCP tool clips again for its reply
M.MAX_TEXT = 1024

local live = {}  -- handle -> record
local seq = 0

local Handle = {}
Handle.__index = Handle

local function cut(s)
  if s == nil then return nil end
  s = tostring(s)
  return #s > M.MAX_TEXT and s:sub(1, M.MAX_TEXT) or s
end

-- spec: { name, bar, screen?, command (string or argv), interval (s) }
function M.add(spec)
  seq = seq + 1
  local h = setmetatable({}, Handle)
  live[h] = { seq = seq, name = spec.name, bar = spec.bar, screen = spec.screen,
              command = spec.command, interval = spec.interval, runs = 0 }
  return h
end

-- the awful.spawn.easy_async / awful.widget.watch callback's values;
-- `now` is for specs (default os.time()). A removed handle ignores it.
function Handle:report(stdout, stderr, exitreason, exitcode, now)
  local r = live[self]
  if not r then return end
  r.runs = r.runs + 1
  r.last_at = now or os.time()
  r.output = cut(stdout)
  if stderr and stderr ~= "" then
    r.error = cut(stderr)
  elseif exitcode and exitcode ~= 0 then
    r.error = ("%s %d"):format(exitreason == "signal" and "signal" or "exit", exitcode)
  else
    r.error = nil
  end
end

-- a field the owner learns after add (the sidebar knows the screen)
function Handle:set(key, value)
  local r = live[self]
  if r then r[key] = value end
end

function Handle:remove() live[self] = nil end

-- copies, oldest cell first
function M.list()
  local out = {}
  for _, r in pairs(live) do
    local c = {}
    for k, v in pairs(r) do c[k] = v end
    out[#out + 1] = c
  end
  table.sort(out, function(a, b) return a.seq < b.seq end)
  for _, c in ipairs(out) do c.seq = nil end
  return out
end

-- specs only
function M._reset() live, seq = {}, 0 end

return M
