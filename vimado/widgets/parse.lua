-- vimado/widgets/parse.lua — pure parsers for shell stdout. Unit-testable;
-- the widget modules call these on the strings they read.
local parse = {}

-- "cpu  a b c d ..." -> { a, b, c, d, ... }
function parse.cpu_times(line)
  local t = {}
  for n in line:gmatch("%d+") do t[#t + 1] = tonumber(n) end
  return t
end

-- two snapshots -> integer busy percent (idle = fields 4 (idle) + 5 (iowait))
function parse.cpu_pct(prev, cur)
  if not prev or not cur then return nil end
  local function sum(t) local s = 0 for _, v in ipairs(t) do s = s + v end return s end
  local dt = sum(cur) - sum(prev)
  local di = ((cur[4] or 0) + (cur[5] or 0)) - ((prev[4] or 0) + (prev[5] or 0))
  if dt <= 0 then return 0 end
  return math.floor((dt - di) / dt * 100 + 0.5)
end

-- `free -m` -> { used = GB float, total = GB int, pct = int } | nil
function parse.mem(out)
  local total, used = out:match("Mem:%s+(%d+)%s+(%d+)")
  total, used = tonumber(total), tonumber(used)
  if not total or total == 0 then return nil end
  return {
    used  = math.floor(used / 1024 * 10 + 0.5) / 10,
    total = math.floor(total / 1024 + 0.5),
    pct   = math.floor(used / total * 100 + 0.5),
  }
end

-- nvidia-smi utilization line "78" (or "78 %") -> int | nil
function parse.gpu(out)
  local n = out:match("(%d+)")
  return n and tonumber(n) or nil
end

-- `mpc status` -> { track, playing, pct } | nil (stopped prints no state line)
function parse.mpc_status(out)
  local track, rest = out:match("^([^\n]+)\n([^\n]*)")
  if not track then return nil end
  local state, pct = rest:match("^%[(%a+)%].-%((%d+)%%%)")
  if not state then return nil end
  return { track = track, playing = state == "playing", pct = tonumber(pct) }
end

return parse
