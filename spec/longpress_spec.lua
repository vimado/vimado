local L = require("vimado.longpress")

local function run(events, slop)
  local st, out = L.IDLE, {}
  for _, ev in ipairs(events) do
    local o
    st, o = L.feed(st, ev, slop)
    if o then out[#out + 1] = o end
  end
  return out, st
end

describe("longpress.feed", function()
  it("a press arms the timer", function()
    assert.same({ "arm" }, run({ { "press", 10, 10 } }, 4))
  end)

  it("a short tap is a click on release", function()
    local out, st = run({ { "press", 10, 10 }, { "release", 10, 10 } }, 4)
    assert.same({ "arm", "click" }, out)
    assert.equals("idle", st.phase)
  end)

  it("a still hold past the timer is long, and its release is nothing", function()
    assert.same({ "arm", "long" }, run({ { "press", 10, 10 }, { "timeout" }, { "release", 10, 10 } }, 4))
  end)

  it("a move inside the slop keeps the press", function()
    assert.same({ "arm", "long" }, run({ { "press", 10, 10 }, { "move", 13, 12 }, { "timeout" } }, 4))
  end)

  it("a move past the slop is a drag: no click, no long", function()
    assert.same({ "arm", "drag" },
      run({ { "press", 10, 10 }, { "move", 15, 10 }, { "timeout" }, { "release", 15, 10 } }, 4))
  end)

  it("drags once however far it goes", function()
    assert.same({ "arm", "drag" }, run({ { "press", 0, 0 }, { "move", 9, 0 }, { "move", 30, 30 } }, 4))
  end)

  it("ignores a timeout or a move with no press", function()
    assert.same({}, run({ { "timeout" }, { "move", 50, 50 }, { "release", 0, 0 } }, 4))
  end)

  it("a new press starts over after a long one", function()
    assert.same({ "arm", "long", "arm", "click" },
      run({ { "press", 0, 0 }, { "timeout" }, { "press", 0, 0 }, { "release", 0, 0 } }, 4))
  end)

  it("a late timeout after a click is ignored", function()
    assert.same({ "arm", "click" }, run({ { "press", 0, 0 }, { "release", 0, 0 }, { "timeout" } }, 4))
  end)
end)

describe("longpress.enabled", function()
  it("auto is on for touch and tv, off for normal", function()
    assert.is_true(L.enabled("auto", "touch"))
    assert.is_true(L.enabled("auto", "tv"))
    assert.is_false(L.enabled("auto", "normal"))
  end)
  it("a boolean overrides the density", function()
    assert.is_true(L.enabled(true, "normal"))
    assert.is_false(L.enabled(false, "touch"))
  end)
end)

describe("longpress.check", function()
  it("takes auto, true and false", function()
    assert.is_nil(L.check("auto"))
    assert.is_nil(L.check(true))
    assert.is_nil(L.check(false))
  end)
  it("refuses anything else", function()
    assert.matches("long_press", L.check("on"))
    assert.matches("long_press", L.check(500))
  end)
end)

describe("longpress.slop", function()
  it("is a quarter of hit_min, at least 1", function()
    assert.equals(11, L.slop(44))
    assert.equals(5, L.slop(22))
    assert.equals(1, L.slop(2))
  end)
end)
