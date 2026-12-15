local utf8 = require("vimado.luacompat").utf8
local logring = require("vimado.mcp.logring")

describe("mcp log ring", function()
  it("keeps the newest lines, numbered", function()
    local r = logring.new(3)
    for i = 1, 5 do r:push("info", "mcp", "line " .. i) end
    local got = r:tail{}
    assert.are.equal(3, #got)
    assert.are.same({ 3, "line 3" }, { got[1].seq, got[1].text })
    assert.are.same({ 5, "line 5" }, { got[3].seq, got[3].text })
  end)

  it("tails the last n lines at or above a level", function()
    local r = logring.new(10)
    r:push("info", "mcp", "a")
    r:push("error", "awesome", "b")
    r:push("warning", "vimado", "c")
    r:push("info", "mcp", "d")
    local texts = {}
    for _, e in ipairs(r:tail{ level = "warning" }) do texts[#texts + 1] = e.text end
    assert.are.same({ "b", "c" }, texts)
    local last = r:tail{ lines = 1 }
    assert.are.same({ "d" }, { last[1].text })
  end)

  it("clips long and invalid text", function()
    local r = logring.new(2)
    r:push("info", "x", ("y"):rep(5000))
    r:push("info", "x", "\255bad")
    local got = r:tail{}
    assert.is_true(utf8.len(got[1].text) <= logring.MAX_TEXT + 1)
    assert.are.equal("?bad", got[2].text)
  end)

  it("tells subscribers about new lines until they unsubscribe", function()
    local r = logring.new(5)
    local seen = {}
    local off = r:subscribe(function(e) seen[#seen + 1] = e.text end)
    r:push("error", "awesome", "one")
    off()
    r:push("error", "awesome", "two")
    assert.are.same({ "one" }, seen)
  end)

  it("knows the levels", function()
    assert.is_true(logring.at_least("error", "warning"))
    assert.is_false(logring.at_least("info", "warning"))
    assert.is_nil(logring.rank("loud"))
  end)

  it("scrubs a notification's text from naughty's no-screen warning", function()
    local got = logring.scrub("naughty.notify: there is no screen available to display the "
      .. "following notification: title='bank' text='code 424242'")
    assert.is_nil(got:find("424242", 1, true))
    assert.is_nil(got:find("bank", 1, true))
    assert.matches("no screen available", got)
    assert.are.equal("vimado: other warning", logring.scrub("vimado: other warning"))
  end)

  it("scrubs the LLM reply excerpt from vimado AI's warnings", function()
    local head = "vimado AI: ollama [host:localhost:11434 model:m] "
    for _, tail in ipairs{ "LLM response content is not valid JSON (finish_reason=length): ",
                           "LLM response content is not valid JSON: ",
                           "envelope missing 'type' field: " } do
      local got = logring.scrub(head .. tail .. "my bank pin is 4242")
      assert.is_nil(got:find("4242", 1, true), tail)
      assert.are.equal(head .. tail .. "(reply withheld)", got)
    end
    for _, line in ipairs{ "vimado AI: Unknown action: ", "vimado AI: Unsupported response type: " } do
      assert.are.equal(line .. "(reply withheld)", logring.scrub(line .. "my bank pin is 4242"))
    end
    local other = head .. "curl failed (exit 7): Connection refused"
    assert.are.equal(other, logring.scrub(other))
  end)

  it("drops a subscriber that errors instead of failing push", function()
    local r = logring.new(5)
    r:subscribe(function() error("boom") end)
    assert.has_no.errors(function() r:push("info", "x", "a") end)
    assert.are.equal(1, #r:tail{})
  end)
end)
