-- bin/vimado-somewm refuses a somewm built on a Lua vimado does not run on (#447, #455).
-- somewm and ldd are stubs in a PATH of their own: no somewm needed.

local function sh(cmd)
  local p = assert(io.popen(cmd))
  local out = p:read("*a")
  p:close()
  return out
end

local function write(path, body)
  local f = assert(io.open(path, "w"))
  f:write(body)
  f:close()
end

local function lines(...) return table.concat({ ... }, "\n") .. "\n" end

describe("bin/vimado-somewm Lua check", function()
  local dir, bash

  setup(function()
    bash = sh("command -v bash"):gsub("%s+$", "")
    dir = sh("mktemp -d"):gsub("%s+$", "")
    sh(("for t in dirname readlink; do ln -s \"$(command -v $t)\" '%s/'; done"):format(dir))
  end)

  teardown(function() sh(("rm -r '%s'"):format(dir)) end)

  -- version: `somewm --version`'s Lua line, nil for a somewm that prints none;
  -- libs: what the stub ldd lists, nil for no ldd at all
  local function run(version, libs, args)
    sh(("rm -f '%s/somewm' '%s/ldd'"):format(dir, dir))
    write(dir .. "/somewm", lines("#!/bin/sh",
      'if [ "$1" = --version ]; then',
      version and ("  echo '**Lua:** " .. version .. "'") or "  exit 1",
      "else echo \"STARTED desktop=$XDG_CURRENT_DESKTOP args=$*\"; fi"))
    if libs then
      local body = { "#!/bin/sh" }
      for _, lib in ipairs(libs) do
        body[#body + 1] = ("echo '\t%s => /usr/lib/%s (0x0)'"):format(lib, lib)
      end
      write(dir .. "/ldd", lines((table.unpack or unpack)(body)))
    end
    sh(("chmod +x '%s/somewm'; [ ! -e '%s/ldd' ] || chmod +x '%s/ldd'"):format(dir, dir, dir))
    local out = sh(("env -i PATH='%s' XDG_CONFIG_HOME='%s' DBUS_SESSION_BUS_ADDRESS=x "
      .. "'%s' bin/vimado-somewm %s 2>&1; echo \"rc=$?\""):format(dir, dir, bash, args or ""))
    return out, tonumber(out:match("rc=(%d+)"))
  end

  local function refused(out, code)
    assert.are.equal(1, code, out)
    assert.is_nil(out:find("STARTED", 1, true))
    assert.truthy(out:find("-Dlua_pkg=lua5.3", 1, true))
    assert.truthy(out:find("INSTALL.md#somewm", 1, true))
  end

  local function started(out, code)
    assert.are.equal(0, code, out)
    assert.truthy(out:find("STARTED", 1, true))
  end

  describe("by ldd, when somewm prints no Lua version", function()
    it("starts a LuaJIT build, whose libinput brings its own Lua", function()
      started(run(nil, { "libluajit-5.1.so.2" }))
      started(run(nil, { "libluajit-5.1.so.2", "liblua.so.5.5" }))
    end)

    it("refuses plain Lua 5.1 and 5.2, under either soname", function()
      refused(run(nil, { "liblua5.1.so.5.1" }))
      refused(run(nil, { "liblua.so.5.1" }))
      refused(run(nil, { "liblua5.2.so.5.2" }))
      refused(run(nil, { "liblua.so.5.2", "liblua.so.5.5" }))
    end)

    it("starts a 5.3 or 5.4 build", function()
      started(run(nil, { "liblua5.3.so.5.3" }))
      started(run(nil, { "liblua.so.5.4" }))
    end)

    it("starts a 5.3 build whose dependencies pull in LuaJIT", function()
      started(run(nil, { "liblua5.3.so.5.3", "libluajit-5.1.so.2" }))
    end)

    it("warns and starts without ldd", function()
      local out, code = run(nil, nil)
      started(out, code)
      assert.truthy(out:find("cannot tell", 1, true))
    end)
  end)

  describe("by somewm --version", function()
    it("refuses plain Lua 5.1 and 5.2, whatever ldd says", function()
      refused(run("Lua 5.1 (compiled: Lua 5.1.5)", { "libluajit-5.1.so.2" }))
      refused(run("Lua 5.2 (compiled: Lua 5.2.4)", nil))
    end)

    it("starts LuaJIT, 5.3 and 5.4, whatever ldd says", function()
      started(run("LuaJIT 2.1.1795877850 (compiled: Lua 5.1.4)", { "liblua5.1.so.5.1" }))
      started(run("Lua 5.3 (compiled: Lua 5.3.6)", { "libluajit-5.1.so.2" }))
      started(run("Lua 5.4 (compiled: Lua 5.4.7)", nil))
    end)
  end)

  it("names somewm, then vimado, as the desktop (#458)", function()
    local out = run("Lua 5.3 (compiled: Lua 5.3.6)", nil)
    assert.truthy(out:find("desktop=somewm:vimado ", 1, true), out)
  end)

  it("loads its own tree's rc.lua, or -c's (#824)", function()
    local here = sh("pwd -P"):gsub("%s+$", "")
    local lua = "Lua 5.3 (compiled: Lua 5.3.6)"
    local out = run(lua, nil, "-d")
    assert.truthy(out:find("args=-c " .. here .. "/rc.lua -d\n", 1, true), out)
    write(dir .. "/mine.lua", "")
    out = run(lua, nil, ("-c '%s/mine.lua' -d"):format(dir))
    assert.truthy(out:find("args=-c " .. dir .. "/mine.lua -d\n", 1, true), out)
    local _, code = run(lua, nil, "-c /nonexistent/rc.lua")
    assert.are.equal(1, code)
  end)
end)
