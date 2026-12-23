local layer = require("vimado.layer")

describe("vimado.layer lifted / pinned", function()
  local on, off = { layers = true }, { layers = false }
  it("lifts a floating client, pins a sticky one", function()
    assert.is_true(layer.lifted({ floating = true }, on))
    assert.is_false(layer.lifted({ floating = false }, on))
    assert.is_true(layer.pinned({ sticky = true }, on))
    assert.is_false(layer.pinned({ sticky = false, floating = true }, on))
  end)
  it("drops both for a client that fills the screen", function()
    for _, c in ipairs({ { fullscreen = true }, { maximized = true },
        { maximized_horizontal = true, maximized_vertical = true } }) do
      c.floating, c.sticky = true, true
      assert.is_false(layer.lifted(c, on))
      assert.is_false(layer.pinned(c, on))
    end
    assert.is_true(layer.lifted({ floating = true, maximized_horizontal = true }, on))
  end)
  it("never lifts a dock or a scratchpad, never pins a scratchpad", function()
    assert.is_false(layer.lifted({ floating = true, vimado_docked = true }, on))
    assert.is_false(layer.lifted({ floating = true, vimado_scratch = "term" }, on))
    assert.is_true(layer.pinned({ sticky = true, vimado_docked = true }, on))
    assert.is_false(layer.pinned({ sticky = true, vimado_scratch = "term" }, on))
  end)
  it("does nothing while layers are off", function()
    assert.is_false(layer.lifted({ floating = true }, off))
    assert.is_false(layer.pinned({ sticky = true }, off))
  end)
end)

describe("vimado.layer looks", function()
  it("lifts manga by the shadow tokens' offsets, deeper ontop", function()
    assert.same({ kind = "solid", off = 4, fg = "fg_1" }, layer.lift("manga", false))
    assert.equal(6, layer.lift("manga", true).off)
  end)
  it("echoes nahui in a hairline, twice ontop", function()
    local l = layer.lift("nahui", false)
    assert.equal("echo", l.kind)
    assert.same({ 3 }, l.echoes)
    assert.equal("border_strong", l.fg)
    assert.same({ 6, 3 }, layer.lift("nahui", true).echoes)
    assert.equal(6, layer.lift("nahui", true).off)
  end)
  it("rules the title in the lift's ink", function()
    assert.same({ width = 2, fg = "fg_1", gap = 1, gap_bg = "bg" }, layer.rule("manga", false))
    assert.equal(3, layer.rule("manga", true).width)
    assert.same({ width = 1, fg = "border_strong" }, layer.rule("nahui", false))
    assert.equal(2, layer.rule("nahui", true).width)
    assert.equal("fg_1", layer.pin_ink("manga"))
    assert.equal("accent", layer.pin_ink("nahui"))
  end)
end)

describe("vimado.layer edges", function()
  it("puts the border round the box and the lift past right and bottom", function()
    assert.same({ top = 2, left = 2, right = 6, bottom = 6 }, layer.edges{ bw = 2, off = 4 })
    assert.same({ top = 0, left = 0, right = 0, bottom = 0 }, layer.edges{})
  end)
  it("gives a pin with nothing to fold over a band of its size", function()
    assert.same({ top = 9, left = 2, right = 2, bottom = 2 }, layer.edges{ bw = 2, pin = 9, room = 0 })
    assert.same({ top = 4, left = 2, right = 2, bottom = 2 }, layer.edges{ bw = 2, pin = 9, room = 5 })
    assert.equal(2, layer.edges{ bw = 2, pin = 9, room = 14 }.top)
  end)
end)

