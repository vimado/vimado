local utf8 = require("vimado.luacompat").utf8
local notifyring = require("vimado.mcp.notifyring")

local function shown() return true end
local function ids(list)
  local out = {}
  for _, e in ipairs(list) do out[#out + 1] = e.id end
  return out
end

describe("mcp notification ring", function()
  it("lists the newest first and keeps only the last size", function()
    local r = notifyring.new(3)
    for i = 1, 5 do r:record{ id = i, title = "n" .. i } end
    assert.are.same({ 5, 4, 3 }, ids(r:list({}, shown)))
    assert.are.same({ 5, 4 }, ids(r:list({ limit = 2 }, shown)))
  end)

  it("moves a replaced id to the newest slot and counts the update", function()
    local r = notifyring.new(5)
    r:record{ id = 1, title = "a" }
    r:record{ id = 2, title = "b" }
    r:record{ id = 1, title = "a, again" }
    local got = r:list({}, shown)
    assert.are.same({ 1, 2 }, ids(got))
    assert.are.same({ "a, again", 1 }, { got[1].title, got[1].updates })
    assert.are.equal(0, got[2].updates)
  end)

  it("names the close reason and leaves closed ones out of active", function()
    local r = notifyring.new(5)
    r:record{ id = 1 }
    r:record{ id = 2 }
    r:record{ id = 3 }
    r:closed(1, 1)
    r:closed(2, 2)
    r:closed(99, 1)  -- evicted or never seen: ignored
    local got = r:list({}, shown)
    assert.are.same({ "dismissed_by_user", "expired" }, { got[2].closed, got[3].closed })
    assert.are.same({ 3 }, ids(r:list({ active = true }, shown)))
  end)

  it("asks naughty whether an open one is still shown", function()
    local r = notifyring.new(5)
    r:record{ id = 1 }
    r:record{ id = 2 }
    local got = r:list({}, function(id) return id == 2 end)
    assert.are.same({ true, false }, { got[1].active, got[2].active })
  end)

  it("clips other programs' strings", function()
    local r = notifyring.new(2)
    r:record{ id = 1, app = "\255app", title = ("t"):rep(500), text = ("x"):rep(5000) }
    local e = r:list({}, shown)[1]
    assert.are.equal("?app", e.app)
    assert.is_true(utf8.len(e.title) <= notifyring.MAX_TITLE + 1)
    assert.is_true(utf8.len(e.text) <= notifyring.MAX_TEXT + 1)
  end)

  it("hands out copies", function()
    local r = notifyring.new(2)
    r:record{ id = 1, title = "a" }
    r:list({}, shown)[1].title = "changed"
    assert.are.equal("a", r:list({}, shown)[1].title)
  end)
end)
