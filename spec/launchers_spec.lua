-- bin/vimado and bin/vimado-awesome, called through a symlink as an install has them (#824).
-- awesome is a stub that prints how it was started.

local function sh(cmd)
  local p = assert(io.popen(cmd))
  local out = p:read("*a")
  p:close()
  return out
end

describe("launchers", function()
  local dir, here

  setup(function()
    here = sh("pwd -P"):gsub("%s+$", "")
    dir = sh("mktemp -d"):gsub("%s+$", "")
    sh(("mkdir -p '%s/bin' '%s/conf/environment.d'; ln -s '%s'/bin/vimado* '%s/bin/'"):format(dir, dir, here, dir))
    local f = assert(io.open(dir .. "/bin/awesome", "w"))
    f:write('#!/bin/sh\necho "args=$* desktop=$XDG_CURRENT_DESKTOP askpass=$SSH_ASKPASS"\n')
    f:close()
    sh(("chmod +x '%s/bin/awesome'"):format(dir))
  end)

  teardown(function() sh(("rm -r '%s'"):format(dir)) end)

  -- -> output, exit code
  local function run(cmd, env)
    local out = sh(("env -u XDG_CURRENT_DESKTOP -u SSH_ASKPASS PATH='%s/bin':\"$PATH\" XDG_CONFIG_HOME='%s/conf' %s %s 2>&1; "
      .. "echo \"rc=$?\""):format(dir, dir, env or "", cmd))
    return out:gsub("rc=%d+\n$", ""), tonumber(out:match("rc=(%d+)\n$"))
  end

  describe("vimado-awesome", function()
    it("loads its own tree's rc.lua and names the desktop", function()
      assert.are.equal(("args=-c %s/rc.lua --replace desktop=awesome:vimado askpass=\n"):format(here),
        (run("vimado-awesome --replace")))
    end)

    it("keeps a desktop the login named", function()
      assert.truthy(run("vimado-awesome", "XDG_CURRENT_DESKTOP=vimado"):find("desktop=vimado ", 1, true))
    end)

    it("reads the session env file", function()
      local f = assert(io.open(dir .. "/conf/environment.d/90-vimado.conf", "w"))
      f:write("SSH_ASKPASS=/x/askpass\n")
      f:close()
      assert.truthy(run("vimado-awesome"):find("askpass=/x/askpass", 1, true))
    end)
  end)

  describe("vimado", function()
    it("prints the version", function()
      assert.are.equal("vimado " .. require("vimado.version") .. "\n", (run("vimado --version")))
    end)

    it("runs a command with its options", function()
      local out, code = run("vimado theme noon", "DISPLAY=:9")
      assert.are.equal(1, code)
      assert.truthy(out:find("unknown mode 'noon'", 1, true), out)
    end)

    it("refuses anything else with the usage", function()
      for _, args in ipairs({ "", "session.sh stop", "../install.sh" }) do
        local out, code = run("vimado " .. args)
        assert.are.equal(2, code)
        assert.truthy(out:find("Usage: vimado setup", 1, true), out)
      end
    end)
  end)
end)
