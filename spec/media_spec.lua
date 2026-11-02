package.path = "./?.lua;./?/init.lua;" .. package.path
local media = require("vimado.media")

describe("vimado.media", function()
  it("builds volume commands with the pamixer -> amixer fallback", function()
    assert.equal("pamixer -i 5 2>/dev/null || amixer -q set Master 5%+", media.volume("up"))
    assert.equal("pamixer -d 5 2>/dev/null || amixer -q set Master 5%-", media.volume("down"))
    assert.equal("pamixer -t 2>/dev/null || amixer -q set Master toggle", media.volume("mute"))
  end)

  it("reads state for the OSD", function()
    assert.matches("pamixer %-%-get%-mute", media.VOLUME_STATE)
    assert.matches("|| amixer get Master", media.VOLUME_STATE, 1, true)
    assert.equal("brightnessctl -m", media.BRIGHTNESS_GET)
  end)

  it("takes a step", function()
    assert.equal("pamixer -i 2 2>/dev/null || amixer -q set Master 2%+", media.volume("up", 2))
    assert.equal("brightnessctl -q set 10%-", media.brightness("down", 10))
  end)

  it("builds player commands, mpc first", function()
    assert.equal("mpc -q toggle 2>/dev/null || playerctl play-pause 2>/dev/null", media.player("toggle"))
    assert.equal("mpc -q next 2>/dev/null || playerctl next 2>/dev/null", media.player("next"))
    assert.equal("mpc -q prev 2>/dev/null || playerctl previous 2>/dev/null", media.player("prev"))
  end)

  it("builds brightness commands", function()
    assert.equal("brightnessctl -q set 5%+", media.brightness("up"))
  end)

  it("rejects unknown actions", function()
    assert.has_error(function() media.volume("loud") end, 'vimado.media: unknown volume action "loud"')
    assert.has_error(function() media.player("stop") end)
    assert.has_error(function() media.brightness("mute") end)
  end)
end)
