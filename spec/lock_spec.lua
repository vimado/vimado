local lock = require("vimado.lock")
local tokens = require("vimado.tokens")

describe("lock", function()
  it("gives every theme an i3lock colour: surface-0 without the #", function()
    for id, th in pairs(tokens.themes) do
      local c = lock.color(id)
      assert.is_truthy(c:match("^%x%x%x%x%x%x$"), id .. ": " .. c)
      assert.are.equal(th.surface_0:sub(2), c)
    end
  end)

  it("rejects an unknown theme", function()
    assert.has_error(function() lock.color("nope") end, "lock: unknown theme 'nope'")
  end)

  describe("argv (swaylock, #404)", function()
    local function option(argv, name)
      for _, a in ipairs(argv) do
        local v = a:match("^%-%-" .. name:gsub("%-", "%%-") .. "=(.*)$")
        if v then return v end
      end
    end

    it("daemonizes once locked, on the i3lock ground", function()
      for id in pairs(tokens.themes) do
        local argv = lock.argv(id)
        assert.are.equal("swaylock", argv[1])
        assert.are.equal("-f", argv[2])
        assert.are.equal(lock.color(id), option(argv, "color"))
      end
    end)

    it("maps the indicator to the theme's colours", function()
      local th = tokens.themes["nahui-midnight"]
      local argv = lock.argv("nahui-midnight")
      assert.are.equal(th.accent:sub(2), option(argv, "key-hl-color"))
      assert.are.equal(th.danger:sub(2), option(argv, "ring-wrong-color"))
      assert.are.equal(th.fg_1:sub(2), option(argv, "text-color"))
    end)

    it("is safe to join into a shell command, for swayidle", function()
      for id in pairs(tokens.themes) do
        for _, a in ipairs(lock.argv(id)) do
          assert.is_truthy(a:match("^[%w=%-]+$"), id .. ": " .. a)
        end
      end
    end)

    it("rejects an unknown theme", function()
      assert.has_error(function() lock.argv("nope") end, "lock: unknown theme 'nope'")
    end)
  end)

  describe("idle_argv (#85)", function()
    it("sets the screensaver timeout and cycle", function()
      assert.are.same({ "xset", "s", "600", "600" }, lock.idle_argv(600))
    end)
    it("turns the screensaver off at 0", function()
      assert.are.same({ "xset", "s", "off" }, lock.idle_argv(0))
    end)
  end)

  describe("command (#88)", function()
    local id = next(tokens.themes)
    it("keeps loginctl lock-session in a logind session", function()
      assert.are.equal("loginctl lock-session", lock.command("loginctl lock-session", "4", id))
    end)
    it("runs i3lock in the theme colour without one", function()
      local want = "i3lock --color=" .. lock.color(id)
      assert.are.equal(want, lock.command("loginctl lock-session", nil, id))
      assert.are.equal(want, lock.command("loginctl lock-session", "", id))
    end)
    it("leaves a user's own locker alone", function()
      assert.are.equal("slock", lock.command("slock", nil, id))
      assert.are.equal("slock", lock.command("slock", "4", id, true))
    end)
    it("runs swaylock on somewm, with or without a logind session", function()
      local want = table.concat(lock.argv(id), " ")
      assert.are.equal(want, lock.command("loginctl lock-session", nil, id, true))
      assert.are.equal(want, lock.command("loginctl lock-session", "4", id, true))
    end)
  end)
end)
