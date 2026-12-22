-- the scroll layout's view keys of normal mode (#609)
local modal = require("vimado.modal")
local normal = require("vimado.modes.normal")

describe("normal mode scroll keys", function()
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

  it("is a part of normal mode", function()
    local found = false
    for _, p in ipairs(normal.PARTS) do found = found or p == "vimado.modes.normal.scroll" end
    assert.is_true(found)
  end)

  it("gh / gl scroll the horizontal strip, with a count", function()
    keys("g", "h")
    keys("g", "l")
    keys("3", "g", "l")
    assert.same({ { "scroll_view", -1, "horizontal" }, { "scroll_view", 1, "horizontal" },
      { "scroll_view", 3, "horizontal" } }, calls)
  end)

  it("gk / gj scroll the vertical strip, with a count (#630)", function()
    keys("g", "k")
    keys("g", "j")
    keys("2", "g", "k")
    assert.same({ { "scroll_view", -1, "vertical" }, { "scroll_view", 1, "vertical" },
      { "scroll_view", -2, "vertical" } }, calls)
  end)

  it("gs / ge / gm align the cursor's word", function()
    keys("g", "s")
    keys("g", "e")
    keys("g", "m")
    assert.same({ { "scroll_align", "start" }, { "scroll_align", "end" }, { "scroll_align", "centre" } }, calls)
  end)

  it("takes no key of another part (strict merge)", function()
    assert.is_function(kt.g.t[1])
    assert.is_function(kt.g.g[1] or kt.g.g)
  end)
end)
