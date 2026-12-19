-- visual mode's keytable (#160) fed through vimado/modal with a recording fx
local modal = require("vimado.modal")
local visualmode = require("vimado.visualmode")
local modehint = require("vimado.modehint")

describe("visual mode keytable", function()
  local calls, shared, kt, st, exited

  local function keys(...)
    for _, k in ipairs({ ... }) do
      local actions
      st, actions = modal.feed(st, {}, k, "press")
      for _, a in ipairs(actions) do
        if a.kind == "run" then st = modal.record(st, a.fn(a.ctx))
        elseif a.kind == "exit" then exited = true end
      end
    end
  end

  before_each(function()
    calls, shared, exited = {}, {}, false
    local fx = setmetatable({
      operate = function(op, reg, key)
        calls[#calls + 1] = { "operate", op, reg, key }
        if op ~= "yank" then return function() end end
      end,
    }, { __index = function(_, name)
      return function(...) calls[#calls + 1] = { name, ... } end
    end })
    kt = visualmode.keytable(fx, shared)
    st = modal.start(kt, { name = "visual" })
  end)

  it("motions extend, with counts and f's letter", function()
    keys("3", "j", "w", "f", "k", ";")
    assert.are.same({ "motion", "j", 3 }, { calls[1][1], calls[1][2], calls[1][3] })
    assert.are.same({ "motion", "w" }, { calls[2][1], calls[2][2] })
    assert.are.same({ "motion", "f", "k" }, { calls[3][1], calls[3][2], calls[3][4] })
    assert.are.same({ "motion", "f", "k" }, { calls[4][1], calls[4][2], calls[4][4] })
  end)

  it("takes the text objects and space, v and V", function()
    keys("i", "w", "a", "p", "space", "v", "V")
    assert.are.same({ { "object", "iw" }, { "object", "ap" }, { "toggle" }, { "kind", "v" }, { "kind", "V" } }, calls)
  end)

  it("d x y c run the operator on the selection and leave", function()
    for _, k in ipairs({ "d", "x", "y", "c" }) do
      calls, exited = {}, false
      st = modal.start(kt, { name = "visual" })
      keys(k)
      assert.is_true(exited, k)
      assert.are.equal("operate", calls[1][1])
    end
  end)

  it("a named or numbered register goes through", function()
    keys('"', "a", "d")
    assert.are.same({ "operate", "cut", "a", "d" }, calls[1])
    st = modal.start(kt, { name = "visual" })
    keys('"', "0", "y")
    assert.are.same({ "operate", "yank", "0", "y" }, calls[2])
  end)

  it("^W c closes the selection and leaves (#595), c the asking key", function()
    keys("Control+w", "c")
    assert.is_true(exited)
    assert.are.same({ "operate", "close", nil, "c" }, calls[1])
  end)

  it("cancels an operator after the register on another key", function()
    keys('"', "a", "j")
    assert.are.same({}, calls)
  end)

  it("lists its keys for the keyhint", function()
    local labels = {}
    for _, e in ipairs(modehint.leaves(kt)) do labels[#labels + 1] = e.label end
    assert.is_true(#labels > 0)
  end)
end)
