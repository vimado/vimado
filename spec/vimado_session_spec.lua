-- bin/vimado-session.sh against a stub systemctl that logs its arguments and the
-- desktop it was handed: which targets start, and what the manager imports (#458)

local function sh(cmd)
  local p = assert(io.popen(cmd))
  local out = p:read("*a")
  p:close()
  return out
end

local function count(text, what)
  local n, at = 0, 1
  while true do
    local a, b = text:find(what, at, true)
    if not a then return n end
    n, at = n + 1, b + 1
  end
end

-- the drop-in on the XDG entries of apps vimado has a unit for
describe("systemd/user/xdg-twin.conf", function()
  it("skips the entry under vimado only", function()
    local cmd
    for line in io.lines("systemd/user/xdg-twin.conf") do cmd = cmd or line:match("^ExecCondition=(.+)$") end
    cmd = assert(cmd):gsub("%$%$", "$")  -- systemd's escape
    local function skipped(desktop)
      return sh(("env -i XDG_CURRENT_DESKTOP='%s' %s; echo $?"):format(desktop, cmd)) == "1\n"
    end
    assert.is_true(skipped("awesome:vimado"))
    assert.is_true(skipped("somewm:vimado"))
    assert.is_true(skipped("vimado"))
    assert.is_false(skipped("KDE"))
    assert.is_false(skipped("vimadofoo"))
    assert.is_false(skipped(""))
  end)
end)

describe("bin/vimado-session.sh", function()
  local dir, stub

  -- no dbus-update-activation-environment: the script's PATH is the stub's and
  -- links to the tools it needs
  setup(function()
    dir = sh("mktemp -d"):gsub("%s+$", "")
    stub = dir .. "/bin"
    sh(("mkdir -p '%s' '%s/run'"):format(stub, dir))
    sh(("for t in bash cat mkdir id; do ln -s \"$(command -v $t)\" '%s/'; done"):format(stub))
    local f = assert(io.open(stub .. "/systemctl", "w"))
    f:write("#!/bin/sh\n", 'echo "$* [$XDG_CURRENT_DESKTOP]" >>"$LOG"\n',
      'case "$*" in *vimado-autostart.target*) exit "${AUTOSTART_RC:-0}";; *try-restart*) exit "${LOCK_RC:-0}";; esac\n')
    f:close()
    sh(("chmod +x '%s/systemctl'"):format(stub))
  end)

  teardown(function() sh(("rm -r '%s'"):format(dir)) end)

  -- -> what systemctl was called with, the exit code
  local function run(args, env)
    sh(("rm -f '%s/log'; touch '%s/log'"):format(dir, dir))
    local out = sh(("env -i PATH='%s' LOG='%s/log' XDG_RUNTIME_DIR='%s/run' DISPLAY=:9 %s "
      .. "bash bin/vimado-session.sh %s 2>&1; echo \"rc=$?\""):format(stub, dir, dir, env or "", args))
    local f = assert(io.open(dir .. "/log"))
    local log = f:read("*a")
    f:close()
    return log, tonumber(out:match("rc=(%d+)")), out
  end

  it("starts the autostart target only when asked", function()
    local log, code, out = run("start 112233 autostart")
    assert.are.equal(0, code, out)
    assert.are.equal(1, count(log, "start --no-block vimado-session.target"))
    assert.are.equal(1, count(log, "start --no-block vimado-autostart.target"))
    -- one left active by a vimado that died would start nothing: stopped first
    assert.truthy(log:find("stop vimado%-autostart%.target xdg%-desktop%-autostart%.target.*start %-%-no%-block vimado%-autostart"))

    log, code = run("start 112233")  -- a restart
    assert.are.equal(0, code)
    assert.are.equal(1, count(log, "start --no-block vimado-session.target"))
    assert.are.equal(0, count(log, "vimado-autostart.target"))
  end)

  it("keeps the session when the target is missing", function()
    local log, code = run("start 112233 autostart", "AUTOSTART_RC=5")
    assert.are.equal(0, code)
    assert.are.equal(1, count(log, "start --no-block vimado-session.target"))
  end)

  it("starts the session without vimado-xss-lock.service", function()
    sh(("rm -f '%s/run/vimado/session.env'"):format(dir))  -- a login's first start
    local log, code = run("start 112233 autostart", "LOCK_RC=5")
    assert.are.equal(0, code)
    assert.are.equal(1, count(log, "try-restart vimado-xss-lock.service"))
    assert.are.equal(1, count(log, "start --no-block vimado-session.target"))
    assert.are.equal(1, count(log, "start --no-block vimado-autostart.target"))
  end)

  it("refuses another third argument", function()
    local log, code = run("start 112233 nope")
    assert.are.equal(2, code)
    assert.are.equal(0, count(log, "start"))
  end)

  it("does nothing with VIMADO_SESSION=0", function()
    local log, code = run("start 112233 autostart", "VIMADO_SESSION=0")
    assert.are.equal(0, code)
    assert.are.equal("", log)
  end)

  it("names vimado in XDG_CURRENT_DESKTOP, after the window manager", function()
    local function desktop(env)
      local log = run("start 112233", env)
      local line = log:match("[^\n]*import%-environment[^\n]*")
      assert.truthy(line:find("XDG_CURRENT_DESKTOP", 1, true), line)
      return line:match("%[(.*)%]")
    end
    assert.are.equal("awesome:vimado", desktop())
    assert.are.equal("foo:vimado", desktop("XDG_CURRENT_DESKTOP=foo"))
    assert.are.equal("somewm:vimado", desktop("WAYLAND_DISPLAY=wayland-1"))
    assert.are.equal("somewm:vimado", desktop("WAYLAND_DISPLAY=wayland-1 XDG_CURRENT_DESKTOP=somewm"))
    assert.are.equal("vimado:awesome", desktop("XDG_CURRENT_DESKTOP=vimado:awesome"))  -- once only
  end)
end)
