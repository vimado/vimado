-- vimado/widgets/parse.lua — pure parsers for shell stdout. Unit-testable;
-- the widget modules call these on the strings they read.
local idiv = require("vimado.luacompat").idiv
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

-- nahui bar (components/Bar widgets): read straight from /proc, no forks.

-- /proc/net/route -> the default route's interface | nil
function parse.default_iface(route)
  for iface, dest in route:gmatch("\n(%S+)%s+(%x+)") do
    if dest == "00000000" then return iface end
  end
  return nil
end

-- /proc/net/dev, interface -> rx bytes, tx bytes | nil
function parse.net_bytes(dev, iface)
  for line in dev:gmatch("[^\n]+") do
    local name, rest = line:match("^%s*([^:%s]+):(.*)$")
    if name == iface then
      local f = {}
      for n in rest:gmatch("%d+") do f[#f + 1] = tonumber(n) end
      return f[1], f[9]
    end
  end
  return nil
end

-- bytes per second -> "2.1M" | "312K" | "40B"
function parse.rate(bps)
  bps = math.max(0, bps)
  if bps >= 1048576 then return ("%.1fM"):format(bps / 1048576) end
  if bps >= 1024 then return ("%dK"):format(math.floor(bps / 1024)) end
  return ("%dB"):format(math.floor(bps))
end

-- /proc/meminfo -> used (total - available) as "9.3G" | nil
function parse.meminfo_used(mi)
  local total = tonumber(mi:match("MemTotal:%s+(%d+)"))
  local avail = tonumber(mi:match("MemAvailable:%s+(%d+)"))
  if not (total and avail) then return nil end
  return ("%.1fG"):format((total - avail) / 1048576)
end

-- /proc/meminfo -> used (total - available) percent, int | nil: `free -m`'s
-- used column over its total (procps 4), so the sidebar's mem cell reads
-- the same without spawning free
function parse.meminfo_pct(mi)
  local total = tonumber(mi:match("MemTotal:%s+(%d+)"))
  local avail = tonumber(mi:match("MemAvailable:%s+(%d+)"))
  if not (total and avail) or total == 0 then return nil end
  return math.floor((total - avail) / total * 100 + 0.5)
end

-- bytes per second -> "12M" | "312K" | "40B": the sidebar's compact
-- integer rate (it fits the 32px column; parse.rate is the nahui bar's)
function parse.rate_int(bps)
  bps = math.max(0, math.floor(bps))
  if bps > 1048576 then return ("%dM"):format(idiv(bps, 1048576)) end
  if bps > 1024 then return ("%dK"):format(idiv(bps, 1024)) end
  return ("%dB"):format(bps)
end

-- /sys/class/power_supply/BAT*/{capacity,status} contents ->
-- { pct, charging, level = "ok"|"low"|"critical" } | nil (no reading).
-- Only a discharging battery is low: "Unknown" and "Not charging" (plugged
-- in, held at a charge limit) never warn.
function parse.battery(capacity, status, low, critical)
  local pct = tonumber(tostring(capacity or ""):match("^%s*(%d+)"))
  if not pct then return nil end
  status = tostring(status or ""):match("^%s*(.-)%s*$")
  local level = "ok"
  if status == "Discharging" then
    if pct <= critical then level = "critical"
    elseif pct <= low then level = "low" end
  end
  return { pct = pct, charging = status == "Charging", level = level }
end

-- the level to warn about when it got worse since `prev`, else nil: one
-- toast per crossing, and plugging in (back to "ok") re-arms both
local RANK = { ok = 0, low = 1, critical = 2 }
function parse.battery_alert(prev, level)
  if RANK[level] > RANK[prev or "ok"] then return level end
  return nil
end

-- the level the next battery_alert compares with. While discharging it only
-- climbs: a reading jittering back over a threshold (15 -> 16 -> 15) must not
-- re-arm its toast; anything else (plugged in) resets it.
function parse.battery_armed(prev, level, discharging)
  if discharging and RANK[prev or "ok"] > RANK[level] then return prev end
  return level
end

-- the critical-battery action (#141), one poll after the crossing so the
-- toast shows first and plugging in can still stop it. `pending`: an action
-- is waiting; `alert`: battery_alert's result this poll; `level`: this poll's;
-- `acted`: the action already ran in this critical stretch (before a restart).
-- -> "arm" (wait a poll), "run", "cancel" (no longer critical) or nil.
-- ("critical" is only ever a discharging level, see parse.battery.)
function parse.battery_act(pending, alert, level, acted)
  if pending then return level == "critical" and "run" or "cancel" end
  if alert == "critical" and not acted then return "arm" end
  return nil
end

-- append v to ring, dropping the oldest beyond n samples; returns ring
function parse.spark_push(ring, v, n)
  ring[#ring + 1] = v
  while #ring > n do table.remove(ring, 1) end
  return ring
end

-- percents -> bar heights in 1..h px (an idle bar still shows)
function parse.spark_heights(ring, h)
  local out = {}
  for i, v in ipairs(ring) do out[i] = math.max(1, math.floor(v / 100 * h + 0.5)) end
  return out
end

return parse
