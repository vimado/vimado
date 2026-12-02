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

describe("a restart's lines (#235 review)", function()
  local dir, getenv
  local function own_pid()
    local f = assert(io.open("/proc/self/stat"))
    local pid = tonumber(f:read("l"):match("^(%d+)"))
    f:close()
    return pid
  end

  -- liner was wired by before_each with no state: load a fresh one over it
  local function restart_with(screens, pid)
    dir = os.tmpname()
    os.remove(dir)
    assert(os.execute("mkdir -p " .. dir .. "/vimado"))
    getenv = os.getenv
    os.getenv = function(k)
      if k == "XDG_RUNTIME_DIR" then return dir end
      if k == "DISPLAY" then return ":99" end
      return getenv(k)
    end
    local docstate = require("vimado.docstate")
    local f = assert(io.open(docstate.path(dir, ":99"), "w"))
    f:write(docstate.encode(screens, pid or own_pid()))
    f:close()
    package.loaded["vimado.liner"] = nil
    package.loaded["vimado.layouts"].list = { { name = "tile" }, { name = "fairv" }, { name = "floating" } }
    liner = require("vimado.liner")
    liner.wire()
  end

  after_each(function()
    if getenv then os.getenv = getenv; getenv = nil end
    if dir then os.execute("rm -rf " .. dir); dir = nil end
  end)

  local state = { [1] = { selected = 2, viewed = { 2 }, lines = {
    { windows = {} }, { name = "web", layout = "fairv", windows = {} } } } }

  local function empty_screen()
    local s = W.screen(1)
    table.remove(s.tags)
    return s
  end

  it("comes back with layouts by awesome's name (fairv)", function()
    restart_with(state)
    local s = empty_screen()
    liner.setup(s)
    assert.are.equal(2, #s.tags)
    assert.are.equal("fairv", s.tags[2].layout and s.tags[2].layout.name)
    assert.are.equal("web", s.tags[2].vimado_name)
    assert.is_true(s.tags[2].selected)
  end)

  it("is used once: a screen set up later starts on one line", function()
    restart_with(state)
    liner.setup(empty_screen())
    local again = empty_screen() -- RandR replaced screen 1
    liner.setup(again)
    assert.are.equal(1, #again.tags)
  end)

  it("isn't replayed into another awesome on the display", function()
    restart_with(state, own_pid() + 1)
    local s = empty_screen()
    liner.setup(s)
    assert.are.equal(1, #s.tags)
  end)
end)

describe("a pinned line (t v, #219)", function()
  it("stays when its last client leaves; unpinned, it goes", function()
    local s = W.screen(2)
    W.client(s, { 1 })
    local a = W.client(s, { 2 })
    assert.is_true(liner.pin(s.tags[2]))
    W.close(a)
    W.flush()
    assert.are.equal(2, #s.tags)
    assert.is_false(liner.pin(s.tags[2]))
    W.flush()
    assert.are.equal(1, #s.tags)
  end)

  it("goes with dd all the same", function()
    local s = W.screen(2)
    W.client(s, { 1 })
    local a = W.client(s, { 2 })
    liner.pin(s.tags[2])
    s.tags[2]:view_only()
    cut_lines({ a.window }, { 2 })
    assert.are.equal(1, #s.tags)
  end)
end)

describe("a pinned line cut with dd (#219 review)", function()
  it("comes back pinned on u", function()
    local s = W.screen(2)
    W.client(s, { 1 })
    local a = W.client(s, { 2 })
    liner.pin(s.tags[2])
    s.tags[2]:view_only()
    local undo = cut_lines({ a.window }, { 2 })
    assert.are.equal(1, #s.tags)
    undo()
    W.flush()
    assert.are.equal(2, #s.tags)
    assert.is_true(s.tags[2].vimado_pinned)
  end)

  it("comes back pinned on p", function()
    local s = W.screen(2)
    W.client(s, { 1 })
    W.client(s, { 2 })
    liner.pin(s.tags[2])
    s.tags[2]:view_only()
    operate.operate("cut", { line = true })
    W.flush()
    assert.are.equal(1, #s.tags)
    operate.operate("put", { where = "after" })
    W.flush()
    assert.are.equal(2, #s.tags)
    assert.is_true(s.tags[2].vimado_pinned)
  end)
end)

describe("liner.move (t i, #219)", function()
  it("reorders the line and signals where it went", function()
    local s = W.screen(3)
    local t1, t2, t3 = s.tags[1], s.tags[2], s.tags[3]
    local got
    awesome.connect_signal("vimado::line_moved", function(sc, from, to) got = { sc, from, to } end)
    assert.is_function(liner.move(t1, 9)) -- clamped to the last line
    assert.are.same({ t2, t3, t1 }, s.tags)
    assert.are.same({ s, 1, 3 }, got)
    assert.is_nil(liner.move(t1, 3))
  end)

  it("undoes back next to its old neighbours after a line above went (review)", function()
    local s = W.screen(4)
    W.client(s, { 1 })
    local gone = W.client(s, { 2 })
    for i = 3, 4 do W.client(s, { i }) end
    local t1, t2, t3, t4 = s.tags[1], s.tags[2], s.tags[3], s.tags[4]
    local undo = liner.move(t3, 1) -- t3 t1 t2 t4
    W.close(gone) -- volatility deletes t2: t3 t1 t4
    W.flush()
    assert.are.same({ t3, t1, t4 }, s.tags)
    undo() -- back after t1 (its old line above went: before t4)
    assert.are.same({ t1, t3, t4 }, s.tags)
  end)

  it("undoes after a line was inserted above", function()
    local s = W.screen(3)
    local t1, t2, t3 = s.tags[1], s.tags[2], s.tags[3]
    local undo = liner.move(t3, 1) -- t3 t1 t2
    local n = liner.insert(s, 1) -- n t3 t1 t2
    undo()
    assert.are.same({ n, t1, t2, t3 }, s.tags)
  end)
end)

describe("explode (t e, #219)", function()
  local function explode(by) return operate.operate("explode", { by = by }) end

  local function setup()
    local s = W.screen(2)
    W.client(s, { 1 })
    local a = W.client(s, { 2 }, { class = "kitty", name = "vim" })
    local b = W.client(s, { 2 }, { class = "firefox", name = "docs" })
    local c = W.client(s, { 2 }, { class = "kitty", name = "vim" })
    s.tags[2]:view_only()
    return s, a, b, c
  end

  it("by class: one line per class below, in order", function()
    local s, a, b, c = setup()
    explode("class")
    W.flush()
    assert.are.equal(3, #s.tags)
    assert.are.same({ s.tags[2] }, tagged(a))
    assert.are.same({ s.tags[2] }, tagged(c))
    assert.are.same({ s.tags[3] }, tagged(b))
  end)

  it("by name", function()
    local s, a, b, c = setup()
    c.name = "btop"
    explode("name")
    W.flush()
    assert.are.equal(4, #s.tags)
    assert.are.same({ s.tags[2] }, tagged(a))
    assert.are.same({ s.tags[3] }, tagged(b))
    assert.are.same({ s.tags[4] }, tagged(c))
  end)

  it("one line per client, undone with u", function()
    local s, a, b, c = setup()
    local undo = explode("client")
    W.flush()
    assert.are.equal(4, #s.tags)
    assert.are.same({ s.tags[4] }, tagged(c))
    undo()
    W.flush()
    assert.are.equal(2, #s.tags)
    for _, x in ipairs({ a, b, c }) do assert.are.same({ s.tags[2] }, tagged(x)) end
  end)

  it("at the line cap changes nothing: no undo, no `.` (review)", function()
    local s = setup()
    W.config.max_lines = #s.tags
    operate.last = nil
    assert.is_nil(explode("class"))
    assert.is_nil(operate.last)
    assert.are.equal(2, #s.tags)
  end)

  it("changes nothing on a line of one group", function()
    local s = W.screen(1)
    W.client(s, { 1 }, { class = "kitty" })
    assert.is_nil(explode("class"))
    assert.are.equal(1, #s.tags)
  end)
end)
