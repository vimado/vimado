-- the float layer's keys in normal mode (#736)
local modal = require("vimado.modal")
local normal = require("vimado.modes.normal")

describe("normal mode float keys", function()
  local calls, st, kt

  local function keys(...)
    for _, key in ipairs({ ... }) do
      local actions
      st, actions = modal.feed(st, {}, key, "press")
      for _, a in ipairs(actions) do
        if a.kind == "run" then st = modal.record(st, a.fn(a.ctx)) end
      end
      if not st.active then st = modal.start(kt, { name = "normal" }) end
    end
  end

  before_each(function()
    calls = {}
    local cmd = setmetatable({}, { __index = function(_, name)
      return function(...) calls[#calls + 1] = { name, ... } end
    end })
    kt = normal.keytable(cmd)
    st = modal.start(kt, { name = "normal" })
  end)

  it("ctrl+hjkl moves, alt+hjkl resizes the floating client, with a count", function()
    keys("Control+h", "3", "Control+j", "Mod1+l", "2", "Mod1+k")
    assert.same({ { "float_move", "left", 1 }, { "float_move", "down", 3 },
      { "float_resize", "right", 1 }, { "float_resize", "up", 2 } }, calls)
  end)

  it("^W holds the layer commands", function()
    local CW = "Control+w"
    keys(CW, "Tab", CW, "f", "2", CW, "F", CW, "s", CW, "S", CW, "g", CW, "G", CW, "z")
    assert.same({ { "float_layer" }, { "float_cycle", 1 }, { "float_cycle", -2 }, { "pin_cycle", 1 },
      { "pin_cycle", -1 }, { "float_gather" }, { "float_gather_all" }, { "float_stash" } }, calls)
  end)

  it("derives the globals mod+ctrl+hjkl and mod+alt+hjkl", function()
    local bindings = require("vimado.bindings")
    assert.equal("mod+Control+h", bindings.global_of("Control+h"))
    assert.equal("mod+Mod1+l", bindings.global_of("Mod1+l"))
  end)
end)
