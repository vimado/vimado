local placement = require("vimado.placement")

local function w(id, extra)
  local t = { id = id, class = "C" .. id }
  for k, v in pairs(extra or {}) do t[k] = v end
  return t
end

-- 5 lines: 1 = {10,11,12}, 2 = {}, 3 = {30}, 4 = {}, 5 = {}
local function doc()
  return { lines = {
    { words = { w(10), w(11), w(12) } }, { words = {} }, { words = { w(30) } },
    { words = {} }, { words = {} },
  } }
end

describe("placement.target", function()
  it("a goes after the cursor's word", function()
    assert.same({ line = 1, after = 11 }, placement.target(doc(), { line = 1, word = 11 }, "a"))
  end)
  it("a off the words takes the first place", function()
    assert.same({ line = 2 }, placement.target(doc(), { line = 2 }, "a"))
    assert.same({ line = 1 }, placement.target(doc(), { line = 1 }, "a"))
  end)
  it("A goes after the line's last word", function()
    assert.same({ line = 1, after = 12 }, placement.target(doc(), { line = 1, word = 10 }, "A"))
    assert.same({ line = 2 }, placement.target(doc(), { line = 2 }, "A"))
  end)
  it("I takes the first place", function()
    assert.same({ line = 1 }, placement.target(doc(), { line = 1, word = 12 }, "I"))
  end)
  it("skips hidden and sticky words", function()
    local d = doc()
    d.lines[1].words[3].hidden = true
    d.lines[1].words[2].sticky = true
    assert.same({ line = 1, after = 10 }, placement.target(d, { line = 1, word = 10 }, "A"))
  end)
  it("o / O reuse an empty neighbour line", function()
    assert.same({ line = 2 }, placement.target(doc(), { line = 1, word = 10 }, "o"))
    assert.same({ line = 4 }, placement.target(doc(), { line = 3, word = 30 }, "o"))
    assert.same({ line = 2 }, placement.target(doc(), { line = 3, word = 30 }, "O"))
  end)
  it("a line holding only hidden words is empty", function()
    local d = doc()
    d.lines[2].words = { w(20, { hidden = true }) }
    assert.same({ line = 2 }, placement.target(d, { line = 1, word = 10 }, "o"))
  end)
  it("o / O insert a line when the neighbour has words or is past the end (ADR 0015)", function()
    assert.same({ line = 6, insert = true }, placement.target(doc(), { line = 5 }, "o"))
    assert.same({ line = 1, insert = true }, placement.target(doc(), { line = 1, word = 10 }, "O"))
    local full = { lines = { { words = { w(1) } }, { words = { w(2) } } } }
    assert.same({ line = 2, insert = true }, placement.target(full, { line = 1, word = 1 }, "o"))
  end)
  it("rejects an unknown kind", function()
    assert.has_error(function() placement.target(doc(), { line = 1 }, "x") end)
  end)
end)

describe("placement.put (#282)", function()
  it("a puts after the cursor's word; a client from another line joins", function()
    assert.same({ line = 1, order = { 10, 11, 30, 12 } }, placement.put(doc(), { line = 1, word = 11 }, "a", 30))
  end)
  it("a moves a client of the line behind the cursor's word", function()
    assert.same({ line = 1, order = { 11, 10, 12 } }, placement.put(doc(), { line = 1, word = 11 }, "a", 10))
  end)
  it("a after itself changes nothing", function()
    assert.same({ line = 1 }, placement.put(doc(), { line = 1, word = 11 }, "a", 11))
  end)
  it("A puts at the line's end, I at its start", function()
    assert.same({ line = 1, order = { 11, 12, 10 } }, placement.put(doc(), { line = 1, word = 11 }, "A", 10))
    assert.same({ line = 1, order = { 12, 10, 11 } }, placement.put(doc(), { line = 1, word = 11 }, "I", 12))
  end)
  it("A when it is already last changes nothing", function()
    assert.same({ line = 1 }, placement.put(doc(), { line = 1, word = 10 }, "A", 12))
  end)
  it("an empty line takes it alone", function()
    assert.same({ line = 2, order = { 30 } }, placement.put(doc(), { line = 2 }, "a", 30))
  end)
  it("o / O reuse an empty neighbour, else make a line", function()
    assert.same({ line = 2, order = { 11 } }, placement.put(doc(), { line = 1, word = 11 }, "o", 11))
    assert.same({ line = 1, insert = true }, placement.put(doc(), { line = 1, word = 11 }, "O", 11))
  end)
end)

