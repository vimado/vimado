-- fllowm/init.lua
local gears   = require("gears")
local awful   = require("awful")
local naughty = require("naughty")
local json    = require("dkjson")
local config  = require("fllowm.config")
local history = require("fllowm.history")
local context = require("fllowm.context")
local ollama  = require("fllowm.ollama")
local actions = require("fllowm.actions")

local M = {}

-- Called by the user in rc.lua with their config table.
-- Must be called AFTER root.keys() is set so the keybinding appends cleanly.
function M.setup(user_cfg)
  user_cfg = user_cfg or {}

  -- Merge and validate config
  local cfg = config.merge(user_cfg)
  local err = config.validate(cfg)
  if err then
    gears.debug.print_warning("fllowm: " .. err)
    naughty.notify({ title = "fllowm error", text = err })
    return
  end

  -- Resolve history path and ensure directory exists
  local hist_path = history.default_path()
  history.ensure_dir(hist_path)

  -- Load initial history from disk
  local hist = history.load(hist_path)

  -- Select and create widget instance
  local widget_mod = cfg.widget.type == "full"
    and require("fllowm.widget")
    or  require("fllowm.prompt_widget")
  local chat = widget_mod.create(cfg)

  -- ── Input handler ──────────────────────────────────────────────────────────

  chat._on_input_cb = function(input)
    -- Show user message immediately
    chat:add_message("user", input)

    -- Build message list for Ollama BEFORE appending current input to hist
    local msgs = context.build_messages(cfg, actions.descriptions(), hist, input)

    -- Now append to in-memory history and persist
    hist[#hist + 1] = { role = "user", content = input, ts = os.time() }
    history.save(hist_path, hist)

    -- Send to Ollama (async)
    chat:set_loading(true)
    ollama.send(cfg, msgs,
      function(envelope)
        -- Success: dispatch on envelope type
        chat:set_loading(false)
        M._dispatch(chat, cfg, hist, hist_path, envelope)
      end,
      function(error_msg)
        -- Failure: show inline error
        chat:set_loading(false)
        chat:add_message("error", error_msg)
        if not chat._visible then
          naughty.notify({ title = "fllowm: Ollama error", text = error_msg })
        end
      end
    )
  end

  -- ── Clear handler ──────────────────────────────────────────────────────────

  chat._on_clear_cb = function()
    history.archive(hist_path)
    hist = {}
    chat:clear()
    chat:add_message("assistant", "Session cleared.")
  end

  -- ── Register keybinding ───────────────────────────────────────────────────

  local mod = cfg.keybinding[1]
  local key = cfg.keybinding[2]

  root.keys(gears.table.join(root.keys(), awful.key(
    { mod }, key,
    function() chat:toggle() end,
    { description = "Toggle fllowm chat", group = "fllowm" }
  )))
  M._chat = chat
  return chat
end

-- Dispatch an Ollama response envelope.
function M._dispatch(chat, cfg, hist, hist_path, envelope)
  if envelope.type == "answer" or envelope.type == "question" then
    -- Just display text
    chat:add_message("assistant", envelope.text or "")
    hist[#hist + 1] = { role = "assistant", content = envelope.text or "", ts = os.time() }
    history.save(hist_path, hist)

  elseif envelope.type == "action" then
    local action = actions.find(envelope.name)
    if not action then
      chat:add_message("error", "Unknown action: " .. tostring(envelope.name))
      return
    end
    -- Build a human-readable description for confirmation
    local params_str = ""
    if envelope.params then
      local parts = {}
      for k, v in pairs(envelope.params) do parts[#parts + 1] = k .. "=" .. tostring(v) end
      params_str = " (" .. table.concat(parts, ", ") .. ")"
    end
    local confirm_text = string.format("Execute action `%s`%s?", envelope.name, params_str)

    chat:prompt_confirm(confirm_text,
      function()  -- yes
        local ok, exec_err = pcall(action.execute, envelope.params or {})
        if ok then
          chat:add_message("assistant", "Done.")
          hist[#hist + 1] = { role = "assistant", content = confirm_text, ts = os.time(), executed = true }
        else
          chat:add_message("error", tostring(exec_err))
          hist[#hist + 1] = { role = "assistant", content = "Error: " .. tostring(exec_err), ts = os.time() }
        end
        history.save(hist_path, hist)
      end,
      function()  -- no
        chat:add_message("assistant", "Cancelled.")
      end
    )

  elseif envelope.type == "lua" then
    -- Show code block, ask for confirmation
    local code = envelope.code or ""
    chat:add_message("code", code)
    chat:prompt_confirm("EXECUTE the Lua code shown above?",
      function()  -- yes
        -- 5.1-compatible: use loadstring if load doesn't accept string args
        local fn, load_err
        if _VERSION == "Lua 5.1" then
          fn, load_err = loadstring(code)
        else
          fn, load_err = load(code, "fllowm_lua", "t", _ENV)
        end
        if not fn then
          chat:add_message("error", "Lua syntax error: " .. tostring(load_err))
          return
        end
        local ok, run_err = pcall(fn)
        if ok then
          chat:add_message("assistant", "Lua executed.")
          hist[#hist + 1] = { role = "assistant", content = "Executed: " .. code, ts = os.time(), executed = true }
        else
          chat:add_message("error", "Lua runtime error: " .. tostring(run_err))
          hist[#hist + 1] = { role = "assistant", content = "Error: " .. tostring(run_err), ts = os.time() }
        end
        history.save(hist_path, hist)
      end,
      function()  -- no
        chat:add_message("assistant", "Cancelled.")
      end
    )
  else
    -- Unknown type: show raw
    chat:add_message("assistant", json.encode(envelope))
  end
end

return M
