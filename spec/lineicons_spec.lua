local lineicons = require("vimado.lineicons")
local clientprops = require("vimado.clientprops")

describe("lineicons.parse", function()
  it("reads absolute and relative moveto / lineto", function()
    assert.are.same({ { points = { { 3, 7 }, { 7, 11 }, { 12, 4 } }, closed = false } },
      lineicons.parse("M3 7l4 4 5-7"))
  end)

  it("treats pairs after a moveto as linetos", function()
    assert.are.same({ { points = { { 20, 6 }, { 9, 17 }, { 5, 12 } }, closed = false } },
      lineicons.parse("M20 6 9 17l-4-5"))
    assert.are.same({ { points = { { 6, 13 }, { 12, 7 }, { 18, 13 } }, closed = false } },
      lineicons.parse("m6 13 6-6 6 6"))
  end)

  it("reads H / V and closes a subpath back to its start", function()
    local subs = lineicons.parse("M5 17h14l-2-5V4H7v8Z")
    assert.are.equal(1, #subs)
    assert.is_true(subs[1].closed)
    assert.are.same({ { 5, 17 }, { 19, 17 }, { 17, 12 }, { 17, 4 }, { 7, 4 }, { 7, 12 } }, subs[1].points)
  end)

  it("reads decimals and several subpaths", function()
    local subs = lineicons.parse("M4.9 7l14.2 10M1 1h2")
    assert.are.equal(2, #subs)
    assert.are.same({ 4.9, 7 }, subs[1].points[1])
    assert.are.near(19.1, subs[1].points[2][1], 1e-9)
    assert.are.same({ { 1, 1 }, { 3, 1 } }, subs[2].points)
  end)

  it("raises on a command outside the subset", function()
    assert.has_error(function() lineicons.parse("M1 1C2 2 3 3 4 4") end)
    assert.has_error(function() lineicons.parse("M1 1a2 2 0 0 1 3 3") end)
  end)

  it("raises on dangling numbers", function()
    assert.has_error(function() lineicons.parse("M1 1 2") end)
    assert.has_error(function() lineicons.parse("M1") end)
  end)
end)

describe("lineicons.ops", function()
  it("has an icon for every client property, inside the 24 grid", function()
    for _, id in ipairs(clientprops.ORDER) do
      local ops = lineicons.ops(id)
      assert.is_true(#ops > 0, id)
      for _, op in ipairs(ops) do
        if op.kind == "path" then
          assert.is_true(#op.points >= 2, id)
          for _, p in ipairs(op.points) do
            assert.is_true(p[1] >= 0 and p[1] <= 24 and p[2] >= 0 and p[2] <= 24, id)
          end
        else
          assert.are.equal("rect", op.kind)
          assert.is_true(op.x + op.w <= 24 and op.y + op.h <= 24, id)
        end
      end
    end
  end)

  it("keeps every icon inside the 24 grid", function()
    for id in pairs(lineicons.ICONS) do
      for _, op in ipairs(lineicons.ops(id)) do
        if op.kind == "path" then
          for _, p in ipairs(op.points) do
            assert.is_true(p[1] >= 0 and p[1] <= 24 and p[2] >= 0 and p[2] <= 24, id)
          end
        elseif op.kind == "ellipse" then
          assert.is_true(op.cx - op.rx >= 0 and op.cx + op.rx <= 24 and op.cy - op.ry >= 0 and op.cy + op.ry <= 24, id)
        else
          assert.are.equal("rect", op.kind)
          assert.is_true(op.x + op.w <= 24 and op.y + op.h <= 24, id)
        end
      end
    end
  end)

  it("has the design's 14 app pictograms", function()
    for _, id in ipairs{ "terminal", "browser", "files", "editor", "mail", "monitor", "music", "notes", "settings",
        "ai-chat", "ai-context", "ai-layout", "ai-prompt", "ai-tags" } do
      assert.is_true(#lineicons.ops(id) > 0, id)
    end
  end)

  it("turns ellipses into ellipse ops", function()
    assert.are.same({ kind = "ellipse", cx = 12, cy = 12, rx = 4, ry = 9 }, lineicons.ops("browser")[3])
  end)

  it("turns rects into rect ops", function()
    assert.are.same({ kind = "rect", x = 2, y = 4, w = 20, h = 16, r = 2 }, lineicons.ops("floating")[1])
  end)

  it("draws the launcher as ビ in four strokes (#848)", function()
    local function path(...) return { kind = "path", points = { ... }, closed = false } end
    assert.are.same({
      path({ 4.15, 6.3 }, { 4.15, 19.42 }, { 17.7, 19.42 }),
      path({ 4.15, 12.88 }, { 12.6, 12.88 }),
      path({ 13.9, 3.1 }, { 15.3, 7.8 }),
      path({ 18.8, 3.1 }, { 20.2, 7.8 }),
    }, lineicons.ops("launcher"))
  end)

  it("caches per id", function()
    assert.are.equal(lineicons.ops("master"), lineicons.ops("master"))
  end)

  it("raises on an unknown id", function()
    assert.has_error(function() lineicons.ops("nope") end)
  end)
end)

describe("lineicons the toasts draw (#479)", function()
  it("has ops for every id agent.MOOD and the notification card use", function()
    local agent = require("vimado.agent")
    for _, id in ipairs({ "notify", "spark" }) do assert.is_truthy(lineicons.ops(id)) end
    for _, id in pairs(agent.MOOD) do assert.is_truthy(lineicons.ops(id)) end
  end)
end)
