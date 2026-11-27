-- vimado/modes/cmd.lua — the commands behind the modal keytables (#157):
-- focus, tag and screen moves on the focused screen. Written fresh, not
-- ported (vivid's cmd.moon had undefined globals). Runtime: requires awful.
local awful = require("awful")
local aux = require("vimado.aux")

local M = {}

local function activate(c)
  if c then c:emit_signal("request::activate", "vimado.modal", { raise = true }) end
end

-- n steps towards dir ("left", "down", "up", "right"); stops at the edge
function M.focus(dir, n)
  for _ = 1, n do
    local before = client.focus
    awful.client.focus.bydirection(dir)
    if client.focus == before then break end
  end
  activate(client.focus)
end

-- the focusable clients on the focused screen, in mod+j order
local function clients()
  local out = {}
  for _, c in ipairs(client.get(awful.screen.focused())) do
    if c:isvisible() and awful.client.focus.filter(c) then out[#out + 1] = c end
  end
  return out
end

-- the i-th client (1-based; -1 = the last); out of range clamps
function M.client(i)
  local list = clients()
  if #list == 0 then return end
  if i < 0 then i = #list + 1 + i end
  activate(list[math.max(1, math.min(i, #list))])
end

-- view tag i alone on the focused screen
function M.tag(i)
  local t = awful.screen.focused().tags[i]
  if t then t:view_only() end
end

function M.close()
  if client.focus then client.focus:kill() end
end

local function tag() return aux.primary_tag(awful.screen.focused()) end

function M.mwfact(steps) awful.tag.incmwfact(0.05 * steps, tag()) end
function M.nmaster(d) awful.tag.incnmaster(d, tag(), true) end
function M.ncol(d) awful.tag.incncol(d, tag(), true) end
function M.layout(d) awful.layout.inc(d, awful.screen.focused()) end
function M.screen(d) awful.screen.focus_relative(d) end

function M.client_to_screen()
  if client.focus then client.focus:move_to_screen() end
end

-- required lazily: these build their wiboxes on first use
function M.palette() require("vimado.cmdpalette").open() end
function M.launcher() require("vimado.launcher").open() end
function M.session() require("vimado.power").open() end

return M
