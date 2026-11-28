-- vimado/modes/cmd.lua's ^W q / ^W c against stubbed awful and vimado.freezer:
-- the close goes through the freezer, which thaws a stopped client first (#169).
describe("modes.cmd close", function()
  local cmd, closed, saved

  before_each(function()
    closed = {}
    saved = { client = _G.client }
    for _, m in ipairs({ "awful", "gears", "vimado.freezer", "vimado.modes.cmd" }) do
      saved[m] = package.loaded[m]
    end
    package.loaded["awful"] = {}
    package.loaded["gears"] = {}
    package.loaded["vimado.freezer"] = { close = function(c) closed[#closed + 1] = c end }
    package.loaded["vimado.modes.cmd"] = nil
    _G.client = { connect_signal = function() end }  -- its load-time unmanage hooks
    cmd = require("vimado.modes.cmd")
  end)

  after_each(function()
    _G.client = saved.client
    for _, m in ipairs({ "awful", "gears", "vimado.freezer", "vimado.modes.cmd" }) do
      package.loaded[m] = saved[m]
    end
  end)

  it("closes the focused client through the freezer, never c:kill() itself", function()
    local c = { pid = 4242, kill = function() error("bypassed the freezer") end }
    _G.client.focus = c
    cmd.close()
    assert.are.same({ c }, closed)
  end)

  it("does nothing with no focused client", function()
    _G.client.focus = nil
    cmd.close()
    assert.are.same({}, closed)
  end)
end)
