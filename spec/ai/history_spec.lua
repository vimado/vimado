-- spec/ai/history_spec.lua
local os_execute = os.execute
local tmpdir = os.tmpname()
os.remove(tmpdir)
os.execute("mkdir -p " .. tmpdir)

local history = require("vimado.ai.history")

describe("history", function()
  local path

  before_each(function()
    path = tmpdir .. "/history_" .. os.time() .. math.random(9999) .. ".json"
  end)

  after_each(function()
    os.remove(path)
  end)

  describe("load()", function()
    it("returns empty table when file does not exist", function()
      local msgs = history.load(path)
      assert.same({}, msgs)
    end)
    it("returns messages from existing file", function()
      local f = io.open(path, "w")
      f:write('[{"role":"user","content":"hello","ts":1000}]')
      f:close()
      local msgs = history.load(path)
      assert.equals(1, #msgs)
      assert.equals("user", msgs[1].role)
      assert.equals("hello", msgs[1].content)
    end)
    it("returns empty table on malformed JSON", function()
      local f = io.open(path, "w")
      f:write("not json")
      f:close()
      local msgs = history.load(path)
      assert.same({}, msgs)
    end)
  end)

  describe("append()", function()
    it("appends a message to an existing file", function()
      local msgs = {}
      history.save(path, msgs)
      history.append(path, { role = "user", content = "hi", ts = 1 })
      local loaded = history.load(path)
      assert.equals(1, #loaded)
      assert.equals("hi", loaded[1].content)
    end)
    it("appends multiple messages in order", function()
      history.save(path, {})
      history.append(path, { role = "user",      content = "a", ts = 1 })
      history.append(path, { role = "assistant", content = "b", ts = 2 })
      local loaded = history.load(path)
      assert.equals(2, #loaded)
      assert.equals("a", loaded[1].content)
      assert.equals("b", loaded[2].content)
    end)
  end)

  describe("save()", function()
    it("writes atomically (file exists after save)", function()
      history.save(path, {{ role = "user", content = "x", ts = 1 }})
      local f = io.open(path, "r")
      assert.is_not_nil(f)
      f:close()
    end)
    it("round-trips messages correctly", function()
      local msgs = {
        { role = "user",      content = "close firefox", ts = 100 },
        { role = "assistant", content = "done",           ts = 101, executed = true },
      }
      history.save(path, msgs)
      local loaded = history.load(path)
      assert.equals(2, #loaded)
      assert.equals("close firefox", loaded[1].content)
      assert.is_true(loaded[2].executed)
    end)
  end)

  describe("trim()", function()
    it("returns last N messages", function()
      local msgs = {}
      for i = 1, 10 do msgs[i] = { role = "user", content = tostring(i), ts = i } end
      local trimmed = history.trim(msgs, 3)
      assert.equals(3, #trimmed)
      assert.equals("10", trimmed[3].content)
      assert.equals("8", trimmed[1].content)
    end)
    it("returns all messages when N >= count", function()
      local msgs = {{ role = "user", content = "x", ts = 1 }}
      local trimmed = history.trim(msgs, 10)
      assert.equals(1, #trimmed)
    end)
  end)

  describe("archive()", function()
    it("renames the history file and creates new empty file", function()
      history.save(path, {{ role = "user", content = "old", ts = 1 }})
      local dir = path:match("^(.*)/[^/]+$")
      history.archive(path)
      -- original path should now be empty (new session)
      local msgs = history.load(path)
      assert.same({}, msgs)
      -- an archive file should exist in the dir
      local found = false
      local p = io.popen("ls " .. dir)
      for line in p:lines() do
        if line:match("history%-%d+%.json") then found = true end
      end
      p:close()
      assert.is_true(found)
    end)
  end)
end)

describe("history.default_path", function()
  it("keeps vimado AI history under vimado/ in the XDG data dir", function()
    require("spec.helpers.awesome_mock")
    assert.matches("/vimado/ai%-history%.json$", history.default_path())
  end)
end)
