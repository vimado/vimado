local utf8 = require("vimado.luacompat").utf8
local tasklist = require("vimado.tasklist")

local function sum(t)
  local s = 0
  for _, v in ipairs(t) do s = s + v end
  return s
end

describe("tasklist.shorten", function()
  it("keeps a short string", function()
    assert.are.equal("kitty", tasklist.shorten("kitty", 12))
    assert.are.equal("exactly12chr", tasklist.shorten("exactly12chr", 12))
  end)

  it("cuts to n codepoints, the last an ellipsis", function()
    assert.are.equal("Home Assist…", tasklist.shorten("Home Assistant", 12))
    assert.are.equal(12, utf8.len(tasklist.shorten("Home Assistant", 12)))
  end)

  it("counts codepoints, not bytes", function()
    assert.are.equal("GitHub — vi…", tasklist.shorten("GitHub — vimado/vimado", 12))
    assert.are.equal("漢字かな", tasklist.shorten("漢字かな", 4))
    assert.are.equal("漢字か…", tasklist.shorten("漢字かなカナ", 4))
  end)

  it("drops a space left before the ellipsis, collapses whitespace", function()
    assert.are.equal("ab…", tasklist.shorten("ab cdef", 4))
    assert.are.equal("a b", tasklist.shorten("  a \n\t b  ", 12))
  end)

  it("survives an invalid UTF-8 title", function()
    assert.are.equal("ab\255…", tasklist.shorten("ab\255cdef", 4))
  end)

  it("handles nil and a zero length", function()
    assert.are.equal("", tasklist.shorten(nil, 5))
    assert.are.equal("", tasklist.shorten("abc", 0))
    assert.are.equal("…", tasklist.shorten("abc", 1))
  end)
end)

describe("tasklist.label", function()
  it("shows the focused task's class alone, lower-case", function()
    assert.are.equal("firefox", tasklist.label({ class = "Firefox", name = "Mozilla Firefox" }, true, 12))
    assert.are.equal("org.gnome.nautilus",
      tasklist.label({ class = "org.gnome.Nautilus", name = "Home" }, true, 12))
  end)

  it("shows ? for a classless focused client, never its title", function()
    assert.are.equal("?", tasklist.label({ name = "secret" }, true, 12))
    assert.are.equal("?", tasklist.label({ class = "", name = "secret" }, true, 12))
  end)

  it("shows other tasks' names, shortened", function()
    assert.are.equal("Home Assist…", tasklist.label({ class = "firefox", name = "Home Assistant" }, false, 12))
    assert.are.equal("Home…", tasklist.label({ class = "firefox", name = "Home Assistant" }, false, 5))
  end)

  it("falls back to the class without a name", function()
    assert.are.equal("kitty", tasklist.label({ class = "kitty" }, false, 12))
    assert.are.equal("kitty", tasklist.label({ class = "kitty", name = "  " }, false, 12))
    assert.are.equal("org.gnome.…", tasklist.label({ class = "org.gnome.Nautilus" }, false, 11))
    assert.are.equal("?", tasklist.label({}, false, 12))
  end)
end)

