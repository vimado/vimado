-- fllowm/widget.lua
--
-- Chat UI widget. Public API:
--   widget.create(cfg)  → widget_instance
--   instance:toggle()   -- show/hide
--   instance:show()
--   instance:hide()
--   instance:add_message(role, text)
--   instance:prompt_confirm(question, on_yes, on_no)
--   instance:set_loading(bool)
--   instance:clear()

local wibox  = require("wibox")
local awful  = require("awful")
local gears  = require("gears")

local M = {}

local function colors()
  local beautiful = require("beautiful")
  if beautiful.bg_normal == nil or beautiful.bg_focus == nil then
    gears.debug.print_warning("fllowm: beautiful not fully initialized — widget colors will use Nahui fallbacks")
  end
  return {
    bg           = beautiful.bg_normal     or "#141619",
    fg           = beautiful.fg_focus      or "#F2EEE6",
    user_fg      = beautiful.bg_focus      or "#F5A524",
    assistant_fg = beautiful.fg_normal     or "#B4B0A8",
    error_fg     = beautiful.border_urgent or "#E26D6D",
    border       = beautiful.border_focus  or "#F5A524",
    -- surface-2 (live theme) / near-black (fallback)
    code_bg      = beautiful.bg_minimize   or "#0E1012",
  }
end

-- Wrap text with Pango markup for coloring.
local function markup(color, text)
  -- escape XML special chars
  text = tostring(text):gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;")
  return string.format('<span foreground="%s">%s</span>', color, text)
end

-- Create a single message label widget.
local function make_message_widget(C, role, text)
   local label = wibox.widget.textbox()
   local prompt_text = cfg and cfg.widget and cfg.widget.prompt or "> "
   if role == "prompt" then
     label:set_text(prompt_text)
   end
  label.wrap = "word"
  local color = C.fg
  if role == "user" then
    color = C.user_fg
    label:set_markup(markup(color, "You: ") .. tostring(text):gsub("&","&amp;"):gsub("<","&lt;"):gsub(">","&gt;"))
  elseif role == "assistant" then
    color = C.assistant_fg
    label:set_markup(markup(color, "fllowm: ") .. tostring(text):gsub("&","&amp;"):gsub("<","&lt;"):gsub(">","&gt;"))
  elseif role == "error" then
    label:set_markup(markup(C.error_fg, "Error: " .. tostring(text)))
  elseif role == "code" then
    label:set_markup('<span font_desc="monospace 9" background="' .. C.code_bg .. '">' ..
      tostring(text):gsub("&","&amp;"):gsub("<","&lt;"):gsub(">","&gt;") .. "</span>")
  else
    label:set_text(tostring(text))
  end
  return wibox.container.margin(label, 4, 4, 2, 2)
end

