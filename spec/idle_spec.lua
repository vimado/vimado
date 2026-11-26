local idle = require("vimado.idle")

-- `xset q` tails: NO_DPMS from Xephyr (xorg-server 21.1); DPMS in the layout of
-- xset.c (no DPMS-capable server here: Xephyr, Xvfb, Xorg dummy all lack it)
local NO_DPMS = [[
Screen Saver:
  prefer blanking:  yes    allow exposures:  yes
  timeout:  600    cycle:  600
Colors:
  default colormap:  0x20    BlackPixel:  0x0    WhitePixel:  0xffffff
Font Path:
  built-ins
DPMS (Display Power Management Signaling):
  Server does not have the DPMS Extension
]]
local DPMS = [[
Screen Saver:
  prefer blanking:  yes    allow exposures:  yes
  timeout:  600    cycle:  600
DPMS (Display Power Management Signaling):
  Standby: 900    Suspend: 900    Off: 900
  DPMS is Enabled
  Monitor is On
]]

describe("idle (#141)", function()
  describe("dpms_argv", function()
    it("sets standby, suspend and off to the blank timeout", function()
      assert.are.same({ "xset", "dpms", "900", "900", "900" }, idle.dpms_argv(900))
    end)
    it("turns DPMS off for 0", function()
      assert.are.same({ "xset", "-dpms" }, idle.dpms_argv(0))
    end)
  end)

  describe("has_dpms", function()
    it("reads xset q, not the exit code", function()
      assert.is_false(idle.has_dpms(NO_DPMS))
      assert.is_true(idle.has_dpms(DPMS))
    end)
    it("is false on no output (xset missing, no display)", function()
      assert.is_false(idle.has_dpms(nil))
      assert.is_false(idle.has_dpms(""))
    end)
  end)

  describe("session_props", function()
    it("parses loginctl show-session -p output", function()
      local p = idle.session_props("IdleHint=yes\nIdleSinceHint=1795718136000000\nLockedHint=yes\n")
      assert.are.same({ idle = true, locked = true, since = 1795718136 }, p)
    end)
    it("has no since for a zero or missing hint", function()
      assert.is_nil(idle.session_props("IdleHint=no\nIdleSinceHint=0\nLockedHint=no\n").since)
      assert.are.same({ idle = false, locked = false }, idle.session_props(""))
    end)
  end)

  describe("suspend_due", function()
    local since = 1000
    local locked = { idle = true, locked = true, since = since }
    it("fires once idle and locked for `after` seconds", function()
      assert.is_false(idle.suspend_due(locked, since + 599, 600))
      assert.is_true(idle.suspend_due(locked, since + 600, 600))
    end)
    it("never fires for 0", function()
      assert.is_false(idle.suspend_due(locked, since + 1e6, 0))
    end)
    it("needs both hints", function()
      assert.is_false(idle.suspend_due({ idle = true, locked = false, since = since }, since + 1e6, 600))
      assert.is_false(idle.suspend_due({ idle = false, locked = true, since = since }, since + 1e6, 600))
      assert.is_false(idle.suspend_due({ idle = true, locked = true }, since + 1e6, 600))
    end)
    it("doesn't suspend again on resume in the same idle period", function()
      assert.is_false(idle.suspend_due(locked, since + 5000, 600, since))
      assert.is_true(idle.suspend_due({ idle = true, locked = true, since = 9000 }, 9600, 600, since))
    end)
  end)

  describe("critical_command", function()
    local power = { suspend = "systemctl suspend", shutdown = "my-poweroff" }
    it("reuses the power dialog's commands", function()
      assert.are.equal("systemctl suspend", idle.critical_command("suspend", power))
      assert.are.equal("my-poweroff", idle.critical_command("poweroff", power))
      assert.are.equal("systemctl hibernate", idle.critical_command("hibernate", power))
    end)
    it("is nil for false", function()
      assert.is_nil(idle.critical_command(false, power))
    end)
  end)
end)
