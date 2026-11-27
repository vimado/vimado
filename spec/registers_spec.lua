local registers = require("vimado.registers")

local function cut(...) return { op = "cut", ids = { ... } } end
local function yank(...) return { op = "yank", ids = { ... } } end

describe("registers", function()
  it("keeps the last cut or yank in the unnamed register", function()
    local r = registers.new()
    assert.is_nil(r:get())
    r:store(yank(1, 2))
    assert.are.same({ 1, 2 }, r:get().ids)
    assert.are.equal("yank", r:get('"').op)
  end)

  it("stores a named register and the unnamed one; get is case-blind", function()
    local r = registers.new()
    r:store(cut(1), "a")
    assert.are.same({ 1 }, r:get("a").ids)
    assert.are.same({ 1 }, r:get("A").ids)
    assert.are.same({ 1 }, r:get().ids)
  end)

  it("appends with an uppercase name, a cut if either part was", function()
    local r = registers.new()
    r:store(yank(1), "a")
    r:store({ op = "cut", ids = { 2 }, linewise = true }, "A")
    local e = r:get("a")
    assert.are.same({ 1, 2 }, e.ids)
    assert.are.equal("cut", e.op)
    assert.is_true(e.linewise)
    assert.are.equal(e, r:get())
    r:store(yank(3), "B") -- appending to an empty register stores it
    assert.are.same({ 3 }, r:get("b").ids)
  end)

  it("copies the entry: changing the caller's list later changes nothing", function()
    local r, e = registers.new(), cut(1)
    r:store(e)
    e.ids[2] = 9
    assert.are.same({ 1 }, r:get().ids)
  end)

  it("returns the cut ids nothing holds any more, so they can be shown", function()
    local r = registers.new()
    assert.are.same({}, r:store(cut(3, 1)))
    assert.are.same({ 1, 3 }, r:store(yank(5)))
    r:store(cut(7), "a")
    assert.are.same({}, r:store(yank(8))) -- "a still holds 7
    assert.are.same({ 7 }, r:store(yank(9), "a"))
  end)

  it("forgets a closed client in every register", function()
    local r = registers.new()
    r:store(cut(1, 2), "a")
    r:forget(1)
    assert.are.same({ 2 }, r:get("a").ids)
    assert.are.same({ 2 }, r:get().ids)
  end)
end)
