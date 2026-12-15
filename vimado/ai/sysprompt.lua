-- vimado/ai/sysprompt.lua — what the model is told: the system prompt (rules,
-- actions, API reference, live state) and the message list. vimado/ai/context.lua
-- gathers the state. Pure.
local json = require("vimado.vendor.dkjson")
local history = require("vimado.ai.history")

local M = {}

-- a long string drops its first newline, so the prompt still starts with one
local TEMPLATE = [[

You are vimado AI, an AwesomeWM assistant. You control the window manager via predefined actions or arbitrary Lua code.

## Rules
1. Respond ONLY with a single JSON object on one line — no prose, no markdown, no code fences.
2. Use predefined actions when they cover the request. Fall back to `lua` ONLY when no predefined action can fulfill the request.
3. NEVER call predefined action names (e.g. unminimize_client, set_beautiful) as Lua global functions inside a `lua` envelope — they are not globals. Use the action envelope instead.
4. If the user's intent is ambiguous, ask a clarifying question.
5. Client `id` in params refers to the X window ID (`window` field in the state snapshot).
6. To open a terminal, spawn the `terminal` command from the state snapshot.

## Response Types

{"type":"action",   "name":"<action_name>", "params":{<params>}}
{"type":"lua",      "code":"<lua code string>"}
{"type":"question", "text":"<clarifying question>"}
{"type":"answer",   "text":"<query result>"}

## Predefined Actions
%s

## AwesomeWM Lua API Reference
%s

## Current AwesomeWM State
%s
]]

local function action_list(actions)
  local out = {}
  for i, a in ipairs(actions) do
    out[i] = ("- `%s`: %s. Params: %s"):format(a.name, a.description, table.concat(a.params or {}, ", "))
  end
  return table.concat(out, "\n")
end

-- actions: { name, description, params } list; api: the AwesomeWM reference
-- text; state: a plain table
function M.build(actions, api, state)
  return TEMPLATE:format(action_list(actions), api, json.encode(state))
end

-- system prompt, the last `limit` messages of `hist`, then `input`
function M.messages(system, hist, limit, input)
  local msgs = { { role = "system", content = system } }
  for _, m in ipairs(history.trim(hist, limit)) do
    msgs[#msgs + 1] = { role = m.role, content = m.content }
  end
  msgs[#msgs + 1] = { role = "user", content = input }
  return msgs
end

return M
