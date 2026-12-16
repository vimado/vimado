-- vimado/ai/prompt.lua — the two awful.prompt runs both chat widgets loop
-- through: a message, and a yes / no. awful calls exe_callback on Enter and
-- done_callback after it or alone on Escape: each run answers exactly once.
-- Runtime.
local awful = require("awful")
local gears = require("gears")

local M = {}

-- what a submitted line means: "blank" | "clear" | "send"
function M.classify(input)
  if input == nil or input:match("^%s*$") then return "blank" end
  if input:lower() == "/clear" then return "clear" end
  return "send"
end

function M.is_yes(input)
  local answer = input:lower()
  return answer == "y" or answer == "yes"
end

-- run{ prompt, textbox, history_path, on_submit, on_escape, keypressed, cursor }
-- (cursor { bg, fg }: awful's caret defaults to the accent, bg_focus)
local function run(o)
  local submitted = false
  awful.prompt.run({
    prompt = o.prompt,
    textbox = o.textbox,
    history_path = o.history_path,
    exe_callback = function(input)
      submitted = true
      o.on_submit(input)
    end,
    done_callback = function()
      if not submitted then o.on_escape() end
    end,
    keypressed_callback = o.keypressed,
    bg_cursor = o.cursor and o.cursor.bg,
    fg_cursor = o.cursor and o.cursor.fg,
  })
end

-- one message for `chat` (its _on_input_cb, or _on_clear_cb for /clear), then
-- the next prompt. o: prompt, textbox, on_escape, keypressed, and on_submit,
-- called first on Enter.
function M.ask(chat, o)
  run({
    prompt = o.prompt,
    textbox = o.textbox,
    history_path = gears.filesystem.get_xdg_data_home() .. "/vimado/ai-prompt-history",
    keypressed = o.keypressed,
    cursor = o.cursor,
    on_escape = o.on_escape,
    on_submit = function(input)
      if o.on_submit then o.on_submit() end
      local kind = M.classify(input)
      if kind == "clear" then
        chat._on_clear_cb()
      elseif kind == "send" then
        chat._on_input_cb(input)
      end
      chat:_start_prompt()
    end,
  })
end

-- on_answer(yes) once, Escape being a no, then the chat's next prompt
function M.confirm(chat, textbox, on_answer, cursor)
  local function answer(yes)
    on_answer(yes)
    chat:_start_prompt()
  end
  run({
    prompt = "[y/n] ",
    textbox = textbox,
    cursor = cursor,
    on_submit = function(input) answer(M.is_yes(input)) end,
    on_escape = function() answer(false) end,
  })
end

return M
