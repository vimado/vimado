local bartab = require("vimado.bartab")

local function sum(t, idx)
  local s = 0
  for _, i in ipairs(idx) do s = s + t[i] end
  return s
end

describe("bartab.on", function()
  it("draws tabs unless titlebars_on_tiled brings the old look back", function()
    assert.is_true(bartab.on({ titlebars_on_tiled = false }))
    assert.is_false(bartab.on({ titlebars_on_tiled = true }))
  end)
end)

describe("bartab.wide", function()
  local s, other = {}, {}
  local a = { screen = s }
  local b = { screen = s }
  local m = { screen = s, minimized = true }

  it("is the focused client on this screen", function()
    assert.are.equal(2, bartab.wide({ a, b }, b, {}))
  end)

  it("is the last-focused client listed when focus is elsewhere", function()
    local away = { screen = other }
    assert.are.equal(1, bartab.wide({ a, b }, away, { away, a, b }))
    assert.are.equal(2, bartab.wide({ a, b }, nil, { b, a }))
  end)

  it("skips a minimized client from history, keeps a focused one", function()
    assert.are.equal(2, bartab.wide({ m, a }, nil, { m, a }))
    assert.are.equal(1, bartab.wide({ m, a }, m, {}))
  end)

  it("is nil with nothing to pick", function()
    assert.is_nil(bartab.wide({}, nil, {}))
    assert.is_nil(bartab.wide({ m }, nil, { m }))
    assert.is_nil(bartab.wide({ a }, nil, {}))
  end)
end)

