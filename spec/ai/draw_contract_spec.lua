-- spec/ai/draw_contract_spec.lua
--
-- awesome 4.3 calls a widget's draw as draw(widget, context, cr, width, height)
-- (wibox/hierarchy.lua). A draw declared draw(self, cr, w, h) gets the context
-- as cr and the cairo context as w, and fails at runtime only. vimado AI's own
-- widgets are vimado/draw primitives (#396), so none should come back.

describe("custom-drawn widgets", function()
  it("declare awesome's draw(self, context, cr, width, height) in every .fnl", function()
    local bad = {}
    for path in io.popen("ls src/vimado/ai/*.fnl"):lines() do
      local src = assert(io.open(path)):read("*a")
      for params in src:gmatch("%(fn [%w%-]+%.draw %[([^%]]*)%]") do
        local n = select(2, params:gsub("%S+", ""))
        if n ~= 5 then bad[#bad + 1] = path .. ": [" .. params .. "]" end
      end
    end
    assert.are.same({}, bad)
  end)

  it("build no widget of their own: vimado/draw draws them (#396)", function()
    local bad = {}
    for path in io.popen("ls src/vimado/ai/*.fnl"):lines() do
      local src = assert(io.open(path)):read("*a")
      if src:find("make_widget", 1, true) then bad[#bad + 1] = path end
    end
    assert.are.same({}, bad)
  end)
end)
