local parse = require("vimado.widgets.parse")

describe("parse.cpu", function()
  it("computes busy percent from two /proc/stat snapshots", function()
    local a = parse.cpu_times("cpu  100 0 100 800 0 0 0 0 0 0")
    local b = parse.cpu_times("cpu  150 0 150 900 0 0 0 0 0 0")
    -- total delta = 200, idle delta = 100 -> 50% busy
    assert.are.equal(50, parse.cpu_pct(a, b))
  end)
  it("returns 0 when nothing changed", function()
    local a = parse.cpu_times("cpu 1 1 1 1 0 0 0 0")
    assert.are.equal(0, parse.cpu_pct(a, a))
  end)
end)

describe("parse.mem", function()
  it("parses `free -m` into used/total GB + pct", function()
    local out = "              total        used        free\nMem:          64000       16000       48000\nSwap:          8000           0        8000\n"
    local m = parse.mem(out)
    assert.are.equal(63, m.total)         -- 64000/1024 ~= 62.5 -> 63
    assert.are.equal(25, m.pct)           -- 16000/64000
    assert.is_true(m.used > 15 and m.used < 16)
  end)
  it("returns nil on garbage", function()
    assert.is_nil(parse.mem("nope"))
  end)
end)

describe("parse.gpu", function()
  it("parses an nvidia-smi utilization value", function()
    assert.are.equal(78, parse.gpu("78"))
    assert.are.equal(78, parse.gpu("78 %"))
  end)
  it("returns nil when there is no number", function()
    assert.is_nil(parse.gpu(""))
  end)
end)

describe("parse.mpc_status", function()
  it("parses track, state and percent from `mpc status`", function()
    local out = "Kenshi Yonezu - Lemon\n[playing] #3/12   1:23/4:56 (28%)\nvolume: 64%   repeat: off\n"
    local m = parse.mpc_status(out)
    assert.are.equal("Kenshi Yonezu - Lemon", m.track)
    assert.is_true(m.playing)
    assert.are.equal(28, m.pct)
  end)
  it("reports paused", function()
    local m = parse.mpc_status("A - B\n[paused]  #1/2   0:10/3:00 (5%)\nvolume: n/a\n")
    assert.is_false(m.playing)
    assert.are.equal(5, m.pct)
  end)
  it("returns nil when stopped or on garbage", function()
    assert.is_nil(parse.mpc_status("volume: 64%   repeat: off   random: off\n"))
    assert.is_nil(parse.mpc_status(""))
  end)
end)

