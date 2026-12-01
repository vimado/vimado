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
  it("skips rofi and non-app windows", function()
    assert.is_false(placement.eligible({ class = "Rofi", type = "normal" }))
    assert.is_false(placement.eligible({ class = "rofi" }))
    assert.is_false(placement.eligible({ class = "X", type = "dock" }))
    assert.is_false(placement.eligible({ class = "X", type = "splash" }))
  end)
  it("takes apps", function()
    assert.is_true(placement.eligible({ class = "XTerm", type = "normal" }))
    assert.is_true(placement.eligible({ class = "XTerm" }))
    assert.is_true(placement.eligible({ class = "X", type = "dialog" }))
  end)
end)

describe("placement.on_launcher", function()
  it("disarms when the launcher was cancelled", function()
    assert.are.equal("disarm", placement.on_launcher("exit", false))
  end)
  it("keeps a short window after a launch or with nothing to watch", function()
    assert.are.equal("window", placement.on_launcher("exit", true))
    assert.are.equal("window", placement.on_launcher("untracked"))
  end)
end)

describe("placement.parse_start", function()
  -- fields 3..22 after the command name: state ppid pgrp session tty tpgid flags
  -- minflt cminflt majflt cmajflt utime stime cutime cstime priority nice threads
  -- itrealvalue starttime
  local function stat(comm, ticks)
    return ("123 (%s) S 1 123 123 0 -1 4194304 10 0 0 0 1 1 0 0 20 0 1 0 %d 999 88"):format(comm, ticks)
  end
  it("reads the start time, in seconds", function()
    assert.are.equal(12.34, placement.parse_start(stat("xterm", 1234), 100))
  end)
  it("survives spaces and parens in the command name", function()
    assert.are.equal(5, placement.parse_start(stat("a (b) c", 500), 100))
  end)
  it("is nil for garbage", function()
    assert.is_nil(placement.parse_start("", 100))
    assert.is_nil(placement.parse_start(nil, 100))
    assert.is_nil(placement.parse_start("1 (x) S 1 2", 100))
  end)
end)

describe("placement.claims", function()
  local st = { tracked = true, t0 = 100, t1 = 103 }
  it("an untracked launch claims the first client, known start or not", function()
    assert.is_true(placement.claims({ tracked = false }, nil))
  end)
  it("claims a process born between arming and rofi's exit", function()
    assert.is_true(placement.claims(st, 102.9))
    assert.is_true(placement.claims(st, 100.5))
  end)
  it("claims one born just after rofi exited", function()
    assert.is_true(placement.claims(st, 103.4))
  end)
  it("not a process born after that: Escape, then another window", function()
    assert.is_false(placement.claims(st, 104.2))
  end)
  it("not one that was already running (a window that was just mapped)", function()
    assert.is_false(placement.claims(st, 90))
  end)
  it("nothing before rofi's exit is seen, nor without a start", function()
    assert.is_false(placement.claims({ tracked = true, t0 = 100 }, 101))
    assert.is_false(placement.claims(st, nil))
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
