-- vimado/liner and vimado/modes/operate over spec/helpers/fakewm: the PR #234
-- review's lost-client, batched-keys, undo and manage cases.
local fakewm = require("spec.helpers.fakewm")

local W, liner, operate

local function cut_lines(ids, at, register)
  return operate.operate("cut", { ids = ids, lines = at, linewise = true }, register)
end

local function tagged(c)
  local out = {}
  for _, t in ipairs(c:tags()) do if t.activated then out[#out + 1] = t end end
  return out
end

before_each(function()
  W = fakewm.install()
  liner = require("vimado.liner")
  liner.wire()
  operate = require("vimado.modes.operate")
end)

after_each(function() W.uninstall() end)

describe("a cut client whose line goes", function()
  it("lands on a live line, never on none", function()
    local s = W.screen(2)
    local a = W.client(s, { 2 })
    local b = W.client(s, { 1 })
    s.tags[2]:view_only()
    cut_lines({ a.window }, { 2 }, "a")
    W.flush()
    assert.are.equal(1, #s.tags)
    assert.are.equal(1, #tagged(a))
    -- "add elsewhere: a leaves the register and shows again, on a line
    s.tags[1]:view_only()
    cut_lines({ b.window }, { 1 }, "a")
    W.flush()
    assert.is_false(a.hidden)
    assert.are.same({ s.tags[1] }, tagged(a))
  end)

  it("keeps a line when undo can't make one back (max_lines)", function()
    local s = W.screen(2)
    local a = W.client(s, { 2 })
    W.client(s, { 1 })
    s.tags[2]:view_only()
    local undo = cut_lines({ a.window }, { 2 })
    W.flush()
    W.config.max_lines = 1
    undo()
    W.flush()
    assert.are.equal(1, #s.tags)
    assert.are.equal(1, #tagged(a))
  end)
end)

describe("operators in one main-loop pass", function()
  it("delete the emptied line before the next key reads the lines", function()
    local s = W.screen(3)
    W.client(s, { 1 })
    local a = W.client(s, { 2 })
    W.client(s, { 3 })
    s.tags[2]:view_only()
    cut_lines({ a.window }, { 2 })
    -- no W.flush(): a batched dd reads the lines right away
    assert.are.equal(2, #s.tags)
  end)
end)

describe("undo", function()
  it("brings back only the lines its change deleted", function()
    local s = W.screen(2)
    local x = W.client(s, { 1 })
    local a = W.client(s, { 2 })
    W.client(s, { 2 })
    s.tags[2]:view_only()
    local undo = operate.operate("cut", { ids = { a.window }, lines = { 2 }, linewise = false })
    W.flush()
    W.close(x) -- line 1 empties: volatility takes it, not the change
    W.flush()
    assert.are.equal(1, #s.tags)
    undo()
    W.flush()
    assert.are.equal(1, #s.tags)
    assert.are.same({ s.tags[1] }, tagged(a))
  end)

  it("brings back the line it deleted, with its client", function()
    local s = W.screen(2)
    W.client(s, { 1 })
    local a = W.client(s, { 2 })
    s.tags[2]:view_only()
    local undo = cut_lines({ a.window }, { 2 })
    W.flush()
    undo()
    W.flush()
    assert.are.equal(2, #s.tags)
    assert.are.same({ s.tags[2] }, tagged(a))
    assert.is_false(a.hidden)
  end)
end)

describe("dd on an empty line", function()
  it("can be undone and repeated", function()
    local s = W.screen(2)
    W.client(s, { 1 })
    s.tags[2]:view_only()
    operate.last = nil
    local undo = cut_lines({}, { 2 })
    assert.are.equal(1, #s.tags)
    assert.is_function(undo)
    assert.are.equal("cut", operate.last and operate.last.op)
    undo()
    W.flush()
    assert.are.equal(2, #s.tags)
  end)
end)

describe("a new client on several viewed lines", function()
  it("collapses onto the cursor line, the other viewed line staying", function()
    local s = W.screen(2)
    rawset(s.tags[2], "selected", true) -- viewed alongside: empty
    local c = W.client(s, { 1, 2 })
    client.emit_signal("manage", c)
    W.flush()
    assert.are.equal(2, #s.tags)
    assert.are.same({ s.tags[1] }, c:tags())
  end)

  it("keeps tags a rule set, and a transient's", function()
    local s = W.screen(3)
    local ruled = W.client(s, { 2, 3 }) -- not the viewed set
    client.emit_signal("manage", ruled)
    assert.are.equal(2, #ruled:tags())
    rawset(s.tags[2], "selected", true)
    local parent = W.client(s, { 1 })
    local dialog = W.client(s, { 1, 2 }, { transient_for = parent })
    client.emit_signal("manage", dialog)
    assert.are.equal(2, #dialog:tags())
  end)
end)

describe("line titles", function()
  it("aren't rewritten when nothing changed (awesome keeps \"\" as nil)", function()
    local s = W.screen(2)
    liner.refresh(s)
    W.name_writes = 0
    liner.refresh(s)
    assert.are.equal(0, W.name_writes)
  end)
end)