describe("bartab.plan", function()
  it("gives one client the whole middle", function()
    local p = bartab.plan({ 80 }, 900, 56, 30, 1, 180)
    assert.are.same({ 1 }, p.order)
    assert.are.equal(900, p.widths[1])
    assert.are.equal(0, p.hidden)
  end)

  it("gives chips their natural width and the focus tab the rest", function()
    local p = bartab.plan({ 100, 80, 120 }, 900, 56, 30, 2, 180)
    assert.are.same({ 1, 2, 3 }, p.order)
    assert.are.equal(100, p.widths[1])
    assert.are.equal(120, p.widths[3])
    assert.are.equal(680, p.widths[2])
    assert.are.equal(900, sum(p.widths, p.order))
  end)

  it("keeps the focus tab at 40% of the middle, shrinking the widest chips", function()
    local p = bartab.plan({ 300, 300, 300, 60 }, 1000, 56, 30, 4, 180)
    assert.are.equal(400, p.widths[4])
    assert.are.equal(1000, sum(p.widths, p.order))
    assert.is_true(p.widths[1] <= 200)
  end)

  it("never goes under wide_min on a narrow bar", function()
    local p = bartab.plan({ 100, 100 }, 300, 56, 30, 1, 180)
    assert.is_true(p.widths[1] >= 180)
    assert.is_true(sum(p.widths, p.order) <= 300)
  end)

  it("folds the tail chips into +n, the focus tab never", function()
    local w = {}
    for i = 1, 12 do w[i] = 150 end
    local p = bartab.plan(w, 1000, 56, 30, 12, 180)
    assert.is_true(p.hidden > 0)
    local seen = {}
    for _, i in ipairs(p.order) do seen[i] = true end
    assert.is_true(seen[12])
    -- the last task focused: after the shown chips, the folded ones before it
    assert.are.equal(12, p.order[#p.order])
    for _, i in ipairs(p.folded) do assert.is_nil(seen[i]) end
    assert.are.equal(12, #p.order + #p.folded)
    assert.is_true(sum(p.widths, p.order) + 30 <= 1000)
    assert.is_false(p.cursor)
  end)

  it("keeps the focus tab in line order among the shown chips", function()
    local w = {}
    for i = 1, 12 do w[i] = 150 end
    local p = bartab.plan(w, 1000, 56, 30, 2, 180)
    assert.are.equal(1, p.order[1])
    assert.are.equal(2, p.order[2])
    assert.are.equal(3, p.order[3])
  end)

  it("plans plain chips without a focus tab", function()
    local p = bartab.plan({ 100, 80 }, 900, 56, 30, nil, 180)
    assert.are.same({ 1, 2 }, p.order)
    assert.are.equal(100, p.widths[1])
    assert.are.equal(80, p.widths[2])
  end)
end)

describe("bartab.label", function()
  it("gives the focus tab the app and the title", function()
    assert.are.same({ app = "firefox", title = "Mozilla Firefox" },
      bartab.label({ class = "Firefox", name = "Mozilla Firefox" }, true, 12))
    assert.are.same({ app = "?", title = "" }, bartab.label({}, true, 12))
  end)

  it("gives a chip the name cut, else the class", function()
    assert.are.same({ title = "Home Assist…" },
      bartab.label({ class = "firefox", name = "Home Assistant" }, false, 12))
    assert.are.same({ title = "xterm" }, bartab.label({ class = "XTerm" }, false, 12))
  end)

  it("joins the focus tab's text with a middle dot", function()
    assert.are.equal("firefox · Home", bartab.text({ app = "firefox", title = "Home" }))
    assert.are.equal("firefox", bartab.text({ app = "firefox", title = "" }))
    assert.are.equal("Home", bartab.text({ title = "Home" }))
  end)
end)

describe("bartab.body", function()
  local o = { pad = 10, gap = 6, glyph = 12, props = 20, mark = 14, close = 14, title = 100 }

  it("measures a chip's natural width", function()
    assert.are.equal(10 + 12 + 6 + 100 + 6 + 20 + 6 + 14 + 6 + 14 + 10 + 1, bartab.natural(o))
    assert.are.equal(10 + 12 + 6 + 100 + 10 + 1,
      bartab.natural({ pad = 10, gap = 6, glyph = 12, props = 0, mark = 0, close = 0, title = 100 }))
  end)

  it("lays the parts left to right, the title taking the rest", function()
    local r = bartab.body(300, o)
    assert.are.same({ x = 10, w = 12 }, r.glyph)
    assert.are.same({ x = 28, w = 20 }, r.props)
    assert.are.equal(54, r.title.x)
    assert.are.same({ x = 300 - 1 - 10 - 14, w = 14 }, r.close)
    assert.are.equal(r.close.x - 6 - 14, r.mark.x)
    assert.are.equal(r.mark.x - 6 - r.title.x, r.title.w)
  end)

  it("leaves no negative title room", function()
    local r = bartab.body(40, o)
    assert.are.equal(0, r.title.w)
  end)

  it("centres a chip's content in the room its hidden close keeps (#707)", function()
    local q = { pad = 8, gap = 6, glyph = 10, props = 0, mark = 0, close = 14, title = 40 }
    local w = bartab.natural(q)
    q.close = 0 -- placed: the × hidden, its room kept
    local r = bartab.body(w, q)
    local right = w - 1 - (r.title.x + q.title)
    assert.are.equal(r.glyph.x, right)
    assert.are.equal(r.glyph.x + 10 + 6, r.title.x)
    assert.are.equal(q.title, r.title.w)
  end)

  it("leads nothing with the close drawn or the title cut", function()
    assert.are.equal(10, bartab.body(300, o).glyph.x)
    local q = { pad = 8, gap = 6, glyph = 10, props = 0, mark = 0, close = 0, title = 400 }
    assert.are.equal(8, bartab.body(120, q).glyph.x)
  end)

  it("hits the close box, else the tab", function()
    local r = bartab.body(300, o)
    assert.are.equal("close", bartab.hit(r, r.close.x + 1))
    assert.are.equal("tab", bartab.hit(r, 20))
    assert.are.equal("tab", bartab.hit(bartab.body(300, { pad = 10, gap = 6, glyph = 12, props = 0,
      mark = 0, close = 0, title = 50 }), 290))
  end)
end)

describe("bartab.hint", function()
  local levels = { 120, 50, 0 }

  it("keeps the whole hint while the tabs get what they want", function()
    assert.are.equal(1, bartab.hint(levels, 600, 480))
  end)

  it("shortens it, then hides it, as the tabs want more", function()
    assert.are.equal(2, bartab.hint(levels, 600, 481))
    assert.are.equal(2, bartab.hint(levels, 600, 550))
    assert.are.equal(3, bartab.hint(levels, 600, 551))
    assert.are.equal(3, bartab.hint(levels, 600, 5000))
  end)

  it("is the last level with no levels to spare", function()
    assert.are.equal(1, bartab.hint({ 0 }, 10, 50))
  end)
end)

describe("bartab.click", function()
  it("ignores a click on the focus tab, focuses a chip", function()
    assert.are.equal("none", bartab.click(true))
    assert.are.equal("focus", bartab.click(false))
  end)
end)

describe("bartab.controls", function()
  local s = {}
  it("shows – □ × on the focused client's tab on its screen only", function()
    local c = { screen = s }
    assert.are.same({ "minimize", "maximize", "close" },
      (function()
        local ids = {}
        for i, e in ipairs(bartab.controls(c, c, s)) do ids[i] = e.id end
        return ids
      end)())
    assert.are.same({}, bartab.controls(c, { screen = s }, s))
    assert.are.same({}, bartab.controls(c, c, {}))
    assert.are.same({}, bartab.controls(nil, c, s))
  end)

  it("names a lineicon and a glyph for each", function()
    for _, e in ipairs(bartab.CONTROLS) do
      assert.is_string(e.glyph)
      assert.is_string(e.icon)
    end
    assert.is_true(bartab.CONTROLS[3].danger)
  end)
end)

describe("bartab.label with a terminal's name (#710)", function()
  local termname = require("vimado.termname")
  local bartab = require("vimado.bartab")
  it("puts the program in the focus tab's app, the rest as its title", function()
    local c = { class = "kitty", name = "nvim vimado/minimap.lua" }
    local n = termname.of(c.class, c.name, "kitty")
    assert.are.same({ app = "nvim", title = "vimado/minimap.lua" }, bartab.label(c, true, 20, n))
    assert.are.equal("nvim · vimado/minimap.lua", bartab.text(bartab.label(c, true, 20, n)))
    assert.are.same({ title = "nvim vimado/minim…" }, bartab.label(c, false, 18, n))
    local h = { class = "kitty", name = "htop" }
    assert.are.equal("htop", bartab.text(bartab.label(h, true, 20, termname.of(h.class, h.name, "kitty"))))
  end)
  it("keeps the class at a prompt and for other clients", function()
    local sh = { class = "kitty", name = "me@box: ~/dev" }
    assert.are.same({ app = "kitty", title = "~/dev" }, bartab.label(sh, true, 20, termname.of(sh.class, sh.name, "kitty")))
    assert.are.same({ app = "firefox", title = "x" }, bartab.label({ class = "Firefox", name = "x" }, true, 20, nil))
  end)
end)

describe("bartab.chip_props (#733)", function()
  local list = { { id = "master" }, { id = "floating" }, { id = "sticky" }, { id = "ontop" } }
  it("keeps the floating glyph, the sticky one while layers pin", function()
    assert.same({ { id = "floating" }, { id = "sticky" } }, bartab.chip_props(list, true))
    assert.same({ { id = "floating" } }, bartab.chip_props(list, false))
    assert.same({}, bartab.chip_props({ { id = "master" } }, true))
  end)
end)

describe("bartab.plan glyph chips (#768, BarSpace 3A)", function()
  local function crowd(n, w)
    local t = {}
    for i = 1, n do t[i] = w end
    return t
  end

  it("leaves chips alone while their floors fit", function()
    local p = bartab.plan({ 100, 80, 120 }, 900, 56, 30, 2, 180, 40)
    assert.are.same({}, p.glyph)
    assert.are.equal(0, p.hidden)
  end)

  it("turns chips glyph-only from the tail before anything folds", function()
    -- 12 clients, the focus tab first: 11 chips at the 56px floor need 616
    local p = bartab.plan(crowd(12, 150), 900, 56, 34, 1, 220, 40)
    assert.are.equal(0, p.hidden)
    assert.is_nil(p.glyph[2])
    assert.is_true(p.glyph[12])
    -- glyph-only ones are a tail run
    local seen = false
    for i = 2, 12 do
      if p.glyph[i] then seen = true else assert.is_false(seen) end
    end
    for i in pairs(p.glyph) do assert.are.equal(40, p.widths[i]) end
    assert.are.equal(900, sum(p.widths, p.order))
    assert.is_true(p.widths[1] >= 360)
  end)

  it("folds the tail only once every chip is glyph-only", function()
    local p = bartab.plan(crowd(30, 150), 900, 56, 34, 1, 220, 40)
    assert.is_true(p.hidden > 0)
    for _, i in ipairs(p.order) do
      if i ~= 1 then assert.is_true(p.glyph[i]) end
    end
    assert.are.equal(30, #p.order + #p.folded)
    assert.is_true(sum(p.widths, p.order) + 34 <= 900)
  end)

  it("shows 12 clients at 1280 px with no +n", function()
    -- the bar's middle at 1280 with the items in the gutter: ~1000px
    local p = bartab.plan(crowd(12, 130), 1000, 56, 34, 5, 220, 40)
    assert.are.equal(0, p.hidden)
    assert.are.equal(12, #p.order)
  end)

  it("takes one glyph width per task and skips one no narrower than its floor", function()
    local g = crowd(6, 40)
    g[6] = 70
    local p = bartab.plan(crowd(6, 150), 420, 56, 34, 1, 180, g)
    assert.is_nil(p.glyph[6])
    assert.is_true(p.glyph[5])
  end)

  it("matches the old plan without a glyph width", function()
    local w = crowd(12, 150)
    local a, b = bartab.plan(w, 1000, 56, 30, 12, 180), bartab.plan(w, 1000, 56, 30, 12, 180, nil)
    assert.are.same(a.order, b.order)
    assert.are.same(a.widths, b.widths)
    assert.are.same({}, b.glyph)
  end)
end)

describe("bartab.glyph_only", function()
  it("marks the tail while the floors overflow", function()
    assert.are.same({ [3] = true, [2] = true },
      bartab.glyph_only({ 0, 0, 0 }, { 56, 56, 56 }, 140, { 1, 2, 3 }, 40))
    assert.are.same({}, bartab.glyph_only({ 0, 0 }, { 56, 56 }, 140, nil, 40))
  end)
end)

describe("bartab.drop", function()
  local o = { row = 22, pad = 3, width = 160 }

  it("hangs under the bar, right edge on +n's", function()
    local r = bartab.drop(4, o, { x = 900, w = 34 }, { x = 0, y = 28, w = 1280 })
    assert.are.same({ x = 774, y = 28, w = 160, h = 94 }, r)
  end)

  it("stays on the screen", function()
    assert.are.equal(1280, bartab.drop(1, o, { x = 20, w = 34 }, { x = 1280, y = 0, w = 1920 }).x)
    assert.are.equal(100, bartab.drop(1, o, { x = 0, w = 34 }, { x = 0, y = 0, w = 100 }).w)
  end)

  it("hit-tests rows, not the pads", function()
    assert.is_nil(bartab.drop_hit(2, o, 4))
    assert.are.equal(1, bartab.drop_hit(3, o, 4))
    assert.are.equal(2, bartab.drop_hit(25, o, 4))
    assert.are.equal(4, bartab.drop_hit(90, o, 4))
    assert.is_nil(bartab.drop_hit(92, o, 4))
  end)
end)
