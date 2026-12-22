-- vimado/usermodes.lua: whole user modes from the `modes` knob (#656)
local usermodes = require("vimado.usermodes")
local bindings = require("vimado.bindings")
local modal = require("vimado.modal")

local function runner(log)
  return function(action, ctx) log[#log + 1] = { action.label, ctx and ctx.key } end
end

describe("usermodes.plan", function()
  it("builds a keytable of the user's actions, with label and timeout", function()
    local log, entered = {}, {}
    local plans, msgs = usermodes.plan({
      music = { label = "music", enter = "mod+y", timeout = 3,
                keys = { p = { label = "play", run = "mpc toggle" },
                         v = { label = "volume", u = { label = "up", run = "x" } },
                         q = { label = "quit", run = "y", exit = true } } },
    }, runner(log), function(n) entered[#entered + 1] = n end, { Escape = true })
    assert.are.same({}, msgs)
    assert.are.equal(1, #plans)
    local p = plans[1]
    assert.are.same({ "music", "music", "mod+y", 3 }, { p.name, p.keytable.label, p.combo, p.keytable.timeout })
    assert.is_nil(p.path_frag)
    local st, acts = modal.feed_keys(modal.start(p.keytable, { name = "music" }), { "p" })
    assert.is_nil(acts[1].fn(acts[1].ctx))   -- the return is dropped
    assert.are.same({ { "play", "p" } }, log)
    assert.is_true(st.active)
    assert.are.equal("up", p.keytable.v.u.label)
    local _, acts2 = modal.feed_keys(modal.start(p.keytable, { name = "music" }), { "q" })
    assert.are.equal("exit", acts2[#acts2].kind)  -- exit = true leaves after the action
  end)

  it("defaults the label to the name and takes no timeout unless set", function()
    local plans = usermodes.plan({ m = { enter = "mod+y", keys = { a = { label = "a", run = "x" } } } },
      runner({}), function() end, {})
    assert.are.equal("m", plans[1].label)
    assert.is_nil(plans[1].keytable.timeout)
  end)

  it("makes a key-path entry: a fragment whose leaf enters the mode", function()
    local entered = {}
    local plans = usermodes.plan({
      music = { enter = { "Z", "m" }, keys = { p = { label = "play", run = "x" } } } },
      runner({}), function(n) entered[#entered + 1] = n end, {})
    local p = plans[1]
    assert.is_nil(p.combo)
    assert.are.equal("music mode", p.path_frag.Z.m.label)
    p.path_frag.Z.m.run()
    assert.are.same({ "music" }, entered)
  end)

  it("skips keys every mode keeps, saying so, and drops a mode with no key left", function()
    local plans, msgs = usermodes.plan({
      a = { enter = "mod+y", keys = { Escape = { label = "e", run = "x" }, k = { label = "k", run = "x" } } },
      b = { enter = "mod+u", keys = { ["?"] = { label = "h", run = "x" } } },
    }, runner({}), function() end, { Escape = true, ["?"] = true })
    assert.are.same({
      "modes.a.keys: Escape is kept by every mode; not bound",
      "modes.b.keys: ? is kept by every mode; not bound",
      "modes.b: no key could be bound; mode not registered",
    }, msgs)
    assert.are.equal(1, #plans)
    assert.are.equal("a", plans[1].name)
  end)

  it("a path entry merges into normal strictly: a clash is skipped and named", function()
    local kt = { label = "normal", Z = { label = "session", s = { function() end, label = "show" } } }
    local plans = usermodes.plan({
      one = { enter = { "Z", "o" }, keys = { a = { label = "a", run = "x" } } },
      two = { enter = { "Z", "s" }, keys = { a = { label = "a", run = "x" } } },
    }, runner({}), function() end, {})
    local errs = {}
    for _, p in ipairs(plans) do
      for _, m in ipairs(bindings.user_merge(kt, p.path_frag, "normal", runner({}), {},
          usermodes.path_prefix(p.name))) do errs[#errs + 1] = m end
    end
    assert.are.same({ "modes.two.enter: Z s is vimado's (show); not bound" }, errs)
    assert.are.equal("one mode", kt.Z.o.label)
  end)
end)
