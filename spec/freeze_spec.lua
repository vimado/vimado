local freeze = require("vimado.freeze")

-- facts of an ordinary app of ours, on this host and in our pid namespace
local function facts(over)
  local f = { pid = 4242, own_pid = 100, machine = "garden", hostname = "garden", comm = "firefox",
    uid = 1001, own_uid = 1001, ns = "pid:[1]", own_ns = "pid:[1]", start = 777 }
  for k, v in pairs(over or {}) do f[k] = v end
  for k, v in pairs(over or {}) do if v == false then f[k] = nil end end
  return f
end

describe("freeze.refusal", function()
  it("accepts an ordinary app, with or without a machine name", function()
    assert.is_nil(freeze.refusal(facts()))
    assert.is_nil(freeze.refusal(facts({ machine = false })))
  end)
  it("refuses a client with no pid", function()
    assert.are.equal("no pid", freeze.refusal(facts({ pid = false })))
  end)
  it("refuses pids that would signal a group or init", function()
    for _, pid in ipairs({ 0, 1, -1, -4242 }) do
      assert.are.equal("no pid", freeze.refusal(facts({ pid = pid })))
    end
  end)
  it("refuses a non-integer pid", function()
    assert.are.equal("no pid", freeze.refusal(facts({ pid = 12.5 })))
    assert.are.equal("no pid", freeze.refusal(facts({ pid = "12" })))
  end)
  it("refuses awesome itself", function()
    assert.are.equal("awesome itself", freeze.refusal(facts({ pid = 100 })))
  end)
  it("refuses a client of another host (ssh -X): its pid names an unrelated process", function()
    assert.are.equal("client of another host", freeze.refusal(facts({ machine = "build01" })))
  end)
  it("takes the FQDN and the short name for the same host", function()
    assert.is_nil(freeze.refusal(facts({ machine = "garden.lan", hostname = "garden" })))
    assert.is_nil(freeze.refusal(facts({ machine = "localhost" })))
  end)
  it("fails closed: unreadable /proc refuses", function()
    for _, k in ipairs({ "comm", "uid", "start" }) do
      assert.are.equal("process not readable", freeze.refusal(facts({ [k] = false })), k)
    end
  end)
  it("refuses a process of another user", function()
    assert.are.equal("not your process", freeze.refusal(facts({ uid = 0 })))
    assert.are.equal("not your process", freeze.refusal(facts({ own_uid = false })))
  end)
  it("refuses another pid namespace (container, flatpak), and an unknown one", function()
    assert.are.equal("other pid namespace", freeze.refusal(facts({ ns = "pid:[4026]" })))
    assert.are.equal("other pid namespace", freeze.refusal(facts({ ns = false })))
    assert.are.equal("other pid namespace", freeze.refusal(facts({ own_ns = false })))
  end)
  it("refuses a process outside the trial window", function()
    assert.are.equal("not in this trial window", freeze.refusal(facts({ outside = true })))
  end)
  it("refuses session and system daemons by comm, including the 15-char truncation", function()
    for _, comm in ipairs({ "awesome", "Xephyr", "Xvfb", "xpra", "xss-lock", "i3lock", "picom",
      "polkit-gnome-au", "pipewire", "wireplumber", "pulseaudio", "gpg-agent", "ssh-agent",
      "gnome-keyring-d", "sshd" }) do
      assert.is_truthy(freeze.refusal(facts({ comm = comm })), comm)
    end
  end)
end)

describe("freeze.same_host", function()
  it("compares equal names or first labels, case-blind", function()
    assert.is_true(freeze.same_host("Garden.lan", "garden"))
    assert.is_false(freeze.same_host("build01", "garden"))
    assert.is_false(freeze.same_host("garden", nil))
    assert.is_false(freeze.same_host("garden", ""))
  end)
end)

describe("freeze.parse_start", function()
  it("reads field 22 of /proc/<pid>/stat", function()
    assert.are.equal(123456,
      freeze.parse_start("42 (sleep) S 1 42 42 0 -1 4194304 100 0 0 0 0 0 0 0 20 0 1 0 123456 1 2 3"))
  end)
  it("survives spaces and parens in comm", function()
    assert.are.equal(99,
      freeze.parse_start("42 (a b) c) R 1 42 42 0 -1 4194304 100 0 0 0 0 0 0 0 20 0 1 0 99 1 2 3"))
  end)
  it("is nil for nothing or a short line", function()
    assert.is_nil(freeze.parse_start(nil))
    assert.is_nil(freeze.parse_start("42 (x) S 1 2"))
  end)
end)

describe("freeze.parse_uid", function()
  it("reads the real uid", function()
    assert.are.equal(1001, freeze.parse_uid("Name:\tx\nUid:\t1001\t1001\t1001\t1001\nGid:\t1\n"))
    assert.are.equal(0, freeze.parse_uid("Uid:\t0\t0\t0\t0\n"))
  end)
  it("is nil when missing", function() assert.is_nil(freeze.parse_uid(nil)) end)
end)

describe("freeze.format_state / parse_state", function()
  it("round-trips pid -> start time", function()
    local m = { [4242] = 777, [12] = 5 }
    assert.are.same(m, freeze.parse_state(freeze.format_state(m)))
    assert.are.equal("", freeze.format_state({}))
  end)
  it("ignores junk and pids that would signal a group", function()
    assert.are.same({ [7] = 8 }, freeze.parse_state("garbage\n7 8\n0 5\n1 5\n"))
    assert.are.same({}, freeze.parse_state(nil))
  end)
end)

local function cl(pid, valid) return { pid = pid, valid = valid } end

describe("freeze.group / orphaned", function()
  it("collects every live client of a pid", function()
    local a, b, c, dead = cl(7), cl(7), cl(8), cl(7, false)
    assert.are.same({ a, b }, freeze.group({ a, b, c, dead }, 7))
  end)
  it("is orphaned when no other live client shares the pid", function()
    local a, b = cl(7), cl(8)
    assert.is_true(freeze.orphaned({ a, b }, a))
  end)
  it("is not orphaned while a sibling remains", function()
    local a, b = cl(7), cl(7)
    assert.is_false(freeze.orphaned({ a, b }, a))
    assert.is_true(freeze.orphaned({ a, cl(7, false) }, a))
  end)
end)

describe("freeze.has_env", function()
  local environ = "HOME=/home/u\0DISPLAY=:5\0OLD_DISPLAY=:0\0"
  it("matches a whole variable", function()
    assert.is_true(freeze.has_env(environ, "DISPLAY", ":5"))
    assert.is_true(freeze.has_env("DISPLAY=:5", "DISPLAY", ":5"))
    assert.is_false(freeze.has_env(environ, "DISPLAY", ":0"))
    assert.is_false(freeze.has_env(environ, "DISPLAY", ":"))
    assert.is_false(freeze.has_env("DISPLAY=:50\0", "DISPLAY", ":5"))
  end)
  it("is false for an unreadable environment or an unset variable", function()
    assert.is_false(freeze.has_env(nil, "DISPLAY", ":5"))
    assert.is_false(freeze.has_env(environ, "DISPLAY", nil))
  end)
end)

describe("freeze.state_name", function()
  it("keeps a trial window off the real session's file", function()
    assert.are.equal("frozen", freeze.state_name(false, ":0"))
    assert.are.equal("frozen-5", freeze.state_name(true, ":5"))
    assert.are.equal("frozen-5.0", freeze.state_name(true, "host:5.0"))
  end)
end)