describe("nahui bar parsers", function()
  local route = "Iface\tDestination\tGateway\tFlags\n"
    .. "wlan0\t0058DA0A\t00000000\t0001\n"
    .. "enp5s0\t00000000\t0158DA0A\t0003\n"
  local dev = "Inter-|   Receive |  Transmit\n face |bytes packets|bytes packets\n"
    .. "    lo: 2508883   40626    0    0    0     0          0         0  2508883   40626 0 0 0 0 0 0\n"
    .. "enp5s0: 4265709884 1172595    0    0    0     0          0         0 3183788800  931808 0 0 0 0 0 0\n"

  it("finds the default-route interface in /proc/net/route", function()
    assert.are.equal("enp5s0", parse.default_iface(route))
    assert.is_nil(parse.default_iface("Iface\tDestination\nwlan0\t0058DA0A\n"))
  end)

  it("reads an interface's rx/tx bytes from /proc/net/dev", function()
    local rx, tx = parse.net_bytes(dev, "enp5s0")
    assert.are.equal(4265709884, rx)
    assert.are.equal(3183788800, tx)
    assert.is_nil(parse.net_bytes(dev, "wlan0"))
  end)

  it("formats a byte rate like the design (2.1M, 312K, 40B)", function()
    assert.are.equal("2.1M", parse.rate(2.1 * 1048576))
    assert.are.equal("312K", parse.rate(312 * 1024 + 100))
    assert.are.equal("40B", parse.rate(40))
    assert.are.equal("0B", parse.rate(-5))
  end)

  it("reads used memory in GB from /proc/meminfo", function()
    local mi = "MemTotal:       10165696 kB\nMemFree:  2124584 kB\nMemAvailable:    5019512 kB\n"
    assert.are.equal("4.9G", parse.meminfo_used(mi))
    assert.is_nil(parse.meminfo_used("nope"))
  end)

  it("reads the used memory percent from /proc/meminfo, like free -m", function()
    local mi = "MemTotal:       10165696 kB\nMemFree:  2124584 kB\nMemAvailable:    5019512 kB\n"
    assert.are.equal(51, parse.meminfo_pct(mi))
    assert.is_nil(parse.meminfo_pct("MemTotal: 0 kB\nMemAvailable: 0 kB\n"))
    assert.is_nil(parse.meminfo_pct("nope"))
  end)

  it("formats the sidebar's integer byte rate (net-rate.sh's old output)", function()
    assert.are.equal("2M", parse.rate_int(2.9 * 1048576))
    assert.are.equal("1024K", parse.rate_int(1048576))
    assert.are.equal("312K", parse.rate_int(312 * 1024 + 100))
    assert.are.equal("1024B", parse.rate_int(1024))
    assert.are.equal("40B", parse.rate_int(40.7))
    assert.are.equal("0B", parse.rate_int(-5))
  end)

  it("keeps the last n samples and maps them to bar heights", function()
    local ring = {}
    for i = 1, 20 do parse.spark_push(ring, i * 5, 15) end
    assert.are.equal(15, #ring)
    assert.are.equal(30, ring[1])
    local h = parse.spark_heights({ 0, 50, 100 }, 12)
    assert.are.same({ 1, 6, 12 }, h)
  end)
end)

describe("parse.battery", function()
  local function b(cap, status) return parse.battery(cap, status, 15, 5) end
  it("reads a full, plugged-in battery as ok", function()
    assert.are.same({ pct = 100, charging = false, level = "ok" }, b("100\n", "Full\n"))
    assert.are.same({ pct = 80, charging = true, level = "ok" }, b("80\n", "Charging\n"))
  end)
  it("levels a discharging battery by the thresholds", function()
    assert.are.equal("ok", b("16", "Discharging").level)
    assert.are.equal("low", b("15", "Discharging").level)
    assert.are.equal("low", b("6", "Discharging").level)
    assert.are.equal("critical", b("5", "Discharging").level)
    assert.are.equal("critical", b("0", "Discharging").level)
  end)
  it("never warns while charging, held at a limit or unknown", function()
    assert.are.equal("ok", b("3", "Charging").level)
    assert.are.equal("ok", b("3", "Not charging").level)
    assert.are.equal("ok", b("3", "Unknown").level)
    assert.are.equal("ok", b("3", nil).level)
  end)
  it("is nil without a capacity (missing file, garbage)", function()
    assert.is_nil(b(nil, "Discharging"))
    assert.is_nil(b("", "Discharging"))
    assert.is_nil(b("n/a", "Discharging"))
  end)
end)

describe("parse.battery_alert", function()
  it("warns once per crossing and re-arms on ok", function()
    assert.is_nil(parse.battery_alert(nil, "ok"))
    assert.are.equal("low", parse.battery_alert(nil, "low"))
    assert.are.equal("low", parse.battery_alert("ok", "low"))
    assert.is_nil(parse.battery_alert("low", "low"))
    assert.are.equal("critical", parse.battery_alert("low", "critical"))
    assert.are.equal("critical", parse.battery_alert("ok", "critical"))
    assert.is_nil(parse.battery_alert("critical", "critical"))
    assert.is_nil(parse.battery_alert("critical", "low"))
    assert.is_nil(parse.battery_alert("low", "ok"))
  end)

  it("stays armed while discharging, resets when plugged in", function()
    assert.are.equal("low", parse.battery_armed("low", "ok", true))
    assert.are.equal("critical", parse.battery_armed("critical", "low", true))
    assert.are.equal("critical", parse.battery_armed("low", "critical", true))
    assert.are.equal("ok", parse.battery_armed("low", "ok", false))
    assert.are.equal("low", parse.battery_armed(nil, "low", true))
  end)
end)

describe("parse.battery_act (#141)", function()
  it("arms at the critical crossing and runs one poll later", function()
    assert.are.equal("arm", parse.battery_act(nil, "critical", "critical"))
    assert.are.equal("run", parse.battery_act(true, nil, "critical"))
  end)

  it("cancels when plugged in or back above critical before the grace ends", function()
    assert.are.equal("cancel", parse.battery_act(true, nil, "ok"))
    assert.are.equal("cancel", parse.battery_act(true, nil, "low"))
  end)

  it("does nothing on a low crossing or while staying critical", function()
    assert.is_nil(parse.battery_act(nil, "low", "low"))
    assert.is_nil(parse.battery_act(nil, nil, "critical"))
    assert.is_nil(parse.battery_act(nil, nil, "ok"))
  end)

  it("doesn't arm again after a restart in the same critical stretch", function()
    -- a mod+ctrl+r rebuilds the state: the crossing shows again, the marker says acted
    assert.is_nil(parse.battery_act(nil, "critical", "critical", true))
    assert.are.equal("arm", parse.battery_act(nil, "critical", "critical", false))
  end)

  it("fires once per crossing through the armed level", function()
    -- discharging 6 -> 5 -> 5 -> 4 (critical = 5): one arm, one run, then quiet
    local armed, pending, runs = "low", nil, 0
    for _, pct in ipairs({ 6, 5, 5, 4, 4 }) do
      local b = parse.battery(tostring(pct), "Discharging", 15, 5)
      local alert = parse.battery_alert(armed, b.level)
      local act = parse.battery_act(pending, alert, b.level)
      if act == "arm" then pending = true
      elseif act == "run" then pending = nil; runs = runs + 1
      elseif act == "cancel" then pending = nil end
      armed = parse.battery_armed(armed, b.level, true)
    end
    assert.are.equal(1, runs)
  end)
end)
