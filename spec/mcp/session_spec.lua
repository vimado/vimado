local session = require("vimado.mcp.session")

describe("mcp session_state parsers", function()
  it("picks vimado's unit files, sorted", function()
    assert.are.same({ "vimado-picom.service", "vimado-session.target" },
      session.unit_names{ "vimado-session.target", "README", "vimado-picom.service", "other.service", "vimado-x.conf" })
  end)

  it("asks systemctl for those units, as argv", function()
    local argv = session.units_argv{ "vimado-session.target" }
    assert.are.same({ "systemctl", "--user", "show" }, { argv[1], argv[2], argv[3] })
    assert.are.equal("vimado-session.target", argv[#argv])
  end)

  it("parses systemctl show blocks, a target without Result and a unit not installed", function()
    local out = table.concat({
      "Id=vimado-session.target", "LoadState=loaded", "ActiveState=active", "SubState=active", "",
      "Id=vimado-picom.service", "LoadState=not-found", "ActiveState=inactive", "SubState=dead",
      "Result=success", "" }, "\n")
    assert.are.same({
      { unit = "vimado-session.target", load = "loaded", active = "active", sub = "active" },
      { unit = "vimado-picom.service", load = "not-found", active = "inactive", sub = "dead", result = "success" },
    }, session.parse_units(out))
    assert.are.same({}, session.parse_units(""))
  end)

  it("reads Xft.dpi, nil when unset", function()
    assert.are.equal(144, session.parse_dpi("Xft.antialias:\t1\nXft.dpi:\t144\n"))
    assert.are.equal(96, session.parse_dpi("Xft.dpi:\t96"))
    assert.is_nil(session.parse_dpi("Xcursor.size:\t24\n"))
    assert.is_nil(session.parse_dpi(""))
    assert.are.equal(120, session.parse_dpi("*dpi:\t120\n"))
    assert.are.equal(144, session.parse_dpi("*dpi:\t120\nXft.dpi:\t144\n"))
  end)

  it("parses xrandr outputs: primary, geometry, mm, current and preferred mode", function()
    local out = session.parse_xrandr(table.concat({
      "Screen 0: minimum 320 x 200, current 3840 x 1080, maximum 16384 x 16384",
      "eDP-1 connected primary 1920x1080+0+0 (normal left inverted right x axis y axis) 344mm x 194mm",
      "   1920x1080     60.02*+  59.97",
      "   1280x720      60.00",
      "HDMI-1 connected 1920x1080+1920+0 527mm x 296mm",
      "   2560x1440     59.95 +",
      "   1920x1080     60.00*",
      "DP-1 disconnected (normal left inverted right x axis y axis)",
      "VIRTUAL1 unknown connection 1024x768+3840+0 (normal left inverted right x axis y axis) 0mm x 0mm",
      "   1024x768      60.00*",
    }, "\n"))
    assert.are.same({ 3840, 1080, 4 }, { out.width, out.height, #out.outputs })
    assert.are.same({ name = "eDP-1", connected = true, primary = true,
      geometry = { width = 1920, height = 1080, x = 0, y = 0 }, mm = { width = 344, height = 194 },
      mode = "1920x1080", rate = 60.02, preferred = "1920x1080" }, out.outputs[1])
    assert.are.same({ false, "1920x1080", "2560x1440", 1920 },
      { out.outputs[2].primary, out.outputs[2].mode, out.outputs[2].preferred, out.outputs[2].geometry.x })
    assert.are.same({ name = "DP-1", connected = false, primary = false }, out.outputs[3])
    assert.are.same({ "VIRTUAL1", true, "1024x768", "1920x1080" },
      { out.outputs[4].name, out.outputs[4].connected, out.outputs[4].mode, out.outputs[2].mode })
  end)

  it("parses wlr-randr --json: logical geometry, mm, current and preferred mode, scale (#402)", function()
    local out = session.parse_wlr_randr([[
[{"name":"eDP-1","description":"BOE 0x095F","physical_size":{"width":286,"height":179},"enabled":true,
  "modes":[{"width":2880,"height":1800,"refresh":60.001,"preferred":true,"current":true},
           {"width":1920,"height":1200,"refresh":60.0,"preferred":false,"current":false}],
  "position":{"x":0,"y":0},"transform":"normal","scale":2.0,"adaptive_sync":false},
 {"name":"DP-1","description":"","physical_size":{"width":0,"height":0},"enabled":true,
  "modes":[{"width":1920,"height":1080,"refresh":0.0,"preferred":false,"current":true}],
  "position":{"x":1440,"y":0},"transform":"90","scale":1.0,"adaptive_sync":false},
 {"name":"HDMI-A-1","enabled":false,"modes":[{"width":1280,"height":720,"refresh":60.0,"preferred":true,"current":false}],
  "position":{"x":0,"y":0},"transform":"normal","scale":1.0}]
]], "DP-1")
    assert.are.same({ 2520, 1920, 3 }, { out.width, out.height, #out.outputs })
    assert.are.same({ name = "eDP-1", connected = true, enabled = true, primary = false,
      geometry = { width = 1440, height = 900, x = 0, y = 0 }, mm = { width = 286, height = 179 },
      mode = "2880x1800", rate = 60.001, preferred = "2880x1800", scale = 2, transform = "normal" }, out.outputs[1])
    assert.are.same({ true, { width = 1080, height = 1920, x = 1440, y = 0 }, "90" },
      { out.outputs[2].primary, out.outputs[2].geometry, out.outputs[2].transform })
    assert.is_nil(out.outputs[2].mm)
    assert.is_nil(out.outputs[2].rate)
    assert.are.same({ name = "HDMI-A-1", connected = true, enabled = false, primary = false,
      preferred = "1280x720", scale = 1, transform = "normal" }, out.outputs[3])
  end)

  it("reports wlr-randr output that isn't its JSON", function()
    assert.are.same({ error = "wlr-randr: not JSON" }, session.parse_wlr_randr("compositor doesn't support"))
  end)

  it("reports a spawn error, stderr, or the exit code", function()
    assert.is_nil(session.error_of{ code = 0, stderr = "noise" })
    assert.are.equal("No such file", session.error_of{ spawn_error = "No such file" })
    assert.are.equal("Failed to connect to bus", session.error_of{ code = 1, stderr = "Failed to connect to bus\n" })
    assert.are.equal("exit 2", session.error_of{ code = 2, stderr = "" })
  end)
end)
