-- client mode's dock keys (#646): z p + h j k l docks, z p p undocks
local clientmode = require("vimado.clientmode")

describe("clientmode dock keys", function()
  local calls, kt
  before_each(function()
    calls = {}
    local fx = setmetatable({}, { __index = function(_, name)
      return function(...) calls[#calls + 1] = { name, ... } end
    end })
    kt = clientmode.keytable(fx)
  end)

  it("docks to the edge the vim key points at", function()
    for key, edge in pairs({ h = "left", j = "bottom", k = "top", l = "right" }) do
      kt.p[key][1]({})
      assert.same({ "dock", edge }, calls[#calls])
    end
  end)
  it("undocks on p p", function()
    kt.p.p[1]({})
    assert.same({ "undock" }, calls[1])
  end)
  it("documents the prefix for make gen-keys", function()
    assert.is_string(kt.p.doc)
    assert.is_string(kt.p.row)
  end)
end)
