-- vimado/modes/cmd.lua's ^W q / ^W c against stubbed awful and vimado.freezer:
-- the close goes through the freezer, which thaws a stopped client first (#169).
describe("modes.cmd close", function()
  local cmd, closed, saved

  before_each(function()
    closed = {}
    saved = { client = _G.client, awesome = _G.awesome }
    for _, m in ipairs({ "awful", "gears", "vimado.freezer", "vimado.modes.cmd" }) do
      saved[m] = package.loaded[m]
    end
    package.loaded["awful"] = {}
    package.loaded["gears"] = {}
    package.loaded["vimado.freezer"] = { close = function(c) closed[#closed + 1] = c end }
    package.loaded["vimado.modes.cmd"] = nil
    _G.client = { connect_signal = function() end }  -- its load-time unmanage hooks
    _G.awesome = { connect_signal = function() end }  -- its vimado::lines hook
    cmd = require("vimado.modes.cmd")
  end)

  after_each(function()
    _G.client, _G.awesome = saved.client, saved.awesome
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

-- ^W Return, vanilla's mod+Ctrl+Return (#269): the focused client and the
-- master trade places
describe("modes.cmd swap_master", function()
  local cmd, saved, master, swaps, asked

  before_each(function()
    swaps = {}
    saved = { client = _G.client, awesome = _G.awesome }
    for _, m in ipairs({ "awful", "gears", "vimado.modes.cmd" }) do saved[m] = package.loaded[m] end
    package.loaded["awful"] = { client = { tiled = function(s) asked = s; return { { floating = true, name = "f" }, master } end } }
    package.loaded["gears"] = {}
    package.loaded["vimado.modes.cmd"] = nil
    _G.client = { connect_signal = function() end }
    _G.awesome = { connect_signal = function() end }
    cmd = require("vimado.modes.cmd")
  end)

  after_each(function()
    _G.client, _G.awesome = saved.client, saved.awesome
    for _, m in ipairs({ "awful", "gears", "vimado.modes.cmd" }) do package.loaded[m] = saved[m] end
  end)

  local function cl(name)
    return { name = name, screen = "s-" .. name, swap = function(self, o) swaps[#swaps + 1] = { self.name, o.name } end }
  end

  it("swaps the focused client with its own screen's master", function()
    master, _G.client.focus = cl("m"), cl("c")
    cmd.swap_master()
    assert.are.same({ { "c", "m" } }, swaps)
    assert.are.equal("s-c", asked)
  end)

  it("never swaps with a floating client first in the list (#355)", function()
    master, _G.client.focus = cl("m"), cl("c")
    cmd.swap_master()
    assert.are.same({ { "c", "m" } }, swaps)
  end)

  it("does nothing on the master itself, with no focus or no master", function()
    master = cl("m"); _G.client.focus = master
    cmd.swap_master()
    _G.client.focus = nil
    cmd.swap_master()
    master, _G.client.focus = nil, cl("c")
    cmd.swap_master()
    assert.are.same({}, swaps)
  end)
end)

-- the tag leader's gap step is a 96-dpi px literal: scaled by the DPI (#233)
describe("modes.cmd tag_gap", function()
  local cmd, t, saved, scale

  before_each(function()
    saved = { client = _G.client, awesome = _G.awesome }
    for _, m in ipairs({ "awful", "gears", "vimado.aux", "vimado.palette", "vimado.modes.cmd" }) do
      saved[m] = package.loaded[m]
    end
    t = { gap = 10 }
    scale = 1
    package.loaded["awful"] = { screen = { focused = function() return {} end } }
    package.loaded["gears"] = {}
    package.loaded["vimado.aux"] = { primary_tag = function() return t end }
    package.loaded["vimado.palette"] = { dpx = function(n) return n * scale end }
    package.loaded["vimado.modes.cmd"] = nil
    _G.client = { connect_signal = function() end }
    -- cmd follows vimado::lines for the jumplist (ADR 0015)
    _G.awesome = { connect_signal = function() end }
    cmd = require("vimado.modes.cmd")
  end)

  after_each(function()
    _G.client, _G.awesome = saved.client, saved.awesome
    for _, m in ipairs({ "awful", "gears", "vimado.aux", "vimado.palette", "vimado.modes.cmd" }) do
      package.loaded[m] = saved[m]
    end
  end)

  it("steps by one px at 96 dpi, a count steps more", function()
    cmd.tag_gap(1)
    assert.are.equal(11, t.gap)
    cmd.tag_gap(-3)
    assert.are.equal(8, t.gap)
  end)

  it("scales the step with the DPI", function()
    scale = 2
    cmd.tag_gap(1)
    assert.are.equal(12, t.gap)
    cmd.tag_gap(-2)
    assert.are.equal(8, t.gap)
  end)

  it("never goes below zero", function()
    cmd.tag_gap(-99)
    assert.are.equal(0, t.gap)
  end)
end)
