package.path = "./?.lua;./?/init.lua;" .. package.path
local gauge = require("vimado.gauge")
local palette = require("vimado.palette")

describe("vimado.gauge", function()
  it("clamps a level to a whole 0..100", function()
    assert.equal(0, gauge.clamp(-5))
    assert.equal(100, gauge.clamp(150))
    assert.equal(43, gauge.clamp(42.6))
    assert.is_nil(gauge.clamp(nil))
  end)

  it("reads pamixer volume and mute", function()
    assert.same({ level = 45, muted = false }, gauge.volume("45\nfalse\n"))
    assert.same({ level = 0, muted = true }, gauge.volume("0\ntrue\n"))
  end)

  it("prefers pamixer when the amixer fallback also ran", function()
    local out = "45\nfalse\nSimple mixer control 'Master',0\n  Mono: Playback 5 [8%] [on]\n"
    assert.same({ level = 45, muted = false }, gauge.volume(out))
  end)

  it("reads amixer volume and mute", function()
    local out = "Simple mixer control 'Master',0\n  Limits: Playback 0 - 65536\n"
      .. "  Front Left: Playback 39321 [60%] [off]\n  Front Right: Playback 39321 [60%] [off]\n"
    assert.same({ level = 60, muted = true }, gauge.volume(out))
    assert.same({ level = 60, muted = false }, gauge.volume(out:gsub("%[off%]", "[on]")))
  end)

  it("gives nil for unreadable volume", function()
    assert.is_nil(gauge.volume(""))
    assert.is_nil(gauge.volume(nil))
    assert.is_nil(gauge.volume("Failed to connect to PulseAudio\n"))
  end)

  it("reads brightnessctl -m", function()
    assert.equal(50, gauge.brightness("intel_backlight,backlight,4800,50%,9600\n"))
    assert.equal(100, gauge.brightness("acpi_video0,backlight,15,100%,15"))
    assert.is_nil(gauge.brightness(""))
    assert.is_nil(gauge.brightness(nil))
    assert.is_nil(gauge.brightness("Failed to read any devices of class 'backlight'.\n"))
  end)

  for _, theme in ipairs({ "manga-kami", "nahui-midnight" }) do
    it("styles the track from role tokens (" .. theme .. ")", function()
      palette.apply(theme)
      local st = gauge.style(palette.skin, palette.role)
      for _, k in ipairs({ "track", "border", "fill", "fill_muted", "frame" }) do
        assert.matches("^#%x%x%x%x%x%x$", st[k], k)
      end
      assert.is_number(st.track_h)
      assert.is_number(st.border_w)
    end)
  end

  it("follows the design's Progress per skin", function()
    palette.apply("manga-kami")
    local m = gauge.style("manga", palette.role)
    assert.equal(14, m.track_h)
    assert.equal(palette.role.fg_1, m.fill)
    assert.is_false(m.pill)
    assert.equal(4, m.shadow)
    assert.equal(2, m.frame_w)
    assert.is_true(m.name_above)
    palette.apply("nahui-midnight")
    local n = gauge.style("nahui", palette.role)
    assert.equal(6, n.track_h)
    assert.equal(palette.role.accent, n.fill)
    assert.equal(palette.role.surface_0, n.track)
    assert.is_true(n.pill)
    assert.equal(0, n.shadow)
    assert.equal(1, n.frame_w)
    assert.equal(palette.role.surface_4, n.bg)
    assert.equal(palette.role.border_raised, n.frame)
    palette.apply("manga-kami")
  end)

  it("keeps text 4.5:1 and the fills 3:1 in every theme", function()
    local contrast = require("vimado.contrast")
    local tokens = require("vimado.tokens")
    for id in pairs(tokens.themes) do
      palette.apply(id)
      local st = gauge.style(palette.skin, palette.role)
      assert.is_true(contrast.ratio(st.name_fg, st.bg) >= 4.5, id .. " name")
      assert.is_true(contrast.ratio(st.value_fg, st.bg) >= 4.5, id .. " value")
      assert.is_true(contrast.ratio(st.fill, st.track) >= 3, id .. " fill")
      assert.is_true(contrast.ratio(st.fill_muted, st.track) >= 3, id .. " muted")
    end
    palette.apply("manga-kami")
  end)

  it("rejects an unknown skin", function()
    assert.has_error(function() gauge.style("sepia", palette.role) end)
  end)
end)