describe("tasklist.plan", function()
  it("keeps natural widths when they fit, raised to the minimum", function()
    local p = tasklist.plan({ 80, 30, 100 }, 400, 56, 30, 1)
    assert.are.same({ 80, 56, 100 }, p.widths)
    assert.are.equal(3, p.shown)
    assert.are.equal(0, p.hidden)
    assert.is_false(p.cursor)
  end)

  it("shrinks the widest tasks first", function()
    local p = tasklist.plan({ 60, 200, 300 }, 300, 56, 30, 2)
    assert.are.equal(60, p.widths[1])
    assert.are.equal(p.widths[2], p.widths[3])
    assert.is_true(sum(p.widths) <= 300)
    assert.is_true(sum(p.widths) >= 298)
    assert.are.equal(0, p.hidden)
  end)

  it("never shrinks below the minimum while every task fits at it", function()
    local p = tasklist.plan({ 200, 200, 200, 200, 200 }, 280, 56, 30)
    assert.are.same({ 56, 56, 56, 56, 56 }, p.widths)
    assert.are.equal(0, p.hidden)
  end)

  it("folds the rest into +n once the minimum won't fit", function()
    local w = {}
    for i = 1, 12 do w[i] = 90 end
    local p = tasklist.plan(w, 400, 56, 30, 3)
    assert.are.equal(6, p.shown)            -- floor((400 - 30) / 56)
    assert.are.equal(6, p.hidden)
    assert.are.equal(6, #p.widths)
    assert.is_true(sum(p.widths) <= 370)
    for _, v in ipairs(p.widths) do assert.is_true(v >= 56) end
    assert.is_false(p.cursor)
    assert.are.equal("+6", tasklist.more_text(p.hidden))
  end)

  it("flags the cursor when the focused task is folded", function()
    local w = {}
    for i = 1, 12 do w[i] = 90 end
    assert.is_true(tasklist.plan(w, 400, 56, 30, 7).cursor)
    assert.is_false(tasklist.plan(w, 400, 56, 30, 6).cursor)
    assert.is_false(tasklist.plan(w, 400, 56, 30, nil).cursor)
  end)

  it("folds everything when not even one task fits", function()
    local p = tasklist.plan({ 90, 90 }, 60, 56, 30, 1)
    assert.are.equal(0, p.shown)
    assert.are.equal(2, p.hidden)
    assert.are.same({}, p.widths)
    assert.is_true(p.cursor)
  end)

  it("plans an empty line", function()
    local p = tasklist.plan({}, 400, 56, 30)
    assert.are.same({}, p.widths)
    assert.are.equal(0, p.shown)
    assert.are.equal(0, p.hidden)
  end)
end)

describe("tasklist.plan with a minimum per task", function()
  it("keeps a titlebar-less task's controls while shrinking the rest", function()
    local p = tasklist.plan({ 200, 200, 200 }, 300, { 56, 120, 56 }, 30)
    assert.are.equal(0, p.hidden)
    assert.is_true(p.widths[2] >= 120)
    assert.is_true(p.widths[1] >= 56 and p.widths[3] >= 56)
    assert.is_true(sum(p.widths) <= 300)
  end)

  it("folds earlier when the head's minimums run out", function()
    local p = tasklist.plan({ 150, 150, 150, 150 }, 300, { 100, 100, 100, 56 }, 30)
    assert.are.equal(2, p.shown)             -- 100 + 100 <= 270, + 100 > 270
    assert.are.equal(2, p.hidden)
    assert.is_true(sum(p.widths) <= 270)
  end)
end)

describe("tasklist.controls", function()
  local s1, s2 = {}, {}

  it("is maximize then close, a glyph and a pictogram each", function()
    local lineicons = require("vimado.lineicons")
    local ids = {}
    for i, e in ipairs(tasklist.CONTROLS) do
      ids[i] = e.id
      assert.is_string(e.glyph)
      assert.is_table(lineicons.ops(e.icon))
    end
    assert.are.same({ "maximize", "close" }, ids)
    assert.is_true(tasklist.CONTROLS[2].danger)
  end)

  it("shows on the focused client's screen only", function()
    assert.are.equal(tasklist.CONTROLS, tasklist.controls({ screen = s1 }, s1))
    assert.are.same({}, tasklist.controls({ screen = s1 }, s2))
  end)

  it("shows nothing without a focused client", function()
    assert.are.same({}, tasklist.controls(nil, s1))
  end)
end)

describe("tasklist.task_close", function()
  it("is on a bare task unless it is the focused one", function()
    assert.is_true(tasklist.task_close(true, false))
    assert.is_false(tasklist.task_close(true, true))
    assert.is_false(tasklist.task_close(false, false))
    assert.is_false(tasklist.task_close(false, true))
  end)
end)

describe("tasklist.label with a terminal's name (#710)", function()
  local termname = require("vimado.termname")
  local tasklist = require("vimado.tasklist")
  it("is the program when focused, its line otherwise", function()
    local c = { class = "kitty", name = "ssh -p 22 me@garden" }
    local n = termname.of(c.class, c.name, "kitty")
    assert.are.equal("ssh garden", tasklist.label(c, true, 20, n))
    assert.are.equal("ssh garden", tasklist.label(c, false, 20, n))
    local sh = { class = "kitty", name = "~/dev/vimado" }
    local sn = termname.of(sh.class, sh.name, "kitty")
    assert.are.equal("kitty", tasklist.label(sh, true, 20, sn))
    assert.are.equal("~/dev/vimado", tasklist.label(sh, false, 20, sn))
  end)
end)
