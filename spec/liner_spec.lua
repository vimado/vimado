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

describe("line titles", function()
  it("aren't rewritten when nothing changed (awesome keeps \"\" as nil)", function()
    local s = W.screen(2)
    liner.refresh(s)
    W.name_writes = 0
    liner.refresh(s)
    assert.are.equal(0, W.name_writes)
  end)
end)
