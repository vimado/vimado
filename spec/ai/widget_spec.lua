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

  it("returns a table with a bg key using fallback when beautiful.bg_normal is nil", function()
    beautiful.bg_normal = nil
    local C = widget._colors()
    assert.equals("#1A1D21", C.bg)
  end)

  it("returns a table with a border key using fallback when beautiful.border_focus is nil", function()
    beautiful.border_focus = nil
    local C = widget._colors()
    assert.equals("#F5A524", C.border)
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
