local gears = require("gears")
local awful = require("awful")
local naughty = require("naughty")
local json = require("dkjson")
local config = require("fllowm.config")
local history = require("fllowm.history")
local context = require("fllowm.context")
local ollama = require("fllowm.ollama")
local actions = require("fllowm.actions")
local M = {}
M.setup = function(user_cfg)
  local user_cfg0 = (user_cfg or {})
  local cfg = config.merge(user_cfg0)
  local err = config.validate(cfg)
  if err then
    gears.debug.print_warning(("fllowm: " .. err))
    naughty.notify({title = "fllowm error", text = err})
    return
  else
  end
  local hist_path = history.default_path()
  history.ensure_dir(hist_path)
  local hist = history.load(hist_path)
  local widget_mod
  if (cfg.widget.type == "full") then
    widget_mod = require("fllowm.widget")
  else
    widget_mod = require("fllowm.prompt_widget")
  end
  local chat = widget_mod.create(cfg)
  local function _3_(input)
    chat:add_message("user", input)
    local msgs = context.build_messages(cfg, actions.descriptions(), hist, input)
    hist[(#hist + 1)] = {role = "user", content = input, ts = os.time()}
    history.save(hist_path, hist)
    chat:set_loading(true)
    local function _4_(envelope)
      chat:set_loading(false)
      return M._dispatch(chat, cfg, hist, hist_path, envelope)
    end
    local function _5_(error_msg)
      chat:set_loading(false)
      chat:add_message("error", error_msg)
      if not chat._visible then
        return naughty.notify({title = "fllowm: Ollama error", text = error_msg})
      else
        return nil
      end
    end
    return ollama.send(cfg, msgs, _4_, _5_)
  end
  chat._on_input_cb = _3_
  local function _7_()
    history.archive(hist_path)
    hist = {}
    chat:clear()
    return chat:add_message("assistant", "Session cleared.")
  end
  chat._on_clear_cb = _7_
  do
    local mod = cfg.keybinding[1]
    local key = cfg.keybinding[2]
    local function _8_()
      local function _9_()
        return chat:toggle()
      end
      return root.keys(gears.table.join(root.keys(), awful.key({mod}, key, _9_, {description = "Toggle fllowm chat", group = "fllowm"})))
    end
    awesome.connect_signal("startup", _8_)
  end
  M._chat = chat
  return chat
end
M._dispatch = function(chat, cfg, hist, hist_path, envelope)
  if ((envelope.type == "answer") or (envelope.type == "question")) then
    chat:add_message("assistant", (envelope.text or ""))
    hist[(#hist + 1)] = {role = "assistant", content = (envelope.text or ""), ts = os.time()}
    return history.save(hist_path, hist)
  elseif (envelope.type == "action") then
    local action = actions.find(envelope.name)
    if not action then
      return chat:add_message("error", ("Unknown action: " .. tostring(envelope.name)))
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
      local function _11_()
        local ok, exec_err = pcall(action.execute, (envelope.params or {}))
        if ok then
          chat:add_message("assistant", "Done.")
          hist[(#hist + 1)] = {role = "assistant", content = confirm_text, ts = os.time(), executed = true}
        else
          chat:add_message("error", tostring(exec_err))
          hist[(#hist + 1)] = {role = "assistant", content = ("Error: " .. tostring(exec_err)), ts = os.time()}
        end
        return history.save(hist_path, hist)
      end
      local function _13_()
        return chat:add_message("assistant", "Cancelled.")
      end
      return chat:prompt_confirm(confirm_text, _11_, _13_)
    end
  elseif (envelope.type == "lua") then
    local code = (envelope.code or "")
    chat:add_message("code", code)
    local function _15_()
      local fn_val, load_err
      if (_VERSION == "Lua 5.1") then
        fn_val, load_err = loadstring(code)
      else
        fn_val, load_err = load(code, "fllowm_lua", "t", _ENV)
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
    local function _19_()
      return chat:add_message("assistant", "Cancelled.")
    end
    return chat:prompt_confirm("EXECUTE the Lua code shown above?", _15_, _19_)
  else
    return chat:add_message("assistant", json.encode(envelope))
  end
end
return M
