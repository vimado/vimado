-- spec/ai/draw_contract_spec.lua
--
-- awesome 4.3 calls a widget's draw as draw(widget, context, cr, width, height)
-- (wibox/hierarchy.lua). A draw declared draw(self, cr, w, h) gets the context
-- as cr and the cairo context as w, and fails at runtime only.

require("spec.helpers.awesome_mock")

local function fake_cr()
  local calls = {}
  local function record(name)
    return function(_, ...)
      for i, v in ipairs({ ... }) do
        assert(type(v) ~= "userdata" and type(v) ~= "table",
          ("cr:%s arg %d is a %s"):format(name, i, type(v)))
      end
      calls[#calls + 1] = name
    end
  end
  return setmetatable({ calls = calls }, { __index = function(_, k) return record(k) end })
end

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

  it("draws the wibar pill dot the way awesome calls it", function()
    local made = {}
    wibox.widget.base = { make_widget = function()
      local w = { emit_signal = function() end }
      made[#made + 1] = w
      return w
    end }
    wibox.container.background = function(w) return setmetatable({ connect_signal = function() end }, { __index = w }) end
    package.loaded["vimado.ai.wibar_pill"] = nil
    require("vimado.ai.wibar_pill").create({}, nil)

    assert.is_true(#made > 0)
    for _, w in ipairs(made) do
      local cr = fake_cr()
      w:draw({ dpi = 96 }, cr, 20, 20)   -- hierarchy.lua: draw(widget, context, cr, w, h)
      assert.is_true(#cr.calls > 0)
    end
  end)
end)