function M.create(cfg)
  local C = colors()
  local instance = {}
  instance._messages     = {}   -- array of {role, text}
  instance._scroll_offset = 0   -- how many messages from top are hidden
  instance._visible      = false
  instance._loading      = false
  instance._confirming   = false

  -- ── Layout ────────────────────────────────────────────────────────────────

  -- Chat area: fixed vertical layout inside a constrained container
  local chat_layout = wibox.layout.fixed.vertical()
  local chat_area   = wibox.container.constraint(
    wibox.container.margin(chat_layout, 4, 4, 4, 4),
    "exact", cfg.widget.width, cfg.widget.height - 60
  )

  -- Input line
  local prompt_box = wibox.widget.textbox()
  prompt_box:set_text("> ")
  local input_area = wibox.container.margin(prompt_box, 6, 6, 4, 4)

  -- Separator
  local sep = wibox.widget.separator()

  -- Title bar
  local title_label = wibox.widget.textbox()
  title_label:set_markup(markup(C.user_fg, "fllowm"))
  local title_bar = wibox.container.margin(title_label, 8, 8, 4, 4)

  -- Root layout
  local root_layout = wibox.layout.fixed.vertical()
  root_layout:add(title_bar)
  root_layout:add(wibox.widget.separator())
  root_layout:add(chat_area)
  root_layout:add(sep)
  root_layout:add(input_area)

  -- Main wibox
  local s = awful.screen.focused()
  local sw, sh = s.geometry.width, s.geometry.height
  local ww, wh = cfg.widget.width, cfg.widget.height
  local wb = wibox({
    x            = math.floor((sw - ww) / 2),
    y            = math.floor((sh - wh) / 2),
    width        = ww,
    height       = wh,
    visible      = false,
    ontop        = true,
    type         = "dialog",
    bg           = C.bg,
    fg           = C.fg,
    border_width = 2,
    border_color = C.border,
  })
  wb:set_widget(root_layout)
  instance._wibox       = wb
  instance._chat_layout = chat_layout
  instance._prompt_box  = prompt_box
   instance._cfg = cfg

  -- ── Helpers ───────────────────────────────────────────────────────────────

  -- Rebuild the chat layout showing the visible tail of messages.
  local VISIBLE_LINES = 15
  local function rebuild_chat()
    chat_layout:reset()
    local msgs = instance._messages
    local start = math.max(1, #msgs - VISIBLE_LINES - instance._scroll_offset + 1)
    for i = start, #msgs do
      chat_layout:add(make_message_widget(C, msgs[i].role, msgs[i].text))
    end
    if instance._loading then
      chat_layout:add(make_message_widget(C, "assistant", "…"))
    end
  end

  -- ── Public API ────────────────────────────────────────────────────────────

  function instance:add_message(role, text)
    self._messages[#self._messages + 1] = { role = role, text = text }
    self._scroll_offset = 0  -- scroll to bottom on new message
    rebuild_chat()
  end

  function instance:set_loading(is_loading)
    self._loading = is_loading
    rebuild_chat()
  end

  function instance:clear()
    self._messages      = {}
    self._scroll_offset = 0
    rebuild_chat()
  end

  function instance:show()
    self._wibox.visible = true
    self._visible       = true
    self:_start_prompt()
  end

  function instance:hide()
    self._wibox.visible = false
    self._visible       = false
  end

  function instance:toggle()
    if self._visible then self:hide() else self:show() end
  end

  -- Show a confirm prompt "question [y/n]" in chat; call on_yes or on_no.
  function instance:prompt_confirm(question, on_yes, on_no)
    self:add_message("assistant", question .. "  [y/n]")
    self._confirming = true
    -- Override next prompt submission as y/n
    self._confirm_cb = { yes = on_yes, no = on_no }
    self:_start_prompt()
  end

  -- ── Internal: start awful.prompt ─────────────────────────────────────────

  function instance:_start_prompt()
    if self._confirming then
      awful.prompt.run({
        prompt        = (self._cfg and self._cfg.widget and self._cfg.widget.prompt or "> "),
        textbox       = self._prompt_box,
        history_path  = nil,  -- no history for confirmation prompts
        exe_callback  = function(input)
          local cbs = self._confirm_cb
          self._confirming = false
          self._confirm_cb = nil
          if input:lower() == "y" or input:lower() == "yes" then
            if cbs and cbs.yes then cbs.yes() end
          else
            if cbs and cbs.no  then cbs.no()  end
          end
          -- Re-start normal prompt
          self:_start_prompt()
        end,
        done_callback = function()
          -- Escape pressed: hide widget
          self:hide()
        end,
        keypressed_callback = function(mod, key)
          if key == "Escape" then self:hide() end
        end,
      })
      return
    end

    -- Normal prompt
    awful.prompt.run({
      prompt       = (self._cfg and self._cfg.widget and self._cfg.widget.prompt or "> "),
      textbox      = self._prompt_box,
      history_path = gears.filesystem.get_xdg_data_home() .. "/fllowm/prompt-history",
      exe_callback = function(input)
        if input == nil or input:match("^%s*$") then
          self:_start_prompt()
          return
        end
        if input:lower() == "/clear" then
          self._on_clear_cb()
          return
        end
        self._on_input_cb(input)
      end,
      done_callback = function()
        self:hide()
      end,
      keypressed_callback = function(mod, key, event)
        if key == "Escape" then self:hide() end
        -- Scroll: Page Up / Page Down
        if key == "Prior" then
          instance._scroll_offset = instance._scroll_offset + 5
          rebuild_chat()
        elseif key == "Next" then
          instance._scroll_offset = math.max(0, instance._scroll_offset - 5)
          rebuild_chat()
        end
      end,
    })
  end

  -- ── Callbacks (set by init.lua after creation) ────────────────────────────
  -- instance._on_input_cb(input_string)  → called when user submits text
  -- instance._on_clear_cb()              → called for /clear command

  instance._on_input_cb = function(input) end  -- stub; replaced by init.lua
  instance._on_clear_cb = function()       end  -- stub; replaced by init.lua

  return instance
end

M._colors = colors  -- exposed for unit tests

return M
