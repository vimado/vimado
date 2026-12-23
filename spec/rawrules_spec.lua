local rawrules = require("vimado.rawrules")
local guard = require("vimado.guard")

describe("rawrules.check", function()
  it("accepts the awful shapes", function()
    assert.is_nil(rawrules.check({}))
    assert.is_nil(rawrules.check({
      { rule = { class = "x" }, except_any = { name = { "a" } },
        properties = { floating = true, placement = function() end }, callback = function() end },
      { rule_any = { class = { "a", "b" } }, except = {} },
    }))
  end)
  it("refuses a wrong shape", function()
    assert.matches("must be a table", rawrules.check("x"))
    assert.matches("list of rules", rawrules.check({ a = {} }))
    assert.matches("must be a table", rawrules.check({ "x" }))
    assert.matches("unknown field 'id'", rawrules.check({ { id = "x" } }))
    assert.matches("rule must be a table", rawrules.check({ { rule = "x" } }))
    assert.matches("properties must be a table", rawrules.check({ { properties = 1 } }))
    assert.matches("callback must be a function", rawrules.check({ { callback = "x" } }))
  end)
  it("does not look inside matchers or properties", function()
    assert.is_nil(rawrules.check({ { rule = { anything = 1 }, properties = { whatever = {} } } }))
  end)
end)

describe("rawrules.merge", function()
  it("orders vimado's rules, client_rules, then the raw ones", function()
    local a, b, c = { id = "a" }, { id = "b" }, { id = "c" }
    local d = { id = "d" }
    local out = rawrules.merge({ a, b }, { c }, { d })
    assert.are.same({ a, b, c, d }, out)
  end)
  it("takes missing lists as empty", function()
    local a = { id = "a" }
    assert.are.same({ a }, rawrules.merge({ a }, nil, nil))
  end)
end)

describe("rawrules.guarded", function()
  local function wrap(fn, knob) return { fn = fn, knob = knob } end
  it("wraps callbacks and function properties, not focus, and copies", function()
    local cb, pf, ff = function() end, function() end, function() end
    local src = { { rule = {}, callback = cb, properties = { floating = pf, focus = ff, raise = true } } }
    local out = rawrules.guarded(src, wrap)
    assert.are.equal(cb, out[1].callback.fn)
    assert.are.equal("rules[1].callback", out[1].callback.knob)
    assert.are.equal(pf, out[1].properties.floating.fn)
    assert.are.equal("rules[1].properties.floating", out[1].properties.floating.knob)
    assert.are.equal(ff, out[1].properties.focus)
    assert.is_true(out[1].properties.raise)
    assert.are.equal(cb, src[1].callback)
  end)
end)

describe("guard", function()
  before_each(guard.reset)
  it("protect returns results or the error with a trace", function()
    local ok, a = guard.protect(function(x) return x + 1 end, 1)
    assert.is_true(ok); assert.are.equal(2, a)
    local ok2, err = guard.protect(function() error("boom", 0) end)
    assert.is_false(ok2)
    assert.are.equal("boom", err.msg)
    assert.matches("traceback", err.trace)
  end)
  it("wrap passes arguments and results through", function()
    local f = guard.wrap(function(a, b) return a + b, "x" end, "k", {})
    local r, s = f(1, 2)
    assert.are.equal(3, r); assert.are.equal("x", s)
  end)
  it("wrap logs every error, toasts once per site, returns nothing", function()
    local warns, toasts = {}, {}
    local opts = { warn = function(m) warns[#warns + 1] = m end,
                   toast = function(t, m) toasts[#toasts + 1] = { t, m } end, title = "T" }
    local bad = guard.wrap(function() error("boom", 0) end, "rules[1].callback", opts)
    assert.is_nil(bad()); assert.is_nil(bad())
    assert.are.equal(2, #warns)
    assert.are.equal(1, #toasts)
    assert.are.equal("T", toasts[1][1])
    assert.matches("rules%[1%]%.callback %(.-rawrules_spec%.lua:%d+%)", toasts[1][2])
    assert.matches("boom", toasts[1][2])
    local other = guard.wrap(function() error("x", 0) end, "rules[2].callback", opts)
    other()
    assert.are.equal(2, #toasts)
  end)
  it("wrap names opts.site instead of the wrapper's own place (#650)", function()
    local toasts = {}
    local opts = { warn = function() end, toast = function(_, m) toasts[#toasts + 1] = m end,
                   site = "wibar.right[1] (mine.lua:3)" }
    guard.wrap(function() error("boom", 0) end, nil, opts)()
    assert.are.equal("wibar.right[1] (mine.lua:3): boom", toasts[1])
  end)
end)
