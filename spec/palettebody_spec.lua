local body = require("vimado.palettebody")

describe("palettebody", function()
  local groups = {
    { title = "apps", items = { { label = "a" }, { label = "b" } } },
    { title = "cmds", items = { { label = "c" } } },
  }

  it("lists titles, rows and a break between groups", function()
    local lines, sel_line, n = body.lines(groups, 3)
    assert.are.equal(3, n)
    assert.are.equal(6, #lines)
    assert.are.equal(groups[1], lines[1].group)
    assert.are.same({ 1, 2 }, { lines[2].index, lines[3].index })
    assert.is_true(lines[4].sep)
    assert.are.equal(groups[2], lines[5].group)
    assert.are.equal("c", lines[6].it.label)
    assert.are.equal(6, sel_line)
  end)

  it("puts the selection on the first line without rows", function()
    local lines, sel_line, n = body.lines({}, 1)
    assert.are.same({}, lines)
    assert.are.same({ 1, 0 }, { sel_line, n })
  end)

  it("scrolls so the selection shows, its title above when going up", function()
    assert.are.equal(1, body.scroll(1, 3, 4))
    assert.are.equal(3, body.scroll(1, 6, 4))
    assert.are.equal(4, body.scroll(6, 5, 4))
    assert.are.equal(1, body.scroll(3, 1, 4))
  end)

  it("stacks the shown lines and hits the one under y", function()
    local lines = body.lines(groups, 1)
    local placed, total = body.place(lines, 2, 3, function(l) return l.sep and 7 or l.group and 20 or 24 end)
    assert.are.equal(55, total)
    assert.are.same({ 0, 24, 48 }, { placed[1].y, placed[2].y, placed[3].y })
    assert.are.equal(lines[3], body.hit(placed, 24).line)
    assert.are.equal(lines[4], body.hit(placed, 54.5).line)
    assert.is_nil(body.hit(placed, 55))
    assert.is_nil(body.hit(placed, -1))
  end)

  it("places fewer lines at the end of the list", function()
    local lines = body.lines(groups, 1)
    local placed = body.place(lines, 5, 4, function() return 10 end)
    assert.are.equal(2, #placed)
  end)
end)
