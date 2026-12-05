-- vimado/macros.lua (#281): the macro store, the replay player and its caps,
-- persistence, and a recorded macro replayed through vimado/modal's normal mode
local macros = require("vimado.macros")
local modal = require("vimado.modal")
local normal = require("vimado.modes.normal")

local function drain(p)
  local out = {}
  while true do
    local k, err = macros.next(p)
    if not k then return out, err end
    out[#out + 1] = k
  end
end

describe("macros store (#281)", function()
  it("takes a-z to record, A-Z to append, nothing else", function()
    assert.are.same({ reg = "a", append = false, keys = {} }, macros.record("a"))
    assert.are.same({ reg = "a", append = true, keys = {} }, macros.record("A"))
    for _, bad in ipairs({ "1", "@", "ab", "", "é" }) do assert.is_nil(macros.record(bad), bad) end
  end)

  it("stores a recording without changing the old store", function()
    local s0 = macros.new()
    local r = macros.record("a")
    macros.push(r, "j"); macros.push(r, "Control+w")
    local s1 = macros.finish(s0, r)
    assert.are.same({ "j", "Control+w" }, macros.get(s1, "a"))
    assert.is_nil(macros.get(s0, "a"))
  end)

  it("appends with an uppercase letter and replaces with a lowercase one", function()
    local r = macros.record("a"); macros.push(r, "j")
    local s = macros.finish(macros.new(), r)
    r = macros.record("A"); macros.push(r, "k")
    s = macros.finish(s, r)
    assert.are.same({ "j", "k" }, macros.get(s, "a"))
    r = macros.record("a"); macros.push(r, "x")
    assert.are.same({ "x" }, macros.get(macros.finish(s, r), "a"))
  end)

  it("clears a register with an empty recording, as vim does", function()
    local r = macros.record("a"); macros.push(r, "j")
    local s = macros.finish(macros.new(), r)
    assert.is_nil(macros.get(macros.finish(s, macros.record("a")), "a"))
  end)

  it("resolves @@ to the last replayed register", function()
    local s = macros.new()
    assert.is_nil(macros.resolve(s, "@"))
    assert.are.equal("b", macros.resolve(s, "B"))
    s = macros.played(s, "b")
    assert.are.equal("b", macros.resolve(s, "@"))
    assert.is_nil(macros.resolve(s, "1"))
  end)

  it("names the chip as vim does", function()
    assert.are.equal("rec @a", macros.chip(macros.record("A")))
    assert.is_nil(macros.chip(nil))
  end)
end)

describe("macros player (#281)", function()
  it("feeds the keys count times", function()
    local p = macros.player({ "j", "x" }, 3)
    assert.are.same({ "j", "x", "j", "x", "j", "x" }, (drain(p)))
    assert.are.equal(6, macros.step(p))
  end)

  it("runs a nested macro next, then the rest of the outer one", function()
    local p = macros.player({ "a", "@", "b", "z" })
    assert.are.equal("a", macros.next(p))
    assert.are.equal("@", macros.next(p))
    assert.are.equal("b", macros.next(p))
    assert.is_true(macros.splice(p, { "1", "2" }, 2))
    assert.are.same({ "1", "2", "1", "2", "z" }, (drain(p)))
  end)

  it("caps the nesting depth", function()
    local p = macros.player({ "x" })
    for _ = 2, macros.MAX_DEPTH do assert.is_true(macros.splice(p, { "x" })) end
    local ok, err = macros.splice(p, { "x" })
    assert.is_nil(ok)
    assert.matches("recursion", err)
  end)

  it("caps the keys one replay feeds", function()
    local keys, err = drain(macros.player({ "j" }, modal.MAX_COUNT * 3))
    assert.are.equal(macros.MAX_KEYS, #keys)
    assert.matches(tostring(macros.MAX_KEYS), err)
  end)
end)

describe("macros persistence (#281)", function()
  it("keeps the store in the runtime dir, per display", function()
    assert.are.equal("/run/user/1/vimado/macros-1.json", macros.path("/run/user/1", ":1"))
    assert.are.equal("/run/user/1/vimado/macros-0.0.json", macros.path("/run/user/1", "host:0.0"))
    assert.is_nil(macros.path(nil, ":1"))
    assert.is_nil(macros.path("", ":1"))
  end)

  it("round-trips through JSON for the same awesome", function()
    local r = macros.record("q"); macros.push(r, "j"); macros.push(r, "Control+w")
    local s = macros.played(macros.finish(macros.new(), r), "q")
    local back = assert(macros.decode(macros.encode(s, 42), 42))
    assert.are.same({ "j", "Control+w" }, macros.get(back, "q"))
    assert.are.equal("q", back.last)
  end)

  it("refuses another awesome's file, another version or junk", function()
    local text = macros.encode(macros.new(), 42)
    assert.is_nil((macros.decode(text, 43)))
    assert.is_nil((macros.decode(text, nil)))
    assert.is_nil((macros.decode('{"version":99,"pid":42}', 42)))
    assert.is_nil((macros.decode("nope", 42)))
  end)

  it("drops bad registers and keys", function()
    local s = assert(macros.decode(
      '{"version":1,"pid":1,"last":"z","macros":{"a":["j",3,"k"],"B":["x"],"c":"x","d":[]}}', 1))
    assert.are.same({ a = { "j", "k" } }, s.macros)
    assert.is_nil(s.last)
  end)
end)

describe("a macro replayed through normal mode (#281)", function()
  local calls, cmd, fails

  -- feed keynames as vimado/modes.lua's replay does: a press each, actions run,
  -- the replay stopping at the first key nothing takes or that fails
  local function replay(keys, count)
    local kt = normal.keytable(cmd)
    local st = modal.start(kt, { name = "normal" })
    local p = macros.player(keys, count)
    while true do
      local name = macros.next(p)
      if not name then return true end
      if not st.active then st = modal.start(kt, { name = "normal" }) end
      local mods, key = modal.split(name)
      local actions
      st, actions = modal.feed(st, mods, key, "press")
      if st.miss then return false, macros.step(p), name end
      for _, a in ipairs(actions) do
        if a.kind == "run" then
          local ret = a.fn(a.ctx)
          if ret == modal.FAIL then return false, macros.step(p), name end
          st = modal.record(st, ret)
        end
      end
    end
  end

  before_each(function()
    calls, fails = {}, {}
    cmd = setmetatable({}, { __index = function(_, name)
      return function(...)
        calls[#calls + 1] = { name, ... }
        if fails[name] then return modal.FAIL end
      end
    end })
  end)

  it("runs the recorded keys, counts and sub-states included", function()
    assert.is_true(replay({ "3", "j", "Control+w", "l", "m", "a" }, 2))
    local names = {}
    for _, c in ipairs(calls) do names[#names + 1] = c[1] .. ":" .. tostring(c[2]) end
    assert.are.same({ "motion:j", "focus:right", "mark_set:a", "motion:j", "focus:right", "mark_set:a" }, names)
    assert.are.equal(3, calls[1][3])
  end)

  it("stops at the first motion that can't move", function()
    fails.motion = true
    local ok, step, key = replay({ "x", "j", "x" })
    assert.is_false(ok)
    assert.are.same({ 2, "j" }, { step, key })
    assert.are.equal(2, #calls) -- x then j; the second x never ran
  end)

  it("stops at a key nothing binds", function()
    local ok, step, key = replay({ "j", "F12", "k" })
    assert.is_false(ok)
    assert.are.same({ 2, "F12" }, { step, key })
  end)

  it("binds q{a-z} / q{A-Z} to record and @{a-z} / @@ to replay, with counts", function()
    replay({ "q", "a", "q", "B", "@", "c", "4", "@", "@" })
    assert.are.same({
      { "macro_record", "a" }, { "macro_record", "B" }, { "macro_play", "c" }, { "macro_play", "@", 4 },
    }, calls)
  end)
end)
