-- spec/ai/draw_contract_spec.lua
--
-- awesome 4.3 calls a widget's draw as draw(widget, context, cr, width, height)
-- (wibox/hierarchy.lua). A draw declared draw(self, cr, w, h) gets the context
-- as cr and the cairo context as w, and fails at runtime only. vimado AI's own
-- widgets are vimado/draw primitives (#396), so none should come back.

local function sources()
  local out = {}
  for path in io.popen("ls vimado/ai/*.lua"):lines() do
    out[path] = assert(io.open(path)):read("*a")
  end
  assert(next(out), "no vimado/ai/*.lua found: run busted from the checkout")
  return out
end

describe("custom-drawn widgets", function()
  it("declare awesome's draw(self, context, cr, width, height)", function()
    local bad = {}
    for path, src in pairs(sources()) do
      -- `function w:draw(...)` has an implicit self
      for sep, params in src:gmatch("function%s+[%w_%.]+([%.:])draw%s*%(([^%)]*)%)") do
        local n = select(2, params:gsub("[^%s,]+", "")) + (sep == ":" and 1 or 0)
        if n ~= 5 then bad[#bad + 1] = path .. ": (" .. params .. ")" end
      end
    end
    assert.are.same({}, bad)
  end)

  it("build no widget of their own: vimado/draw draws them (#396)", function()
    local bad = {}
    for path, src in pairs(sources()) do
      if src:find("make_widget", 1, true) then bad[#bad + 1] = path end
    end
    assert.are.same({}, bad)
  end)
end)
