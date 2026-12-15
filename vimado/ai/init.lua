-- vimado/ai/init.lua — vimado AI (docs/ai.md): a chat with a local model that runs
-- predefined actions or Lua after a confirm. vimado.setup loads it only when
-- config.ai is set. Runtime.
local gears = require("gears")
local T = require("vimado.skin").t
local awful = require("awful")
local compat = require("vimado.compat")
local json = require("vimado.vendor.dkjson")
local config = require("vimado.ai.config")
local history = require("vimado.ai.history")
local context = require("vimado.ai.context")
local ollama = require("vimado.ai.ollama")
local actions = require("vimado.ai.actions")
local rules = require("vimado.ai.actionrules")

local M = {}

function M.toggle()
  if M._chat then M._chat:toggle() end
end

-- the palette's ask / ai row (#31): open the chat, send `text` as if typed
function M.ask(text)
  local chat = M._chat
  if not chat then return gears.debug.print_warning("vimado AI: ask before setup, dropped") end
  if not chat._visible then chat:show() end
  chat._on_input_cb(text)
end

---- replies -----------------------------------------------------------------

-- one reply's surroundings: the chat, the history and its file
local Reply = {}
Reply.__index = Reply

function Reply:record(content, executed)
  self.hist[#self.hist + 1] = { role = "assistant", content = content, ts = os.time(), executed = executed }
  history.save(self.path, self.hist)
end

-- a failure the LLM should see next turn
function Reply:fail(shown, recorded)
  self.chat:add_message("error", shown)
  self:record("Error: " .. (recorded or shown))
end

-- a reply the LLM got wrong: also leave a trace in the log
function Reply:reject(msg)
  gears.debug.print_warning("vimado AI: " .. msg)
  self:fail(msg)
end

function Reply:confirm(question, on_yes)
  self.chat:prompt_confirm(question, on_yes, function()
    self.chat:add_message("assistant", T("ai_cancelled"))
  end)
end

local function say(reply, envelope)
  local text = envelope.text or ""
  reply.chat:add_message("assistant", text)
  reply:record(text)
end

-- what the code the LLM wrote sees: the globals, plus modules rc.lua usually
-- keeps in locals
local function exec_env()
  return setmetatable({ awful = awful, gears = gears, spawn = awful.spawn }, { __index = _G })
end

local HANDLERS = { answer = say, question = say }

function HANDLERS.action(reply, envelope)
  local action = actions.find(envelope.name)
  if not action then return reply:reject("Unknown action: " .. tostring(envelope.name)) end
  reply:confirm(rules.confirm_text(envelope.name, envelope.params), function()
    local params = envelope.params or {}
    local ok, err = pcall(action.execute, params)
    if not ok then return reply:fail(tostring(err)) end
    reply.chat:add_message("assistant", T("ai_done"))
    reply:record(json.encode({ type = "action", name = envelope.name, params = params }), true)
  end)
end

function HANDLERS.lua(reply, envelope)
  local code = envelope.code or ""
  reply.chat:add_message("code", code)
  reply:confirm("EXECUTE the Lua code shown above?", function()
    local fn, load_err = load(code, "vimado_ai_lua", "t", exec_env())
    if not fn then
      return reply.chat:add_message("error", T("ai_lua_syntax"):format(tostring(load_err)))
    end
    local ok, err = pcall(fn)
    if not ok then return reply:fail(T("ai_lua_runtime"):format(tostring(err)), tostring(err)) end
    reply.chat:add_message("assistant", T("ai_lua_done"))
    reply:record("Executed: " .. code, true)
  end)
end

function M._dispatch(chat, _, hist, path, envelope)
  local reply = setmetatable({ chat = chat, hist = hist, path = path }, Reply)
  local handler = HANDLERS[envelope.type]
  if handler then return handler(reply, envelope) end
  chat:add_message("assistant", json.encode(envelope))
  reply:reject("Unsupported response type: " .. tostring(envelope.type))
end

---- setup -------------------------------------------------------------------

-- -> the chat, or nil after toasting what is wrong with the config. It binds
-- no key: that is a normal-mode keytable entry (vimado/modes/normal/ai.lua, #213).
function M.setup(user_cfg)
  local cfg = config.merge(user_cfg or {})
  local err = config.validate(cfg)
  if err then
    gears.debug.print_warning("vimado AI: " .. err)
    compat.notify({ title = T("ai_error_title"), text = err })
    return
  end

  local path = history.default_path()
  history.ensure_dir(path)
  local hist = history.load(path)
  local chat = require(cfg.widget.type == "full" and "vimado.ai.widget" or "vimado.ai.prompt_widget").create(cfg)

  function chat._on_input_cb(input)
    if chat._loading then return chat:add_message("error", T("ai_busy")) end
    chat:add_message("user", input)
    local msgs = context.build_messages(cfg, actions.descriptions(), hist, input)
    hist[#hist + 1] = { role = "user", content = input, ts = os.time() }
    history.save(path, hist)
    chat:set_loading(true)
    ollama.send(cfg, msgs, function(envelope)
      chat:set_loading(false)
      M._dispatch(chat, cfg, hist, path, envelope)
    end, function(msg)
      chat:set_loading(false)
      -- errors are not persisted to history; keep a trace in the log
      gears.debug.print_warning("vimado AI: " .. msg)
      chat:add_message("error", msg)
      if not chat._visible then compat.notify({ title = T("ai_ollama_title"), text = msg }) end
    end)
  end

  function chat._on_clear_cb()
    history.archive(path)
    hist = {}
    chat:clear()
    chat:add_message("assistant", T("ai_cleared"))
  end

  local function greet(text)
    chat:add_message("assistant", text)
    compat.notify({ title = "vimado AI", text = text, timeout = 5 })
  end
  ollama.list_models(cfg, function(models)
    greet("vimado AI — Available models:\n" .. models)
  end, greet)

  M._chat = chat
  awesome.emit_signal("vimado::ai_ready", chat)
  return chat
end

return M
