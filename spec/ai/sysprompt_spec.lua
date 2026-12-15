-- spec/ai/sysprompt_spec.lua
local sysprompt = require("vimado.ai.sysprompt")

describe("sysprompt", function()
  it("lists each action with its params", function()
    local text = sysprompt.build({
      { name = "spawn", description = "Spawn a program", params = { "cmd" } },
      { name = "focus_tag", description = "Switch to a tag", params = { "name", "index" } },
    }, "API", {})
    assert.is_truthy(text:find("- `spawn`: Spawn a program. Params: cmd\n"
      .. "- `focus_tag`: Switch to a tag. Params: name, index", 1, true))
  end)

  it("takes % in the API reference and the state literally", function()
    local text = sysprompt.build({}, "100%s %d", { title = "50%" })
    assert.is_truthy(text:find("100%s %d", 1, true))
    assert.is_truthy(text:find('{"title":"50%"}', 1, true))
  end)

  it("sends the system prompt, the last `limit` messages, then the input", function()
    local hist = {
      { role = "user", content = "1", ts = 1 },
      { role = "assistant", content = "2", ts = 2, executed = true },
      { role = "user", content = "3", ts = 3 },
    }
    assert.same({
      { role = "system", content = "SYS" },
      { role = "assistant", content = "2" },
      { role = "user", content = "3" },
      { role = "user", content = "now" },
    }, sysprompt.messages("SYS", hist, 2, "now"))
  end)
end)
