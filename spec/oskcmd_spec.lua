local oskcmd = require("vimado.oskcmd")
local tokens = require("vimado.tokens")

describe("oskcmd", function()
  it("cmd is nil for vimado's own keyboard", function()
    assert.is_nil(oskcmd.cmd({}))
    assert.is_nil(oskcmd.argv({}, "manga-kami"))
  end)

  it("normalises a program name to an argv", function()
    assert.are.same({ "onboard" }, oskcmd.cmd({ cmd = "onboard" }))
  end)

  it("tells the kind by the program's basename", function()
    assert.equal("onboard", oskcmd.kind({ "/usr/bin/onboard" }))
    assert.equal("wvkbd", oskcmd.kind({ "wvkbd-mobintl" }))
    assert.equal("wvkbd", oskcmd.kind({ "/usr/bin/wvkbd-deskintl", "-L", "3" }))
    assert.equal("other", oskcmd.kind({ "squeekboard" }))
    assert.equal("other", oskcmd.kind(nil))
  end)

  it("rejects bad cmds", function()
    assert.is_nil(oskcmd.check({}))
    assert.is_nil(oskcmd.check({ layout = "x" }))  -- the widget's keys, #464
    assert.is_truthy(oskcmd.check({ cmd = "" }))
    assert.is_truthy(oskcmd.check({ cmd = { "a", b = "c" } }))
    assert.is_truthy(oskcmd.check({ cmd = { " " } }))
    assert.is_truthy(oskcmd.check(3))
  end)

  describe("argv", function()
    it("themes wvkbd from the tokens in every theme", function()
      for id, th in pairs(tokens.themes) do
        local argv = oskcmd.argv({ cmd = { "wvkbd-mobintl", "-L", "300" } }, id, { font = "Iosevka 9" })
        assert.are.same({ "wvkbd-mobintl", "-L", "300",
          "--bg", th.surface_0:sub(2), "--fg", th.surface_2:sub(2), "--fg-sp", th.surface_3:sub(2),
          "--text", th.fg_1:sub(2), "--text-sp", th.fg_2:sub(2),
          "--press", th.accent:sub(2), "--press-sp", th.accent_hover:sub(2),
          "--text-press", th.accent_fg:sub(2), "--text-press-sp", th.accent_fg:sub(2),
          "--fn", "Iosevka 9" }, argv)
      end
    end)

    it("leaves a flag the user set", function()
      local argv = oskcmd.argv({ cmd = { "wvkbd-mobintl", "--bg", "000000", "--fn=Mono 9" } }, "manga-kami", { font = "X 9" })
      local n = 0
      for _, a in ipairs(argv) do if a == "--bg" then n = n + 1 end end
      assert.equal(1, n)
      assert.equal("000000", argv[3])
      for _, a in ipairs(argv) do assert.is_not.equal("--fn", a) end
    end)

    it("omits --fn without a font", function()
      for _, a in ipairs(oskcmd.argv({ cmd = "wvkbd-mobintl" }, "manga-kami")) do assert.is_not.equal("--fn", a) end
    end)

    it("leaves Onboard's and other programs' argv as given", function()
      assert.are.same({ "onboard", "-m" }, oskcmd.argv({ cmd = { "onboard", "-m" } }, "manga-kami"))
      assert.are.same({ "squeekboard" }, oskcmd.argv({ cmd = "squeekboard" }, "manga-kami"))
    end)

    it("does not alter the user's table", function()
      local osk = { cmd = { "wvkbd-mobintl" } }
      oskcmd.argv(osk, "manga-kami")
      assert.are.same({ "wvkbd-mobintl" }, osk.cmd)
    end)

    it("rejects an unknown theme for wvkbd", function()
      assert.has_error(function() oskcmd.argv({ cmd = "wvkbd-mobintl" }, "nope") end)
    end)
  end)

  describe("step", function()
    it("shows wvkbd by SIGUSR2, hides by SIGUSR1", function()
      assert.are.same({ signal = "USR2" }, oskcmd.step("wvkbd", "show"))
      assert.are.same({ signal = "USR1" }, oskcmd.step("wvkbd", "hide"))
      assert.are.same({ "kill", "-USR2", "42" }, oskcmd.kill_argv({ signal = "USR2" }, 42))
    end)

    it("drives Onboard through its D-Bus interface", function()
      local show = oskcmd.step("onboard", "show").argv
      assert.equal("busctl", show[1])
      assert.equal("Show", show[#show])
      assert.equal("Hide", oskcmd.step("onboard", "hide").argv[#show])
    end)

    it("knows nothing of other programs", function()
      assert.is_nil(oskcmd.step("other", "show"))
    end)

    it("rejects an unknown action", function()
      assert.has_error(function() oskcmd.step("wvkbd", "toggle") end)
    end)
  end)
end)
