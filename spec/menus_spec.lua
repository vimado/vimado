local menus = require("vimado.menus")
local config = require("vimado.config")

describe("menus.desk", function()
  local items = menus.desk(config.tags)

  it("opens with the awesome wm section and its three actions", function()
    assert.are.equal("awesome wm", items[1].section)
    assert.are.equal("launcher", items[2].action)
    assert.are.equal("layout", items[3].action)
    assert.are.equal("restart", items[4].action)
    assert.are.same({ "mod", "ctl", "r" }, items[4].keys)
    assert.is_true(items[5].sep)
    assert.are.equal("workspaces", items[6].section)
  end)

  it("lists the named tags with mod+n", function()
    local tags = {}
    for _, it in ipairs(items) do
      if it.action == "tag" then tags[#tags + 1] = it end
    end
    assert.are.equal(7, #tags)
    assert.are.equal("dev", tags[1].label)
    assert.are.equal(1, tags[1].arg)
    assert.are.same({ "mod", "7" }, tags[7].keys)
  end)

  it("skips placeholder tags but keeps real indices", function()
    local got = menus.desk({ { name = "·" }, { name = "web" } })
    local tag
    for _, it in ipairs(got) do if it.action == "tag" then tag = it end end
    assert.are.equal("web", tag.label)
    assert.are.equal(2, tag.arg)
    assert.are.equal("2", tag.prefix)
  end)

  it("ends with a separator and the danger power row", function()
    assert.is_true(items[#items - 1].sep)
    assert.are.equal("power", items[#items].action)
    assert.is_true(items[#items].danger)
  end)
end)