describe("placement.swaps", function()
  it("moves the new client back to follow `after`", function()
    -- appended last: 10 11 12 99 -> 10 11 99 12
    assert.same({ 12 }, placement.swaps({ 10, 11, 12, 99 }, 99, 11))
    -- 10 99 11 12 after 12 -> forward past 11 and 12
    assert.same({ 11, 12 }, placement.swaps({ 10, 99, 11, 12 }, 99, 12))
  end)
  it("takes the first place without `after`", function()
    assert.same({ 12, 11, 10 }, placement.swaps({ 10, 11, 12, 99 }, 99))
  end)
  it("does nothing when already there", function()
    assert.same({}, placement.swaps({ 10, 11, 99, 12 }, 99, 11))
    assert.same({}, placement.swaps({ 99 }, 99))
  end)
  it("does nothing when `after` is gone or the client missing", function()
    assert.same({}, placement.swaps({ 10, 99 }, 99, 7))
    assert.same({}, placement.swaps({ 10 }, 99, 10))
  end)
  it("applying the swaps lands the client after `after`", function()
    local order = { 10, 11, 12, 13, 99 }
    for _, other in ipairs(placement.swaps(order, 99, 11)) do
      local a, b
      for i, v in ipairs(order) do
        if v == 99 then a = i elseif v == other then b = i end
      end
      order[a], order[b] = order[b], order[a]
    end
    assert.same({ 10, 11, 99, 12, 13 }, order)
  end)
end)

describe("placement.eligible", function()
  it("skips rofi, a launcher_cmd's own window", function()
    assert.is_false(placement.eligible({ class = "Rofi", type = "normal" }))
    assert.is_false(placement.eligible({ class = "rofi" }))
    assert.is_true(placement.eligible({ class = "XTerm" }))
  end)
  it("skips non-app windows", function()
    assert.is_false(placement.eligible({ type = "dock" }))
    assert.is_false(placement.eligible({ type = "splash" }))
  end)
  it("takes apps", function()
    assert.is_true(placement.eligible({ type = "normal" }))
    assert.is_true(placement.eligible({}))
    assert.is_true(placement.eligible({ type = "dialog" }))
  end)
end)

describe("placement.parse_ppid", function()
  it("reads the parent pid", function()
    assert.are.equal(77, placement.parse_ppid("123 (xterm) S 77 123 123 0 -1 4194304"))
  end)
  it("survives spaces and parens in the command name", function()
    assert.are.equal(5, placement.parse_ppid("9 (a (b) c) R 5 9 9"))
  end)
  it("is nil for garbage", function()
    assert.is_nil(placement.parse_ppid(""))
    assert.is_nil(placement.parse_ppid(nil))
    assert.is_nil(placement.parse_ppid("1 (x)"))
  end)
end)

