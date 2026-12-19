local registers = require("vimado.registers")

local function cut(...) return { op = "cut", ids = { ... } } end
local function yank(...) return { op = "yank", ids = { ... } } end

describe("registers", function()
  it("keeps the last cut or yank in the unnamed register", function()
    local r = registers.new()
    assert.is_nil(r:get())
    r:store(yank(1, 2))
    assert.are.same({ 1, 2 }, r:get().ids)
    assert.are.same({}, r:get('"').cut)
  end)

  it("stores a named register and the unnamed one; get is case-blind", function()
    local r = registers.new()
    r:store(cut(1), "a")
    assert.are.same({ 1 }, r:get("a").ids)
    assert.are.same({ 1 }, r:get("A").ids)
    assert.are.same({ 1 }, r:get().ids)
  end)

  it("appends with an uppercase name, each id keeping how it was taken", function()
    local r = registers.new()
    r:store(yank(1), "a")
    r:store({ op = "cut", ids = { 2 }, linewise = true }, "A")
    local e = r:get("a")
    assert.are.same({ 1, 2 }, e.ids)
    assert.are.same({ [2] = true }, e.cut)
    assert.is_true(e.linewise)
    r:store(yank(4), "A") -- a copy appended onto a cut stays a copy
    assert.are.same({ [2] = true }, r:get("a").cut)
    assert.are.equal(r:get("a"), r:get())
    r:store(yank(3), "B") -- appending to an empty register stores it
    assert.are.same({ 3 }, r:get("b").ids)
  end)

  it("copies the entry: changing the caller's list later changes nothing", function()
    local r, e = registers.new(), cut(1)
    r:store(e)
    e.ids[2] = 9
    assert.are.same({ 1 }, r:get().ids)
  end)

  it("shifts unnamed cuts through \"1 .. \"9; yanks go to \"0", function()
    local r = registers.new()
    r:store(cut(1)); r:store(cut(2)); r:store(yank(5))
    assert.are.same({ 2 }, r:get("1").ids)
    assert.are.same({ 1 }, r:get("2").ids)
    assert.are.same({ 5 }, r:get("0").ids)
    assert.are.same({ 5 }, r:get().ids)
    r:store(cut(3), "a") -- a named cut leaves the numbered ones
    assert.are.same({ 2 }, r:get("1").ids)
  end)

  it("returns the cut ids nothing holds any more, so they can be shown", function()
    local r = registers.new()
    for i = 1, 9 do assert.are.same({}, r:store(cut(i))) end
    assert.are.same({ 1 }, r:store(cut(10))) -- pushed off "9
    assert.are.same({}, r:store(yank(11))) -- "1 .. "9 still hold the rest
    r:store(cut(20), "a")
    assert.are.same({ 20 }, r:store(yank(12), "a")) -- only "a held it
  end)

  it("tells whether a register holds an id as a cut", function()
    local r = registers.new()
    r:store(cut(1), "a")
    r:store(yank(2), "b")
    assert.is_true(r:holds(1))
    assert.is_false(r:holds(2))
    r:store(yank(3), "a")
    assert.is_false(r:holds(1))
  end)

  it("forgets a closed client in every register", function()
    local r = registers.new()
    r:store(cut(1, 2), "a")
    r:forget(1)
    assert.is_false(r:holds(1))
    assert.are.same({ 2 }, r:get("a").ids)
    assert.are.same({ 2 }, r:get().ids)
  end)
  it("keeps a linewise entry's lines; append concatenates them (#222)", function()
    local r = registers.new()
    r:store({ op = "cut", ids = { 1, 2 }, linewise = true,
              lines = { { ids = { 1 }, name = "web" }, { ids = { 2 }, ink = "blue" } } }, "a")
    assert.are.same({ { ids = { 1 }, name = "web" }, { ids = { 2 }, ink = "blue" } }, r:get("a").lines) -- ink: #229
    r:store({ op = "yank", ids = { 3 }, linewise = true, lines = { { ids = { 3 } } } }, "A")
    assert.are.same({ { 1 }, { 2 }, { 3 } }, { r:get("a").lines[1].ids, r:get("a").lines[2].ids, r:get("a").lines[3].ids })
  end)

  it("a charwise entry has no lines; forget drops an id from the lines", function()
    local r = registers.new()
    r:store(cut(1))
    assert.is_nil(r:get().lines)
    r:store({ op = "cut", ids = { 1, 2 }, linewise = true, lines = { { ids = { 1, 2 } } } })
    r:forget(1)
    assert.are.same({ 2 }, r:get().lines[1].ids)
  end)

  it("keeps the query's text: yanks in \"0, cuts in \"-, never orphaning a client (#251)", function()
    local r = registers.new()
    r:store({ op = "cut", ids = { 7 } })
    assert.are.same({}, r:store({ op = "yank", text = "foo" }))
    assert.are.equal("foo", r:get().text)
    assert.are.equal("foo", r:get("0").text)
    assert.are.same({}, r:get().ids)
    assert.are.same({}, r:store({ op = "cut", text = "bar" }, "-"))
    assert.are.equal("bar", r:get().text)
    assert.are.equal("bar", r:get("-").text)
    assert.is_true(r:holds(7))
    assert.is_nil(r:get("1").text)
  end)

  it("lists the registers that hold clients in :registers order (#596)", function()
    local r = registers.new()
    r:store({ op = "yank", text = "words" }, "a")
    r:store(cut(1), "b")
    r:store(yank(2))
    r:store(cut(3))
    local names = {}
    for _, x in ipairs(r:list()) do names[#names + 1] = x.name end
    assert.are.same({ '"', "0", "1", "b" }, names) -- "a holds text, not clients
    r:forget(1)
    names = {}
    for _, x in ipairs(r:list()) do names[#names + 1] = x.name end
    assert.are.same({ '"', "0", "1" }, names)
  end)
end)
