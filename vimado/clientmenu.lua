-- vimado/clientmenu.lua — a client's action list (#323) in the command
-- palette's pick list: middle-click on a manga tasklist task or a gutter
-- minimap cell (vimado/wibar.lua, vimado/sidebar.lua); `t r`'s minimized clients (#738). Rows from the pure
-- vimado/clientactions.lua; every action is a vimado/modes/cmd.lua command.
-- Runtime: awful is required inside functions only.
local actions = require("vimado.clientactions")
local skin = require("vimado.skin")

local M = {}

local function cmd() return require("vimado.modes.cmd") end
local function palette() return require("vimado.cmdpalette") end

-- the second list: where to move c. Opened after the first one's grabber
-- is gone (a pick runs inside its keygrabber callback)
local function pick_line(c)
  local liner = require("vimado.liner")
  local names = {}
  for i, t in ipairs(c.screen.tags) do names[i] = liner.title(t) end
  local cur = c.first_tag and c.first_tag.index
  palette().open{ rows = actions.line_rows(names, cur), title = skin.t("act_title_line"):format(actions.title(c)),
    placeholder = skin.t("act_line_ph"), on_pick = function(row)
      if c.valid then cmd().move_to_tag(row.line, c) end
    end }
end

local RUN = {
  close     = function(c) cmd().close(c) end,
  floating  = function(c) cmd().float(c) end,
  sticky    = function(c) cmd().sticky(c) end,
  ontop     = function(c) cmd().ontop(c) end,
  maximized = function(c) cmd().maximize(c) end,
  freeze    = function(c) cmd().freeze(c) end,
  mark      = function(c) cmd().mark(c) end,
  line      = function(c) require("gears").timer.delayed_call(pick_line, c) end,
  -- client mode acts on the focused client: focus c first (its line shows)
  client_mode = function(c)
    c:emit_signal("request::activate", "vimado.clientmenu", { raise = true })
    require("gears").timer.delayed_call(function()
      if c.valid and client.focus == c then cmd().client_mode() end
    end)
  end,
}

-- c's action list; nothing with `client_actions = false`
function M.open(c)
  local config = require("vimado.config")
  if not (c and c.valid and config.client_actions) then return end
  local rows = actions.rows(c, config.client_actions,
    { modal = config.modal and true or false, line = c.first_tag and c.first_tag.index })
  palette().open{ rows = rows, title = actions.title(c), placeholder = skin.t("act_ph"),
    on_pick = function(row)
      if c.valid then RUN[row.id](c) end
    end }
end

-- a `+n` task or cell's folded clients: pick one, then its actions
function M.open_folded(clients)
  local live = {}
  for _, c in ipairs(clients or {}) do
    if c.valid then live[#live + 1] = c end
  end
  if #live == 0 then return end
  if #live == 1 then return M.open(live[1]) end
  palette().open{ rows = actions.folded_rows(live), title = skin.t("act_folded"), placeholder = skin.t("act_client_ph"),
    on_pick = function(row)
      require("gears").timer.delayed_call(M.open, live[row.client])
    end }
end

-- minimized clients back (`t r`, #738): one at once, several from a pick list
function M.restore(clients)
  local function back(c)
    if not (c and c.valid) then return end
    c.minimized = false
    c:emit_signal("request::activate", "key.unminimize", { raise = true })
  end
  if #clients <= 1 then return back(clients[1]) end
  palette().open{ rows = actions.folded_rows(clients), title = skin.t("act_minimized"),
    placeholder = skin.t("act_client_ph"), on_pick = function(row) back(clients[row.client]) end }
end

return M
