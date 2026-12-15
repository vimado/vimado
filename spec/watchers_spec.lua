local utf8 = require("vimado.luacompat").utf8
local watchers = require("vimado.widgets.watchers")

describe("widgets.watchers", function()
  before_each(watchers._reset)

  it("lists cells oldest first with their spec", function()
    watchers.add{ name = "cpu", bar = "sidebar", command = "cat /proc/stat", interval = 2 }
    watchers.add{ name = "net", bar = "sidebar", command = { "/opt/vimado/bin/net-rate.sh" }, interval = 2 }
    local l = watchers.list()
    assert.are.same({ "cpu", "net" }, { l[1].name, l[2].name })
    assert.are.same({ "/opt/vimado/bin/net-rate.sh" }, l[2].command)
    assert.are.equal(0, l[1].runs)
    assert.is_nil(l[1].output)
    assert.is_nil(l[1].seq)
  end)

  it("records the last run: output, time, error", function()
    local h = watchers.add{ name = "mem", bar = "sidebar", command = "free -m", interval = 3 }
    h:report("Mem: 1 2\n", "", "exit", 0, 100)
    local r = watchers.list()[1]
    assert.are.same({ 1, 100, "Mem: 1 2\n" }, { r.runs, r.last_at, r.output })
    assert.is_nil(r.error)
    h:report("", "", "exit", 127, 103)
    r = watchers.list()[1]
    assert.are.same({ 2, "exit 127" }, { r.runs, r.error })
    h:report("", "boom\n", "exit", 1, 105)
    assert.are.equal("boom\n", watchers.list()[1].error)
    h:report("", nil, "signal", 9, 107)
    assert.are.equal("signal 9", watchers.list()[1].error)
    h:report("ok", nil, "exit", 0, 109)
    assert.is_nil(watchers.list()[1].error)
  end)

  it("truncates stored text", function()
    local h = watchers.add{ name = "x", bar = "sidebar" }
    h:report(("a"):rep(5000), ("b"):rep(5000), "exit", 1)
    local r = watchers.list()[1]
    assert.are.equal(watchers.MAX_TEXT, #r.output)
    assert.are.equal(watchers.MAX_TEXT, #r.error)
  end)

  it("never cuts inside a UTF-8 character", function()
    local h = watchers.add{ name = "player", bar = "sidebar" }
    h:report("a" .. ("名"):rep(1000))  -- 1 + 3000 bytes: byte 1024 is mid-character
    local out = watchers.list()[1].output
    assert.is_truthy(utf8.len(out))
    assert.are.equal(1 + 3 * 341, #out)
  end)

  it("hands out copies", function()
    watchers.add{ name = "x", bar = "sidebar" }
    watchers.list()[1].runs = 99
    assert.are.equal(0, watchers.list()[1].runs)
  end)

  it("forgets removed cells, which then ignore reports", function()
    local a = watchers.add{ name = "a", bar = "sidebar" }
    local b = watchers.add{ name = "b", bar = "sidebar" }
    b:set("screen", 2)
    a:remove()
    a:report("late")
    a:set("screen", 1)
    local l = watchers.list()
    assert.are.equal(1, #l)
    assert.are.same({ "b", 2 }, { l[1].name, l[1].screen })
  end)
end)
