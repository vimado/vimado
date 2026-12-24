local wallkey = require("vimado.wallkey")

describe("wallkey.key", function()
  local function key(o, wall)
    local base = { skin = "manga", x = 0, y = 0, w = 1280, h = 800, root_w = 1280, root_h = 800,
      accent = "#aa0000", text = "ZAWA", jp = "ざわ", ink_print = true }
    for k, v in pairs(o or {}) do base[k] = v end
    local w = { mode = "pattern", tag = 1, aux = true }
    for k, v in pairs(wall or {}) do w[k] = v end
    return wallkey.key(base, w)
  end

  it("is the same on another line", function()
    assert.equal(key(), key(nil, { tag = 2 }))
    assert.equal(key(nil, { mode = "full", image = "/a" }), key(nil, { mode = "full", image = "/a", tag = 2 }))
  end)
  it("follows the line in panel mode, whose caption names it", function()
    assert.are_not.equal(key(nil, { mode = "panel" }), key(nil, { mode = "panel", tag = 2 }))
    assert.are_not.equal(key(nil, { mode = "panel" }), key(nil, { mode = "panel", custom = true }))
  end)
  it("changes with everything the surface shows", function()
    for _, o in ipairs({ { x = 1280 }, { y = 10 }, { w = 800 }, { h = 600 }, { root_w = 2560 }, { root_h = 1600 },
        { text = "KIRA" }, { ink_print = false } }) do
      assert.are_not.equal(key(), key(o), next(o))
    end
    for _, w in ipairs({ { mode = "full" }, { image = "/b" }, { slot = "rot:full:1" }, { stock = true }, { aux = false }, { zen = true } }) do
      assert.are_not.equal(key(), key(nil, w), next(w))
    end
  end)
  it("is the same in another ink: the Japanese line is its own wibox (#787)", function()
    assert.equal(key(), key({ accent = "#00aa00" }))
    assert.equal(key(), key({ jp = "きら" }))
    -- the full mode paints it in paper, on the surface
    assert.are_not.equal(key(nil, { mode = "full" }), key({ jp = "きら" }, { mode = "full" }))
    assert.equal(key(nil, { mode = "full" }), key({ accent = "#00aa00" }, { mode = "full" }))
    assert.equal(key(nil, { mode = "panel" }), key({ accent = "#00aa00" }, { mode = "panel" }))
  end)
  it("ignores ink, words and gutter on nahui", function()
    local n = { skin = "nahui" }
    assert.equal(key(n), key({ skin = "nahui", accent = "#00aa00", text = "KIRA" }, { aux = false, zen = true }))
    assert.are_not.equal(key(n), key(n, { image = "/b" }))
  end)
end)
