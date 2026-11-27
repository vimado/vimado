-- the insert keys (#192) in normal mode's keytable, with fake commands
local modal = require("vimado.modal")
local normal = require("vimado.modes.normal")

describe("normal mode insert keys", function()
  local calls, kt

  before_each(function()
    calls = {}
    local cmd = setmetatable({}, { __index = function(_, name)
      return function(...) calls[#calls + 1] = { name, ... } end
    end })
    kt = normal.keytable(cmd)
  end)

  -- press one key; -> whether the mode exited
  local function press(key)
    local st = modal.start(kt, { name = "normal" })
    local actions
    st, actions = modal.feed(st, {}, key, "press")
    local exited = false
    for _, a in ipairs(actions) do
      if a.kind == "run" then a.fn(a.ctx) elseif a.kind == "exit" then exited = true end
    end
    return exited
  end

  it("a A I o O launch with their kind and leave the mode", function()
    for _, k in ipairs({ "a", "A", "I", "o", "O" }) do assert.is_true(press(k), k) end
    assert.are.same({ { "insert", "a" }, { "insert", "A" }, { "insert", "I" },
                      { "insert", "o" }, { "insert", "O" } }, calls)
  end)

  it("i leaves the mode and launches nothing", function()
    assert.is_true(press("i"))
    assert.are.same({}, calls)
  end)
end)
