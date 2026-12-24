local items = require("vimado.gutteritems")
local defaults = require("vimado.defaults")
local aux = require("vimado.aux")

describe("vimado.gutteritems (#766)", function()
  local function ids(set)
    local out = {}
    for id in pairs(set) do out[#out + 1] = id end
    table.sort(out)
    return out
  end

  it("moves the bar's launcher, buttons, kbd, tray and clock by default", function()
    local moved = items.moved(defaults.wibar, defaults.gutter_sections, "vertical")
    assert.are.same({ "clock", "kbd", "launcher", "osk", "palette", "tray" }, ids(moved))
  end)

  it("moves an id only while both wibar.* and gutter_sections list it", function()
    local wibar = { left = { "launcher" }, center = { "tasks" }, right = { "clock" } }
    assert.are.same({ "clock" }, ids(items.moved(wibar, { "taglist", "tray", "clock" }, "vertical")))
    assert.are.same({}, ids(items.moved(wibar, { "taglist" }, "vertical")))
  end)

  it("keeps them in the bar with the portrait (bottom row) gutter", function()
    assert.are.same({}, ids(items.moved(defaults.wibar, defaults.gutter_sections, "horizontal")))
  end)

  it("folds runs of moved ids into blocks and drops the unmoved ones", function()
    local head, tail = aux.sections(defaults.gutter_sections, { sys = true })
    local moved = items.moved(defaults.wibar, defaults.gutter_sections, "vertical")
    local h, t = items.blocks(head, moved), items.blocks(tail, moved)
    -- the launcher is the corner's (#790), never a gutter block
    assert.are.equal("taglist", h[1].id)
    assert.are.equal(1, #h)
    assert.are.same({ "sys", "player" }, { t[1].id, t[2].id })
    assert.are.same({ block = { "palette", "osk", "kbd", "tray", "clock" }, i = 5 }, t[3])
    assert.are.equal(3, #t)
    local only = items.blocks(tail, { clock = true })
    assert.are.same({ block = { "clock" }, i = 9 }, only[3])
    assert.are.equal(3, #only)
  end)

  it("keeps the moved launcher out of every block: the corner holds it (#790)", function()
    local secs = { { id = "launcher", i = 1 }, { id = "palette", i = 2 }, { id = "taglist", i = 3 } }
    assert.are.same({ { block = { "palette" }, i = 2 }, { id = "taglist", i = 3 } },
      items.blocks(secs, { launcher = true, palette = true }))
  end)

  it("draws the corner while the side gutter shows and holds the launcher (#790)", function()
    assert.is_true(items.corner(true, { launcher = true }, "vertical"))
    assert.is_false(items.corner(true, {}, "vertical"))
    assert.is_false(items.corner(false, { launcher = true }, "vertical"))
    assert.is_false(items.corner(true, { launcher = true }, "horizontal"))
    assert.is_false(items.corner(true, nil, "vertical"))
    assert.is_false(items.corner(true, { launcher = true }, nil))
  end)

  it("gives the corner's mark the line's ink on manga only (#797)", function()
    assert.are.equal("#ff0000", items.mark_ground("manga", "#ff0000"))
    assert.is_nil(items.mark_ground("nahui", "#ff0000"))
  end)

  it("splits a run a section interrupts", function()
    local secs = { { id = "tray", i = 1 }, { id = "sys", i = 2 }, { id = "clock", i = 3 } }
    local out = items.blocks(secs, { tray = true, clock = true })
    assert.are.same({ { block = { "tray" }, i = 1 }, { id = "sys", i = 2 }, { block = { "clock" }, i = 3 } }, out)
  end)

  it("hides the bar's cell only while the gutter shows and holds it", function()
    assert.is_true(items.in_gutter(true, { tray = true }, "tray"))
    assert.is_false(items.in_gutter(false, { tray = true }, "tray"))
    assert.is_false(items.in_gutter(true, {}, "tray"))
    assert.is_false(items.in_gutter(true, nil, "tray"))
  end)

  it("turns the tray into a 16px column on the gutter's ground, and back", function()
    local bar = { horizontal = true, spacing = 2, bg = "#111111" }
    local px = function(n) return n * 2 end
    assert.are.same({ horizontal = false, base_size = 32, spacing = 8, bg = "#222222" },
      items.tray_look(true, "#222222", bar, px))
    assert.are.same({ horizontal = true, spacing = 2, bg = "#111111" }, items.tray_look(false, "#222222", bar, px))
  end)

  it("gives the clock block's padding way in a narrow gutter", function()
    assert.are.equal(7, items.clock_pad(80, 24))
    assert.are.equal(2, items.clock_pad(28, 24))
    assert.are.equal(1, items.clock_pad(20, 24))
  end)

  it("makes every movable id a valid gutter section", function()
    for _, id in ipairs(items.IDS) do
      assert.is_nil(aux.check_sections({ id }))
      assert.is_true(items.movable(id))
    end
    assert.is_false(items.movable("taglist"))
  end)

  describe("nahui compaction (#769)", function()
    it("finds the sys section in the gutter's lists", function()
      local head, tail = aux.sections(defaults.gutter_sections, { sys = true })
      assert.is_true(items.holds_sys(head, tail))
      head, tail = aux.sections(defaults.gutter_sections, { sys = false })
      assert.is_false(items.holds_sys(head, tail))
      head, tail = aux.sections({ "taglist", "clock" }, { sys = true })
      assert.is_false(items.holds_sys(head, tail))
    end)

    it("drops the bar's sys only while the shown gutter holds it", function()
      assert.is_true(items.sys_gone(true, true))
      assert.is_false(items.sys_gone(true, false))
      assert.is_false(items.sys_gone(false, true))
      assert.is_false(items.sys_gone(nil, true))
    end)

    it("tightens 8 -> 6 and 4 -> 2 while compact, else leaves them", function()
      assert.are.equal(6, items.fit(true, 8))
      assert.are.equal(2, items.fit(true, 4))
      assert.are.equal(10, items.fit(true, 10))
      assert.are.equal(8, items.fit(false, 8))
      assert.is_true(items.compact(true))
      assert.is_false(items.compact(false))
    end)
  end)
end)
