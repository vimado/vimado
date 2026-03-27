-- tests/unit/context_spec.lua
require("tests.helpers.awesome_mock")  -- sets up globals

local context = require("fllowm.context")

describe("context", function()
  describe("snapshot_state()", function()
    it("returns a table", function()
      local snap = context.snapshot_state()
      assert.is_table(snap)
    end)
    it("includes screens", function()
      local snap = context.snapshot_state()
      assert.is_table(snap.screens)
      assert.equals(1, #snap.screens)
      assert.equals(1920, snap.screens[1].width)
    end)
    it("includes tags per screen", function()
      local snap = context.snapshot_state()
      assert.is_table(snap.tags)
      assert.equals(2, #snap.tags)
      assert.equals("1", snap.tags[1].name)
      assert.is_true(snap.tags[1].selected)
    end)
    it("includes clients", function()
      local snap = context.snapshot_state()
      assert.is_table(snap.clients)
      assert.equals(2, #snap.clients)
    end)
    it("client has window id, class, name, floating, geometry", function()
      local snap = context.snapshot_state()
      local c = snap.clients[1]
      assert.equals(12345, c.id)
      assert.equals("Terminal", c.name)
      assert.equals("xterm", c.class)
      assert.is_false(c.floating)
      assert.is_table(c.geometry)
      assert.equals(1, c.screen)
    end)
    it("filters non-serializable beautiful values", function()
      local snap = context.snapshot_state()
      assert.is_table(snap.theme)
      assert.equals("#222222", snap.theme.bg_normal)
      -- function values should be filtered
      assert.is_nil(snap.theme.wallpaper)
    end)
    it("includes serializable beautiful values", function()
      local snap = context.snapshot_state()
      assert.equals("sans 10", snap.theme.font)
    end)
  end)

  describe("build_system_prompt()", function()
    local cfg = {
      spec_path = nil,
      ollama    = { history_limit = 20 },
    }
    local actions_desc = {
      { name = "close_client", description = "Close matching client(s)", params = {"window","class","name"} },
    }

    it("returns a string", function()
      local prompt = context.build_system_prompt(cfg, actions_desc)
      assert.is_string(prompt)
    end)
    it("includes JSON response format instructions", function()
      local prompt = context.build_system_prompt(cfg, actions_desc)
      assert.truthy(prompt:find("type"))
      assert.truthy(prompt:find("action"))
    end)
    it("includes state snapshot", function()
      local prompt = context.build_system_prompt(cfg, actions_desc)
      assert.truthy(prompt:find("xterm") or prompt:find("Terminal"))
    end)
    it("includes actions description", function()
      local prompt = context.build_system_prompt(cfg, actions_desc)
      assert.truthy(prompt:find("close_client"))
    end)
  end)

  describe("build_messages()", function()
    local cfg = { spec_path = nil, ollama = { history_limit = 3 } }
    local actions_desc = {}

    it("returns array with system message first", function()
      local msgs = context.build_messages(cfg, actions_desc, {}, "hello")
      assert.equals("system", msgs[1].role)
    end)
    it("appends user input as last message", function()
      local msgs = context.build_messages(cfg, actions_desc, {}, "test input")
      assert.equals("user", msgs[#msgs].role)
      assert.equals("test input", msgs[#msgs].content)
    end)
    it("includes history messages between system and current input", function()
      local hist = {
        { role = "user",      content = "old msg",  ts = 1 },
        { role = "assistant", content = "old resp", ts = 2 },
      }
      local msgs = context.build_messages(cfg, actions_desc, hist, "new msg")
      -- system + old user + old assistant + new user = 4
      assert.equals(4, #msgs)
    end)
    it("trims history to history_limit", function()
      local hist = {}
      for i = 1, 10 do
        hist[#hist+1] = { role = "user", content = "msg " .. i, ts = i }
      end
      local msgs = context.build_messages(cfg, actions_desc, hist, "new")
      -- system + 3 history + 1 current = 5
      assert.equals(5, #msgs)
    end)
  end)
end)
