local modalstate = require("vimado.mcp.modalstate")
local modal = require("vimado.modal")

describe("modalstate.project", function()
  it("is nil when no mode runs", function()
    assert.is_nil(modalstate.project(nil, modal.help))
  end)

  it("projects the mode, pending keys and count; the keytable goes out as help rows", function()
    local info = { mode = "normal", mode_label = "normal", label = "go", pending = "3g", count = 3,
      keys = { "g" }, table = { a = { label = "add", function() end }, b = { label = "beta", function() end } } }
    local got = modalstate.project(info, modal.help)
    assert.are.same({ mode = "normal", mode_label = "normal", label = "go", pending = "3g", count = 3,
      keys = { "g" } }, { mode = got.mode, mode_label = got.mode_label, label = got.label,
      pending = got.pending, count = got.count, keys = got.keys })
    assert.are.equal(2, #got.help)
    assert.are.same({ "a", "b" }, { got.help[1].key, got.help[2].key })
  end)

  it("holds no function: the result serializes", function()
    local info = { mode = "m", mode_label = "m", pending = "", keys = {},
      table = { x = { label = "x", function() end } } }
    local function has_fn(v)
      if type(v) == "function" then return true end
      if type(v) == "table" then for _, x in pairs(v) do if has_fn(x) then return true end end end
      return false
    end
    assert.is_false(has_fn(modalstate.project(info, modal.help)))
  end)

  it("tolerates a missing keytable", function()
    assert.are.same({}, modalstate.project({ mode = "m", keys = {} }, modal.help).help)
  end)
end)
