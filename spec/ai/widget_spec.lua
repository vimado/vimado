-- spec/ai/widget_spec.lua
--
-- Tests for the colors() fallback path in widget.lua.
-- Uses M._colors (exposed for testing) to call colors() directly.

require("spec.helpers.awesome_mock")

describe("widget _colors()", function()
  local beautiful
  local widget

  before_each(function()
    -- Reload widget fresh each test so module-level state is clean
    package.loaded["vimado.ai.widget"] = nil
    beautiful = require("beautiful")
    widget = require("vimado.ai.widget")
  end)

  it("takes the surface-2 window from the ai inks, falling back to nahui's", function()
    beautiful.ai = nil
    assert.equals("#22262B", widget._colors().bg)
    beautiful.ai = { window = "#123456" }
    assert.equals("#123456", widget._colors().bg)
  end)

  it("frames in ai-border, never the accent (#494)", function()
    beautiful.ai = { border = "#332a41" }
    beautiful.border_focus = "#f5a524"
    local C = widget._colors()
    assert.equals("#332a41", C.border)
    assert.are_not.equals(beautiful.border_focus, C.border)
  end)
end)

describe("widget _colors() text on the chat surface (#383)", function()
  it("takes fg from fg_normal, not fg_focus (vimado themes invert fg_focus to bg_normal)", function()
    package.loaded["vimado.ai.widget"] = nil
    local beautiful = require("beautiful")
    beautiful.bg_normal, beautiful.fg_normal, beautiful.fg_focus = "#efe7d2", "#14110b", "#efe7d2"
    local C = require("vimado.ai.widget")._colors()
    assert.equals("#14110b", C.fg)
    assert.are_not.equals(C.bg, C.fg)
  end)
end)