describe("vimado.layer outline and shape", function()
  it("cuts the top-right corner for a pin", function()
    assert.same({ 0, 0, 10, 0, 10, 5, 0, 5 }, layer.outline(10, 5))
    assert.same({ 1, 1, 8, 1, 11, 4, 11, 6, 1, 6 }, layer.outline(10, 5, 3, 1, 1))
  end)
  it("unites the box with its lift copies", function()
    local f = { w = 24, h = 14, off = 4, pin = 0, lift = layer.lift("manga", false) }
    assert.same({ { 0, 0, 20, 0, 20, 10, 0, 10 }, { 4, 4, 24, 4, 24, 14, 4, 14 } }, layer.shape(f))
    f.off, f.lift = 6, layer.lift("nahui", true)
    assert.equal(3, #layer.shape(f))
    f.off, f.lift = 0, nil
    assert.equal(1, #layer.shape(f))
  end)
end)

describe("vimado.layer frame", function()
  local function f(o)
    local base = { w = 100, h = 60, l = 2, t = 16, r = 6, b = 6, bw = 2, off = 4, pin = 0, mat = 0, lw = 1,
      head = 14, foot = 0, edge_top = 2, lift = layer.lift("manga", false), rule = layer.rule("manga", false),
      pin_ink = "fg_1", notches = true }
    for k, v in pairs(o or {}) do base[k] = v end
    return base
  end
  local function fills(list)
    local out = {}
    for _, op in ipairs(list) do out[#out + 1] = op.fill or op.op end
    return out
  end
  it("draws the lift outside the box, the border as a ring, the rule over the head", function()
    local back, over = layer.frame(f())
    assert.same({ "fg_1", "border" }, fills(back))
    assert.same({ 4, 4, 100, 4, 100, 60, 4, 60 }, back[1].pts)
    assert.same({ 0, 0, 96, 0, 96, 56, 0, 56 }, back[1].outside)
    assert.same({ 0, 0, 96, 0, 96, 56, 0, 56 }, back[2].pts)
    assert.same({ 2, 2, 94, 2, 94, 54, 2, 54 }, back[2].hole)
    assert.same({ "fg_1", "bg" }, fills(over))
    assert.same({ 2, 14, 92, 2 }, { over[1].x, over[1].y, over[1].w, over[1].h })
    assert.same({ 2, 13, 92, 1 }, { over[2].x, over[2].y, over[2].w, over[2].h })
  end)
  it("fills the corners when nothing cuts the notches (somewm)", function()
    local back = layer.frame(f{ notches = false })
    assert.same({ 0, 0, 100, 0, 100, 60, 0, 60 }, back[1].pts)
    assert.same({ 0, 0, 96, 0, 96, 56, 0, 56 }, back[1].outside)
  end)
  it("echoes nahui: a hairline outline per echo", function()
    local back = layer.frame(f{ off = 6, lift = layer.lift("nahui", true), rule = layer.rule("nahui", true) })
    assert.same({ "border_strong", "border_strong", "border" }, fills(back))
    assert.same({ 6, 6, 100, 6, 100, 60, 6, 60 }, back[1].pts)
    assert.same({ 7, 7, 99, 7, 99, 59, 7, 59 }, back[1].hole)
  end)
  it("folds the pin's corner over the head, the page showing where nothing cuts it", function()
    local _, over = layer.frame(f{ off = 0, pin = 9, rule = nil })
    assert.same({ { op = "poly", pts = { 91, 0, 100, 9, 91, 9 }, fill = "fg_1" } }, over)
    _, over = layer.frame(f{ off = 0, pin = 9, rule = nil, notches = false })
    assert.same({ "bg", "fg_1" }, fills(over))
  end)
  it("tones the mat between head and foot, the keyline on the app's edge", function()
    local back = layer.frame(f{ off = 0, bw = 0, mat = 5, l = 5, t = 19, r = 5, b = 9, edge_top = 0, foot = 4 })
    assert.same({ "tone", "keyline", "keyline", "keyline", "keyline" }, fills(back))
    assert.same({ 0, 14, 100, 42 }, { back[1].x, back[1].y, back[1].w, back[1].h })
    assert.same({ 4, 18, 92, 1 }, { back[2].x, back[2].y, back[2].w, back[2].h })
    assert.same({ 95, 19, 1, 32 }, { back[5].x, back[5].y, back[5].w, back[5].h })
  end)
  it("rules nothing on a client with no lift or no head", function()
    local _, over = layer.frame(f{ off = 0 })
    assert.same({}, over)
    _, over = layer.frame(f{ head = 0 })
    assert.same({}, over)
  end)
end)

describe("vimado.layer shape_key", function()
  local f = { w = 300, h = 200, off = 4, pin = 9, lift = { echoes = nil } }
  it("changes with what the mask is cut from, not the paint (#771)", function()
    local k = layer.shape_key(f, 0)
    assert.equal(k, layer.shape_key({ w = 300, h = 200, off = 4, pin = 9, bw = 3, mat = 6 }, 0))
    assert.not_equal(k, layer.shape_key({ w = 301, h = 200, off = 4, pin = 9 }, 0))
    assert.not_equal(k, layer.shape_key({ w = 300, h = 200, off = 4, pin = 0 }, 0))
    assert.not_equal(k, layer.shape_key(f, 2))
    assert.not_equal(layer.shape_key({ w = 300, h = 200, off = 6, pin = 0, lift = { echoes = { 6, 3 } } }, 0),
      layer.shape_key({ w = 300, h = 200, off = 6, pin = 0, lift = { echoes = { 6 } } }, 0))
  end)
end)

describe("vimado.layer frame_key", function()
  local function f(o)
    local base = { w = 300, h = 200, l = 7, t = 33, r = 11, b = 11, bw = 1, off = 4, pin = 9, pin_ink = "fg_1",
      mat = 6, lw = 1, head = 26, foot = 0, edge_top = 1, notches = true,
      lift = { kind = "solid", off = 4, fg = "fg_1", line = 0 },
      rule = { width = 2, fg = "fg_1", gap = 1, gap_bg = "bg" } }
    for k, v in pairs(o or {}) do base[k] = v end
    return base
  end
  it("holds while nothing frame paints from changes (#776)", function()
    assert.equal(layer.frame_key(f()), layer.frame_key(f()))
  end)
  it("changes with every input of frame", function()
    local k = layer.frame_key(f())
    for name, v in pairs({ w = 301, h = 201, l = 8, t = 34, r = 12, b = 12, bw = 2, off = 6, pin = 0,
        pin_ink = "accent", mat = 0, lw = 2, head = 0, foot = 5, edge_top = 0, notches = false }) do
      assert.not_equal(k, layer.frame_key(f({ [name] = v })), name)
    end
    assert.not_equal(k, layer.frame_key(f({ lift = false })))
    assert.not_equal(k, layer.frame_key(f({ rule = false })))
    assert.not_equal(k, layer.frame_key(f({ lift = { kind = "echo", off = 4, fg = "border_strong", bg = "bg",
      line = 1, echoes = { 3 } } })))
    assert.not_equal(layer.frame_key(f({ lift = { kind = "echo", off = 6, fg = "x", line = 1, echoes = { 6, 3 } } })),
      layer.frame_key(f({ lift = { kind = "echo", off = 6, fg = "x", line = 1, echoes = { 6 } } })))
    assert.not_equal(k, layer.frame_key(f({ rule = { width = 2, fg = "fg_1" } })))
  end)
end)
