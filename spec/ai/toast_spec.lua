-- spec/ai/toast_spec.lua — every toast vimado AI raises carries its appname (#480)
require("spec.helpers.awesome_mock")

describe("vimado.ai.toast", function()
  local calls
  before_each(function()
    calls = {}
    _G.naughty = {
      notify = function(t) calls[#calls + 1] = t; return {} end,
      destroy = function() end,
    }
    package.loaded["vimado.ai.toast"] = nil
  end)

  it("stamps the appname notifications.lua keys the ai variant on", function()
    require("vimado.ai.toast").notify({ title = "x", text = "y" })
    assert.equals("vimado AI", calls[1].appname)
    assert.equals("x", calls[1].title)
  end)

  it("matches the appname vimado/notifications.lua looks for", function()
    local src = assert(io.open("vimado/notifications.lua")):read("a")
    assert.truthy(src:find('AI_APP = "' .. require("vimado.ai.toast").APPNAME .. '"', 1, true))
  end)

  it("no vimado/ai module calls compat.notify directly", function()
    for _, f in ipairs({ "init", "prompt_widget", "widget" }) do
      local src = assert(io.open("vimado/ai/" .. f .. ".lua")):read("a")
      assert.is_nil(src:find("compat.notify", 1, true), f)
    end
  end)

  it("the simple prompt's toasts all carry it", function()
    package.loaded["vimado.ai.prompt_widget"] = nil
    local pw = require("vimado.ai.prompt_widget").create({ widget = { type = "prompt" }, prompt = {} })
    pw:add_message("assistant", "hi")
    pw:add_message("error", "bad")
    pw:set_loading(true)
    pw:prompt_confirm("sure?", function() end, function() end)
    assert.is_true(#calls >= 4)
    for _, c in ipairs(calls) do assert.equals("vimado AI", c.appname) end
  end)
end)
