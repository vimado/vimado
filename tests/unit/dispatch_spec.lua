-- tests/unit/dispatch_spec.lua
require("tests.helpers.awesome_mock")

local fllowm  = require("fllowm.init")
local config  = require("fllowm.config")
local history = require("fllowm.history")
local actions = require("fllowm.actions")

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
         "/tmp/fllowm_test_dispatch.json"      -- hist_path
end

describe("_dispatch: answer envelope", function()
  it("adds assistant message and saves to history", function()
    local chat, hist, cfg, path = make_args()
    fllowm._dispatch(chat, cfg, hist, path, { type = "answer", text = "hello world" })
    assert.equals("assistant", chat._messages[1].role)
    assert.equals("hello world", chat._messages[1].text)
    assert.equals(1, #hist)
    assert.equals("assistant", hist[1].role)
  end)
end)

describe("_dispatch: question envelope", function()
  it("behaves identically to answer", function()
    local chat, hist, cfg, path = make_args()
    fllowm._dispatch(chat, cfg, hist, path, { type = "question", text = "what layout?" })
    assert.equals("assistant", chat._messages[1].role)
    assert.equals("what layout?", chat._messages[1].text)
    assert.equals(1, #hist)
    assert.equals("assistant", hist[1].role)
  end)
end)
