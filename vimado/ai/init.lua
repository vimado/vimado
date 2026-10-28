local gears = require("gears")
local awful = require("awful")
local naughty = require("naughty")
local json = require("vimado.vendor.dkjson")
local config = require("vimado.ai.config")
local history = require("vimado.ai.history")
local context = require("vimado.ai.context")
local ollama = require("vimado.ai.ollama")
local actions = require("vimado.ai.actions")
local M = {}
M.setup = function(user_cfg)
  local user_cfg0 = (user_cfg or {})
  local cfg = config.merge(user_cfg0)
  local err = config.validate(cfg)
  if err then
    gears.debug.print_warning(("vimado AI: " .. err))
    naughty.notify({title = "vimado AI error", text = err})
    return
  else
  end
  local hist_path = history.default_path()
  history.ensure_dir(hist_path)
  local hist = history.load(hist_path)
  local widget_mod
  if (cfg.widget.type == "full") then
    widget_mod = require("vimado.ai.widget")
  else
    widget_mod = require("vimado.ai.prompt_widget")
  end
  local chat = widget_mod.create(cfg)
  local function _3_(input)
    if chat._loading then
      chat:add_message("error", "still thinking...")
      return
    else
    end
    chat:add_message("user", input)
    local msgs = context.build_messages(cfg, actions.descriptions(), hist, input)
    hist[(#hist + 1)] = {role = "user", content = input, ts = os.time()}
    history.save(hist_path, hist)
    chat:set_loading(true)
    local function _5_(envelope)
      chat:set_loading(false)
      return M._dispatch(chat, cfg, hist, hist_path, envelope)
    end
    local function _6_(error_msg)
      chat:set_loading(false)
      gears.debug.print_warning(("vimado AI: " .. error_msg))
      chat:add_message("error", error_msg)
      if not chat._visible then
        return naughty.notify({title = "vimado AI: Ollama error", text = error_msg})
      else
        return nil
      end
    end
    return ollama.send(cfg, msgs, _5_, _6_)
  end
  chat._on_input_cb = _3_
  local function _8_()
    history.archive(hist_path)
    hist = {}
    chat:clear()
    return chat:add_message("assistant", "Session cleared.")
  end
  chat._on_clear_cb = _8_
  do
    local mod = cfg.keybinding[1]
    local key = cfg.keybinding[2]
    local function _9_()
      local function _10_()
        return chat:toggle()
      end
      return root.keys(gears.table.join(root.keys(), awful.key({mod}, key, _10_, {description = "Toggle vimado AI chat", group = "vimado ai"})))
    end
    awesome.connect_signal("startup", _9_)
  end
  local function _11_(models_text)
    chat:add_message("assistant", ("vimado AI \226\128\148 Available models:\n" .. models_text))
    return naughty.notify({title = "vimado AI", text = ("vimado AI \226\128\148 Available models:\n" .. models_text), timeout = 5})
  end
  local function _12_(err0)
    chat:add_message("assistant", err0)
    return naughty.notify({title = "vimado AI", text = err0, timeout = 5})
  end
  ollama.list_models(cfg, _11_, _12_)
  M._chat = chat
  awesome.emit_signal("vimado::ai_ready", chat)
  return chat
end
local function reject(chat, hist, hist_path, msg)
  gears.debug.print_warning(("vimado AI: " .. msg))
  chat:add_message("error", msg)
  hist[(#hist + 1)] = {role = "assistant", content = ("Error: " .. msg), ts = os.time()}
  return history.save(hist_path, hist)
end
M._dispatch = function(chat, cfg, hist, hist_path, envelope)
  if ((envelope.type == "answer") or (envelope.type == "question")) then
    chat:add_message("assistant", (envelope.text or ""))
    hist[(#hist + 1)] = {role = "assistant", content = (envelope.text or ""), ts = os.time()}
    return history.save(hist_path, hist)
  elseif (envelope.type == "action") then
    local action = actions.find(envelope.name)
    if not action then
      return reject(chat, hist, hist_path, ("Unknown action: " .. tostring(envelope.name)))
    else
      local params_str
      if envelope.params then
        local parts = {}
        for k, v in pairs(envelope.params) do
          parts[(#parts + 1)] = (k .. "=" .. tostring(v))
        end
        params_str = (" (" .. table.concat(parts, ", ") .. ")")
      else
        params_str = ""
      end
      local confirm_text = string.format("Execute action `%s`%s?", envelope.name, params_str)
      local function _14_()
        local ok, exec_err = pcall(action.execute, (envelope.params or {}))
        if ok then
          chat:add_message("assistant", "Done.")
          hist[(#hist + 1)] = {role = "assistant", content = json.encode({type = "action", name = envelope.name, params = (envelope.params or {})}), ts = os.time(), executed = true}
        else
          chat:add_message("error", tostring(exec_err))
          hist[(#hist + 1)] = {role = "assistant", content = ("Error: " .. tostring(exec_err)), ts = os.time()}
        end
        return history.save(hist_path, hist)
      end
      local function _16_()
        return chat:add_message("assistant", "Cancelled.")
      end
      return chat:prompt_confirm(confirm_text, _14_, _16_)
    end
  elseif (envelope.type == "lua") then
    local code = (envelope.code or "")
    chat:add_message("code", code)
    local function _18_()
      local fn_val, load_err
      if (_VERSION == "Lua 5.1") then
        fn_val, load_err = loadstring(code)
      else
        local exec_env = setmetatable({awful = require("awful"), gears = require("gears"), client = _G.client, beautiful = _G.beautiful, awesome = _G.awesome, tag = _G.tag, screen = _G.screen, mouse = _G.mouse, spawn = awful.spawn, _G = _G}, {__index = _G})
        fn_val, load_err = load(code, "vimado_ai_lua", "t", exec_env)
      end
      if not fn_val then
        return chat:add_message("error", ("Lua syntax error: " .. tostring(load_err)))
      else
        local ok, run_err = pcall(fn_val)
        if ok then
          chat:add_message("assistant", "Lua executed.")
          hist[(#hist + 1)] = {role = "assistant", content = ("Executed: " .. code), ts = os.time(), executed = true}
        else
          chat:add_message("error", ("Lua runtime error: " .. tostring(run_err)))
          hist[(#hist + 1)] = {role = "assistant", content = ("Error: " .. tostring(run_err)), ts = os.time()}
        end
        return history.save(hist_path, hist)
      end
    end
    local function _22_()
      return chat:add_message("assistant", "Cancelled.")
    end
    return chat:prompt_confirm("EXECUTE the Lua code shown above?", _18_, _22_)
  else
    chat:add_message("assistant", json.encode(envelope))
    return reject(chat, hist, hist_path, ("Unsupported response type: " .. tostring(envelope.type)))
  end
end
return M