describe("placement.claims (#248: vimado spawns the app, so it knows the pid)", function()
  local st = { pid = 500, snid = "awesome/x/500-1" }
  it("claims the spawned process's window", function()
    assert.is_true(placement.claims(st, { pid = 500 }))
  end)
  it("claims a child's window (an app that forks or re-execs)", function()
    assert.is_true(placement.claims(st, { pid = 510, ancestors = { 505, 500, 1 } }))
  end)
  it("claims by startup id when the pid tells nothing", function()
    assert.is_true(placement.claims(st, { startup_id = "awesome/x/500-1" }))
  end)
  it("not an unrelated window, nor one without a pid", function()
    assert.is_false(placement.claims(st, { pid = 600, ancestors = { 1 } }))
    assert.is_false(placement.claims(st, {}))
  end)
  it("an untracked launch (launcher_cmd) claims the first app window", function()
    assert.is_true(placement.claims({}, { pid = 600 }))
    assert.is_true(placement.claims({}, {}))
  end)
  it("but not the launcher_cmd's own process", function()
    assert.is_false(placement.claims({ launcher = 700 }, { pid = 700 }))
    assert.is_true(placement.claims({ launcher = 700 }, { pid = 701, ancestors = { 700 } }))
  end)
end)

describe("placement.insert_at", function()
  it("follows the anchor line when lines came or went", function()
    assert.are.equal(3, placement.insert_at(3, 1, 2, 4))  -- nothing moved
    assert.are.equal(2, placement.insert_at(3, 1, 1, 3))  -- a line above went
    assert.are.equal(4, placement.insert_at(2, 0, 4, 5))  -- O: two lines came above
  end)
  it("falls back to the launch index, clamped, when the anchor went", function()
    assert.are.equal(3, placement.insert_at(3, 1, nil, 4))
    assert.are.equal(2, placement.insert_at(5, 1, nil, 1))
  end)
end)

describe("placement.exited (#264: apps that hand off to a running instance)", function()
  local st = { pid = 500, snid = "awesome/x/500-1" }
  it("a tracked app that exits 0 handed off", function()
    assert.are.equal("handoff", placement.exited(st, "exit", 0))
  end)
  it("a failure or a signal changes nothing", function()
    assert.is_nil(placement.exited(st, "exit", 1))
    assert.is_nil(placement.exited(st, "signal", 15))
  end)
  it("a launcher_cmd that exits 0 picked: the window starts now", function()
    assert.are.equal("start", placement.exited({ launcher = 700 }, "exit", 0))
  end)
  it("a launcher_cmd that quits otherwise picked nothing", function()
    assert.are.equal("cancel", placement.exited({ launcher = 700 }, "exit", 1))
    assert.are.equal("cancel", placement.exited({ launcher = 700 }, "signal", 9))
  end)
  it("without a pid there's nothing to tell", function()
    assert.is_nil(placement.exited({}, "exit", 0))
  end)
end)

describe("placement.claims after a hand-off", function()
  it("claims the first window, whoever owns it", function()
    local st = { pid = 500, snid = "awesome/x/500-1", handoff = true }
    assert.is_true(placement.claims(st, { pid = 42, ancestors = { 1 } }))
    assert.is_true(placement.claims(st, {}))
  end)
  it("but not before it", function()
    assert.is_false(placement.claims({ pid = 500 }, { pid = 42, ancestors = { 1 } }))
  end)
end)

describe("placement.anchor (#737)", function()
  it("keeps a cursor on a word", function()
    local cur = { line = 1, word = 11 }
    assert.equal(cur, placement.anchor(doc(), cur))
  end)
  it("off the words takes the line's last focused word", function()
    local d = doc()
    d.lines[1].last = 12
    assert.same({ line = 1, word = 12 }, placement.anchor(d, { line = 1 }))
  end)
  it("not when that word is hidden or gone", function()
    local d = doc()
    d.lines[1].last = 12
    d.lines[1].words[3].hidden = true
    assert.same({ line = 1 }, placement.anchor(d, { line = 1 }))
    d.lines[3].last = 99
    assert.same({ line = 3 }, placement.anchor(d, { line = 3 }))
  end)
  it("then a lands after it", function()
    local d = doc()
    d.lines[1].last = 10
    local plan = placement.put(d, placement.anchor(d, { line = 1 }), "a", 77)
    assert.same({ line = 1, order = { 10, 77, 11, 12 } }, plan)
  end)
end)
