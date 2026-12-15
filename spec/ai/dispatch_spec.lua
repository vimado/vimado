-- spec/ai/dispatch_spec.lua
require("spec.helpers.awesome_mock")

local skin = require("vimado.skin")
local vimado_ai  = require("vimado.ai.init")
local config  = require("vimado.ai.config")
local history = require("vimado.ai.history")
local actions = require("vimado.ai.actions")

-- Stub history.save once for the whole file — individual tests that
-- need to count calls will install their own counting stub and restore this.
history.save = function() end

-- Returns a fresh fake chat for each test.
-- prompt_confirm does NOT call add_message (unlike the real widget).
-- This is load-bearing: tests rely on _messages containing only what
-- _dispatch itself adds.
local function make_fake_chat()
  return {
    _messages = {},
    _confirms = {},
    add_message = function(self, role, text)
      self._messages[#self._messages + 1] = { role = role, text = text }
    end,
    prompt_confirm = function(self, msg, yes_cb, no_cb)
      self._confirms[#self._confirms + 1] = { msg = msg, yes = yes_cb, no = no_cb }
    end,
  }
end

-- Convenience: fresh per-test dispatch arguments.
local function make_args()
  return make_fake_chat(),
         {},                                   -- hist
         config.merge({}),                     -- cfg
         "/tmp/vimado_ai_test_dispatch.json"      -- hist_path
end

describe("_dispatch: answer envelope", function()
  it("adds assistant message and saves to history", function()
    local chat, hist, cfg, path = make_args()
    vimado_ai._dispatch(chat, cfg, hist, path, { type = "answer", text = "hello world" })
    assert.equals("assistant", chat._messages[1].role)
    assert.equals("hello world", chat._messages[1].text)
    assert.equals(1, #hist)
    assert.equals("assistant", hist[1].role)
  end)
end)

describe("_dispatch: question envelope", function()
  it("behaves identically to answer", function()
    local chat, hist, cfg, path = make_args()
    vimado_ai._dispatch(chat, cfg, hist, path, { type = "question", text = "what layout?" })
    assert.equals("assistant", chat._messages[1].role)
    assert.equals("what layout?", chat._messages[1].text)
    assert.equals(1, #hist)
    assert.equals("assistant", hist[1].role)
  end)
end)

describe("_dispatch: action envelope", function()
  it("calls prompt_confirm before executing (test 3)", function()
    local chat, hist, cfg, path = make_args()
    local orig_spawn = awful.spawn
    awful.spawn = function(cmd) end  -- no-op; we just check it wasn't called
    vimado_ai._dispatch(chat, cfg, hist, path,
      { type = "action", name = "spawn", params = { cmd = "xterm" } })
    assert.equals(1, #chat._confirms)
    assert.is_true(chat._confirms[1].msg:find("spawn") ~= nil)
    assert.equals(0, #chat._messages)  -- no message added yet; confirm pending
    awful.spawn = orig_spawn
  end)

  it("executes action and shows Done when confirmed (test 4)", function()
    local chat, hist, cfg, path = make_args()
    local spawned = nil
    local orig_spawn = awful.spawn
    awful.spawn = function(cmd) spawned = cmd end

    local save_calls = 0
    local orig_save = history.save
    history.save = function() save_calls = save_calls + 1 end

    vimado_ai._dispatch(chat, cfg, hist, path,
      { type = "action", name = "spawn", params = { cmd = "xterm" } })
    chat._confirms[1].yes()

    assert.equals("xterm", spawned)
    assert.equals("assistant", chat._messages[#chat._messages].role)
    assert.equals(skin.text("manga", "ai_done"), chat._messages[#chat._messages].text)
    assert.is_true(hist[#hist].executed)
    assert.equals(1, save_calls)

    awful.spawn = orig_spawn
    history.save = orig_save
  end)

  it("shows Cancelled and does not execute when denied (test 5)", function()
    local chat, hist, cfg, path = make_args()
    local spawned = nil
    local orig_spawn = awful.spawn
    awful.spawn = function(cmd) spawned = cmd end

    local save_calls = 0
    local orig_save = history.save
    history.save = function() save_calls = save_calls + 1 end

    vimado_ai._dispatch(chat, cfg, hist, path,
      { type = "action", name = "spawn", params = { cmd = "xterm" } })
    chat._confirms[1].no()

    assert.is_nil(spawned)
    assert.equals("assistant", chat._messages[#chat._messages].role)
    assert.equals(skin.text("manga", "ai_cancelled"), chat._messages[#chat._messages].text)
    assert.equals(0, save_calls)

    awful.spawn = orig_spawn
    history.save = orig_save
  end)

  it("shows error for unknown action name (test 6)", function()
    local chat, hist, cfg, path = make_args()
    vimado_ai._dispatch(chat, cfg, hist, path,
      { type = "action", name = "nonexistent_action", params = {} })
    assert.equals("error", chat._messages[#chat._messages].role)
    assert.is_true(
      chat._messages[#chat._messages].text:find("nonexistent_action") ~= nil)
    assert.is_true(hist[#hist].content:find("nonexistent_action") ~= nil)
  end)

  it("shows error when execute() raises (test 7)", function()
    local chat, hist, cfg, path = make_args()
    local orig_find = actions.find
    actions.find = function(name)
      return { name = name, execute = function() error("boom") end }
    end

    vimado_ai._dispatch(chat, cfg, hist, path,
      { type = "action", name = "any_action", params = {} })
    chat._confirms[1].yes()

    assert.equals("error", chat._messages[#chat._messages].role)
    actions.find = orig_find
  end)
end)

describe("_dispatch: lua envelope", function()
  it("executes Lua code when confirmed (test 8)", function()
    local chat, hist, cfg, path = make_args()
    _G._dispatch_test_marker = false
    vimado_ai._dispatch(chat, cfg, hist, path,
      { type = "lua", code = "_G._dispatch_test_marker = true" })
    -- After _dispatch: code block added, confirm pending
    assert.equals(1, #chat._messages)   -- code block
    assert.equals(1, #chat._confirms)   -- confirm prompt
    chat._confirms[1].yes()
    assert.is_true(_G._dispatch_test_marker)
    assert.equals("assistant", chat._messages[#chat._messages].role)
    assert.equals(skin.text("manga", "ai_lua_done"), chat._messages[#chat._messages].text)
    _G._dispatch_test_marker = nil
  end)

  it("shows Cancelled when denied (test 9)", function()
    local chat, hist, cfg, path = make_args()
    vimado_ai._dispatch(chat, cfg, hist, path,
      { type = "lua", code = "local x = 1" })
    chat._confirms[1].no()
    assert.equals(skin.text("manga", "ai_cancelled"), chat._messages[#chat._messages].text)
  end)

  it("shows error when load() fails on syntax error (test 10)", function()
    local chat, hist, cfg, path = make_args()
    vimado_ai._dispatch(chat, cfg, hist, path,
      { type = "lua", code = "invalid @@@ syntax" })
    -- After _dispatch: 1 code-block message, 1 confirm
    assert.equals(1, #chat._messages)
    assert.equals(1, #chat._confirms)
    chat._confirms[1].yes()
    -- After yes(): 2 messages (code block + error)
    assert.equals(2, #chat._messages)
    assert.equals("error", chat._messages[2].role)
    assert.is_true(chat._messages[2].text:find("lua syntax error") ~= nil)
  end)

  it("executes Lua code using package.loaded modules (test 12)", function()
    -- Regression test: _G.awful is nil in AwesomeWM, only package.loaded.awful exists.
    -- The Lua code execution path must use package.loaded modules in exec_env.
    local chat, hist, cfg, path = make_args()
    local original_awful = _G.awful
    _G.awful = nil  -- simulate AwesomeWM where _G.awful is nil

    vimado_ai._dispatch(chat, cfg, hist, path,
      { type = "lua", code = "_G._test_awful = awful" })
    assert.equals(1, #chat._messages)
    assert.equals(1, #chat._confirms)
    chat._confirms[1].yes()
    assert.is_true(_G._test_awful ~= nil)
    assert.equals("table", type(_G._test_awful))
    _G._test_awful = nil
    _G.awful = original_awful
  end)
end)

describe("_dispatch: the environment of type=lua code", function()
  local function run(code)
    local chat, hist, cfg, path = make_args()
    vimado_ai._dispatch(chat, cfg, hist, path, { type = "lua", code = code })
    chat._confirms[1].yes()
    return chat._messages[#chat._messages]
  end

  it("has awful, gears and spawn in scope on every Lua (ADR 0024)", function()
    assert.equals(skin.text("manga", "ai_lua_done"), run("assert(awful and gears and spawn == awful.spawn)").text)
  end)

  it("falls through to the globals, and keeps new ones out of _G", function()
    assert.equals(skin.text("manga", "ai_lua_done"), run("assert(client); vimado_ai_leak = 1").text)
    assert.is_nil(rawget(_G, "vimado_ai_leak"))
  end)

  it("takes source only, never bytecode", function()
    assert.is_truthy(run(string.dump(function() end)).text:find("lua syntax error", 1, true))
  end)
end)

describe("_dispatch: unknown envelope type", function()
  it("displays raw JSON of the envelope (test 11)", function()
    local chat, hist, cfg, path = make_args()
    vimado_ai._dispatch(chat, cfg, hist, path, { type = "mystery", foo = "bar" })
    assert.equals(2, #chat._messages)
    assert.equals("error", chat._messages[2].role)
    -- persisted so the LLM sees its mistake on the next turn
    assert.is_true(hist[#hist].content:find("mystery") ~= nil)
    assert.equals("assistant", chat._messages[1].role)
    -- dkjson.encode includes the type value "mystery" in the output;
    -- asserting on the value (not the key) makes this order-independent.
    assert.is_true(chat._messages[1].text:find("mystery") ~= nil)
  end)
end)
