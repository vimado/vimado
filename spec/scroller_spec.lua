local scroller = require("vimado.scroller")

local AREA = { x = 0, y = 20, width = 1200, height = 600 }

local function rect(x, w) return { x = x, y = 20, width = w, height = 600 } end

-- a state with columns `ids` at width `frac`
local function strip(ids, frac)
  return scroller.sync(scroller.new(), ids, frac)
end

local function keys(t)
  local out = {}
  for k in pairs(t) do out[#out + 1] = k end
  table.sort(out)
  return out
end

describe("vimado.scroller", function()
  describe("sync", function()
    it("keeps widths of kept ids, drops gone ones, adds new at the default", function()
      local st = strip({ "a", "b" })
      st.widths.a = 2 / 3
      scroller.sync(st, { "c", "a" })
      assert.same({ "c", "a" }, st.ids)
      assert.same({ a = 2 / 3, c = 1 / 2 }, st.widths)
    end)

    it("clamps a new width to the screen", function()
      assert.equal(1, strip({ "a" }, 1.5).widths.a)
    end)
  end)

  describe("step_width", function()
    it("steps through the presets and stops at the ends", function()
      local st = strip({ "a" })
      assert.equal(2 / 3, scroller.step_width(st, "a", 1))
      assert.equal(2 / 3, scroller.step_width(st, "a", 1))
      assert.equal(1 / 2, scroller.step_width(st, "a", -1))
      assert.equal(1 / 3, scroller.step_width(st, "a", -1))
      assert.equal(1 / 3, scroller.step_width(st, "a", -1))
    end)

    it("snaps an odd width to the next preset either way", function()
      local st = strip({ "a" }, 0.4)
      assert.equal(1 / 2, scroller.step_width(st, "a", 1))
      st.widths.a = 0.4
      assert.equal(1 / 3, scroller.step_width(st, "a", -1))
    end)

    it("takes the user's presets, unsorted", function()
      local st = strip({ "a" })
      assert.equal(0.75, scroller.step_width(st, "a", 1, { 1, 0.25, 0.75 }))
      assert.is_nil(scroller.step_width(st, "zz", 1))
    end)
  end)

  describe("layout, left to right", function()
    it("places a strip that fits from the start edge, no tabs", function()
      local st = strip({ "a", "b" })
      local out = scroller.layout(st, AREA, { tab = 44 })
      assert.same({ a = rect(0, 600), b = rect(600, 600) }, out.rects)
      assert.same({}, out.before)
      assert.same({}, out.after)
    end)

    it("leaves the screen's far end empty when the strip is short", function()
      local out = scroller.layout(strip({ "a" }), AREA)
      assert.same({ a = rect(0, 600) }, out.rects)
    end)

    it("is empty without clients", function()
      local out = scroller.layout(strip({}), AREA, { tab = 44 })
      assert.same({ rects = {}, before = {}, after = {}, cut = {}, widths = {} }, out)
    end)

    it("hides what does not fit whole and lists it after, nearest first", function()
      local st = strip({ "a", "b", "c", "d" })
      local out = scroller.layout(st, AREA)
      assert.same({ "a", "b" }, keys(out.rects))
      assert.same({ "c", "d" }, out.after)
    end)

    it("gives every column's width, hidden ones too (parking keeps it)", function()
      local st = strip({ "a", "b", "c" })
      scroller.step_width(st, "c", -1)
      local out = scroller.layout(st, AREA)
      assert.same({ a = 600, b = 600, c = 400 }, out.widths)
    end)

    it("offsets by the area's origin", function()
      local area = { x = 1920, y = 0, width = 1200, height = 600 }
      local out = scroller.layout(strip({ "a" }), area)
      assert.same({ x = 1920, y = 0, width = 600, height = 600 }, out.rects.a)
    end)
  end)

  describe("layout, right to left", function()
    it("mirrors: the first column at the right edge", function()
      local st = strip({ "a", "b" }, 1 / 3)
      local out = scroller.layout(st, AREA, { rtl = true })
      assert.same({ a = rect(800, 400), b = rect(400, 400) }, out.rects)
    end)

    it("mirrors the tabs' reserve too", function()
      local st = strip({ "a", "b", "c" })
      scroller.follow(st, "c", AREA, { tab = 50 })
      local ltr = scroller.layout(st, AREA, { tab = 50 })
      local rtl = scroller.layout(st, AREA, { tab = 50, rtl = true })
      assert.same({ "a" }, ltr.before)
      assert.same(ltr.before, rtl.before)
      for id, r in pairs(ltr.rects) do
        assert.equal(AREA.width - r.x - r.width, rtl.rects[id].x)
      end
      -- start tab on the right in manga: the columns end 50px short of it
      assert.equal(1150, rtl.rects.b.x + rtl.rects.b.width)
    end)
  end)

  describe("layout, vertical (#630)", function()
    -- a portrait work area: the strip runs top to bottom along its height
    local TALL = { x = 10, y = 20, width = 800, height = 1200 }
    local V = { vertical = true }
    local function row(y, h) return { x = 10, y = y, width = 800, height = h } end

    it("stacks rows from the top edge, whole width, fractions of the height", function()
      local out = scroller.layout(strip({ "a", "b" }), TALL, V)
      assert.same(row(20, 600), out.rects.a)
      assert.same(row(620, 600), out.rects.b)
      assert.same({ a = 600, b = 600 }, out.widths)
    end)

    it("hides rows below the view and lists them after, nearest first", function()
      local out = scroller.layout(strip({ "a", "b", "c", "d" }), TALL, V)
      assert.same({ "a", "b" }, keys(out.rects))
      assert.same({ "c", "d" }, out.after)
      assert.same({}, out.before)
    end)

    it("ignores rtl: both skins run top to bottom", function()
      local out = scroller.layout(strip({ "a", "b" }), TALL, { vertical = true, rtl = true })
      assert.same(row(20, 600), out.rects.a)
    end)

    it("reserves the tabs at the top and bottom once the strip overflows", function()
      local st = strip({ "a", "b", "c", "d" })
      st.offset, st.unit = 550, 1100
      local out = scroller.layout(st, TALL, { vertical = true, tab = 50 })
      -- unit 1100: rows 550 high, b just below the top tab, c above the bottom one
      assert.same(row(70, 550), out.rects.b)
      assert.same(row(620, 550), out.rects.c)
      assert.same({ "a" }, out.before)
      assert.same({ "d" }, out.after)
    end)

    it("cuts a straddling row at its true y", function()
      local st = strip({ "a", "b", "c" })
      st.offset = 300
      local out = scroller.layout(st, TALL, { vertical = true, edge = "cut" })
      assert.same(row(-280, 600), out.rects.a)
      assert.is_true(out.cut.a and out.cut.c)
    end)

    it("scrolls, follows and aligns along the height", function()
      local st = strip({ "a", "b", "c", "d" })
      assert.equal("c", scroller.scroll(st, 2, "a", TALL, V))
      assert.equal(1200, st.offset)
      assert.equal(0, scroller.follow(st, "a", TALL, V))
      assert.equal(300, scroller.align(st, "b", "centre", TALL, V))
      -- the same strip on a landscape area of that size would clamp at 1200
      -- px wide: the vertical axis measures the height
      assert.equal(1200, scroller.align(st, "d", "end", TALL, V))
    end)
  end)

  describe("vertical", function()
    it("is the axis of a screen taller than it is wide", function()
      assert.is_true(scroller.vertical({ width = 800, height = 1280 }))
      assert.is_false(scroller.vertical({ width = 1280, height = 800 }))
      assert.is_false(scroller.vertical({ width = 1000, height = 1000 }))
    end)
  end)

  describe("tabs", function()
    local opts = { tab = 50 }

    it("takes fractions of the area less both tabs once the strip overflows", function()
      local st = strip({ "a", "b", "c" })
      local out = scroller.layout(st, AREA, opts)
      -- unit 1100: halves are 550; at the start only the end tab shows
      assert.same({ a = rect(0, 550), b = rect(550, 550) }, out.rects)
      assert.same({ "c" }, out.after)
    end)

    it("shifts past the start tab once words are hidden before", function()
      local st = strip({ "a", "b", "c" })
      scroller.follow(st, "c", AREA, opts)
      local out = scroller.layout(st, AREA, opts)
      assert.same({ b = rect(50, 550), c = rect(600, 550) }, out.rects)
      assert.same({ "a" }, out.before)
      assert.same({}, out.after)
    end)

    it("shows both tabs in the middle of a long strip", function()
      local st = strip({ "a", "b", "c", "d", "e" }, 1 / 3)
      scroller.align(st, "c", "centre", AREA, opts)
      local out = scroller.layout(st, AREA, opts)
      assert.same({ "b", "c", "d" }, keys(out.rects))
      assert.same({ "a" }, out.before)
      assert.same({ "e" }, out.after)
      assert.same({}, out.cut)
    end)

    it("keeps a column hidden while it straddles an edge", function()
      local st = strip({ "a", "b", "c" })
      st.offset = 100
      local out = scroller.layout(st, AREA, opts)
      assert.same({ "b" }, keys(out.rects))
      assert.same({ "a" }, out.before)
      assert.same({ "c" }, out.after)
    end)
  end)

  describe("cut", function()
    it("shows a straddling column at its true x and marks it", function()
      local st = strip({ "a", "b", "c" })
      st.offset = 300
      local out = scroller.layout(st, AREA, { edge = "cut", tab = 50 })
      assert.same({ a = rect(-300, 600), b = rect(300, 600), c = rect(900, 600) }, out.rects)
      assert.same({ a = true, c = true }, out.cut)
      assert.same({}, out.before)
    end)

    it("still hides columns wholly off screen", function()
      local st = strip({ "a", "b", "c", "d", "e", "f" }, 1 / 3)
      st.offset = 500
      local out = scroller.layout(st, AREA, { edge = "cut" })
      assert.same({ "b", "c", "d", "e" }, keys(out.rects))
      assert.same({ b = true, e = true }, out.cut)
      assert.same({ "a" }, out.before)
      assert.same({ "f" }, out.after)
    end)

    it("mirrors the cut for right to left", function()
      local st = strip({ "a", "b", "c" })
      st.offset = 300
      local out = scroller.layout(st, AREA, { edge = "cut", rtl = true })
      assert.same({ a = rect(900, 600), b = rect(300, 600), c = rect(-300, 600) }, out.rects)
    end)
  end)

  describe("follow", function()
    it("does not move while the cursor is in view", function()
      local st = strip({ "a", "b", "c" })
      assert.equal(0, scroller.follow(st, "b", AREA))
    end)

    it("moves just enough toward the end, then back to the start", function()
      local st = strip({ "a", "b", "c", "d" }, 1 / 3)
      assert.equal(400, scroller.follow(st, "d", AREA))
      assert.equal(400, scroller.follow(st, "b", AREA))
      assert.equal(0, scroller.follow(st, "a", AREA))
    end)

    it("keeps sidescrolloff columns either side", function()
      local st = strip({ "a", "b", "c", "d", "e" }, 1 / 4)
      assert.equal(0, scroller.follow(st, "c", AREA, { sidescrolloff = 1 }))
      assert.equal(300, scroller.follow(st, "d", AREA, { sidescrolloff = 1 }))
      assert.equal(0, scroller.follow(st, "b", AREA, { sidescrolloff = 1 }))
    end)

    it("drops sidescrolloff that does not fit", function()
      local st = strip({ "a", "b", "c" }, 2 / 3)
      assert.equal(400, scroller.follow(st, "b", AREA, { sidescrolloff = 1 }))
      local out = scroller.layout(st, AREA)
      assert.same({ "b" }, keys(out.rects))
    end)

    it("ignores an unknown cursor", function()
      local st = strip({ "a", "b", "c" })
      st.offset = 600
      assert.equal(600, scroller.follow(st, "zz", AREA))
    end)

    it("keeps the view when the screen width changes", function()
      local st = strip({ "a", "b", "c", "d" }, 1 / 3)
      scroller.follow(st, "d", AREA)
      local wide = { x = 0, y = 20, width = 2400, height = 600 }
      local out = scroller.layout(st, wide)
      assert.equal(800, st.offset)
      assert.same({ "b", "c", "d" }, keys(out.rects))
    end)

    it("pulls the view back when the strip shrinks", function()
      local st = strip({ "a", "b", "c", "d" })
      scroller.follow(st, "d", AREA)
      scroller.sync(st, { "a", "b" })
      local out = scroller.layout(st, AREA)
      assert.equal(0, st.offset)
      assert.same({ "a", "b" }, keys(out.rects))
    end)
  end)

  describe("align", function()
    local st
    before_each(function() st = strip({ "a", "b", "c", "d", "e" }, 1 / 3) end)

    it("puts the cursor at the start edge", function()
      assert.equal(400, scroller.align(st, "b", "start", AREA))
    end)

    it("puts the cursor at the end edge", function()
      assert.equal(400, scroller.align(st, "d", "end", AREA))
    end)

    it("centres the cursor", function()
      assert.equal(400, scroller.align(st, "c", "centre", AREA))
    end)

    it("stops at the strip's ends instead of showing blank", function()
      assert.equal(0, scroller.align(st, "a", "centre", AREA))
      assert.equal(800, scroller.align(st, "e", "start", AREA))
      assert.equal(0, scroller.align(st, "a", "end", AREA))
    end)
  end)

  describe("scroll", function()
    it("steps one column toward the end and back", function()
      local st = strip({ "a", "b", "c", "d" }, 1 / 3)
      assert.equal("b", scroller.scroll(st, 1, "a", AREA))
      assert.equal(400, st.offset)
      assert.equal("b", scroller.scroll(st, -1, "b", AREA))
      assert.equal(0, st.offset)
    end)

    it("stops at the strip's ends", function()
      local st = strip({ "a", "b", "c" }, 1 / 3)
      scroller.scroll(st, 1, "a", AREA)
      assert.equal(0, st.offset)
      scroller.scroll(st, -3, "a", AREA)
      assert.equal(0, st.offset)
    end)

    it("moves a cursor left behind to the nearest whole column", function()
      local st = strip({ "a", "b", "c", "d", "e" }, 1 / 3)
      assert.equal("c", scroller.scroll(st, 2, "a", AREA))
      scroller.follow(st, "e", AREA)
      assert.equal("c", scroller.scroll(st, -2, "e", AREA))
    end)

    it("keeps a cursor still in view", function()
      local st = strip({ "a", "b", "c", "d" }, 1 / 3)
      assert.equal("c", scroller.scroll(st, 1, "c", AREA))
    end)
  end)

  describe("park_point", function()
    local function g(x, y, w, h) return { x = x, y = y, width = w or 960, height = h or 600 } end
    local function int16(v) return v >= -32768 and v <= 32767 end

    it("parks one screen's clients below it", function()
      assert.same({ 0, 30000 }, { scroller.park_point({ g(0, 0) }, 1) })
    end)

    it("parks below either of two heads side by side", function()
      local geoms = { g(0, 0), g(960, 0) }
      assert.same({ 0, 30000 }, { scroller.park_point(geoms, 1) })
      assert.same({ 960, 30000 }, { scroller.park_point(geoms, 2) })
    end)

    it("parks above a head with another stacked below it (S0's fake_screen)", function()
      local geoms = { g(0, 0), g(960, 0), g(960, 600) }
      assert.same({ 960, -30000 }, { scroller.park_point(geoms, 2) })
      assert.same({ 960, 30000 }, { scroller.park_point(geoms, 3) })
      -- below head 1 is nearer head 3's corner: above it is
      assert.same({ 0, -30000 }, { scroller.park_point(geoms, 1) })
    end)

    it("parks sideways in a column of three stacked heads", function()
      local geoms = { g(0, 0), g(0, 600), g(0, 1200) }
      assert.same({ -30000, 600 }, { scroller.park_point(geoms, 2) })
    end)

    it("parks below or above two portrait heads, side by side or stacked (#630)", function()
      local side = { { x = 0, y = 0, width = 800, height = 1280 }, { x = 800, y = 0, width = 800, height = 1280 } }
      assert.same({ 0, scroller.FAR }, { scroller.park_point(side, 1) })
      assert.same({ 800, scroller.FAR }, { scroller.park_point(side, 2) })
      local stack = { { x = 0, y = 0, width = 800, height = 1280 }, { x = 0, y = 1280, width = 800, height = 1280 } }
      assert.same({ 0, -scroller.FAR }, { scroller.park_point(stack, 1) })
      assert.same({ 0, scroller.FAR }, { scroller.park_point(stack, 2) })
    end)

    it("finds no point for the boxed-in middle of a 3x3 wall", function()
      local geoms = {}
      for row = 0, 2 do
        for col = 0, 2 do geoms[#geoms + 1] = g(col * 960, row * 600) end
      end
      assert.is_nil(scroller.park_point(geoms, 5))
      for i = 1, 9 do
        if i ~= 5 then assert.is_not_nil(scroller.park_point(geoms, i)) end
      end
    end)

    it("is nil for an unknown screen", function()
      assert.is_nil(scroller.park_point({ g(0, 0) }, 2))
    end)

    it("stays within X11's int16 origins, and its screen is the nearest", function()
      local layouts = {
        { g(0, 0) },
        { g(0, 0), g(960, 0) },
        { g(0, 0), g(960, 0), g(960, 600) },
        { g(0, 0, 3840, 2160), g(3840, 0, 1920, 1080), g(-1920, 1080, 1920, 1080) },
      }
      for _, geoms in ipairs(layouts) do
        for own = 1, #geoms do
          local x, y = scroller.park_point(geoms, own)
          assert.is_true(int16(x) and int16(y))
          -- rule 2 by brute force: no screen is closer to (x, y)
          local function d2(s)
            local dx = math.max(s.x - x, 0, x - (s.x + s.width - 1))
            local dy = math.max(s.y - y, 0, y - (s.y + s.height - 1))
            return dx * dx + dy * dy
          end
          for i, s in ipairs(geoms) do
            if i ~= own then assert.is_true(d2(s) > d2(geoms[own])) end
          end
        end
      end
    end)
  end)

  describe("park_rect", function()
    local function g(x, y) return { x = x, y = y, width = 960, height = 600 } end

    it("parks at the far point, keeping the column's size", function()
      assert.same({ x = 960, y = scroller.FAR, width = 480, height = 580 },
        scroller.park_rect({ g(0, 0), g(960, 0) }, 2, 480, 580))
    end)

    it("overlaps a boxed-in screen's top row by 1px", function()
      local wall = {}
      for r = 0, 2 do for c = 0, 2 do wall[#wall + 1] = g(c * 960, r * 600) end end
      assert.same({ x = 960, y = 600 - 580 + 1, width = 480, height = 580 },
        scroller.park_rect(wall, 5, 480, 580))
    end)
  end)

  describe("check and edge", function()
    it("takes tabs or cut, nothing else", function()
      assert.is_nil(scroller.check(nil, { edge = "tabs" }))
      assert.is_nil(scroller.check({ edge = "cut" }, { edge = "cut" }))
      assert.matches("'scroll.edge' must be one of", scroller.check({ edge = "x" }, { edge = "x" }), 1, true)
      assert.matches("unknown key 'scroll.width'", scroller.check({ width = 1 }, { edge = "tabs" }), 1, true)
      assert.matches("'scroll' must be a table", scroller.check("cut", { edge = "tabs" }), 1, true)
    end)

    it("cuts on one screen only", function()
      assert.are.equal("cut", scroller.edge("cut", 1))
      assert.are.equal("tabs", scroller.edge("cut", 2))
      assert.are.equal("tabs", scroller.edge("tabs", 1))
    end)
  end)
end)
