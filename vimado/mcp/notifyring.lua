-- vimado/mcp/notifyring.lua — the recent notifications (list_notifications), in
-- a bounded ring fed by vimado/mcp/notifylog.lua. A notification that replaces
-- another (D-Bus replaces_id) keeps its id and moves to the newest slot.
-- Text is clipped: titles and bodies come from other programs.
-- Pure: no AwesomeWM requires.
local transport = require("vimado.mcp.transport")

local M = {}

M.SIZE = 50
M.MAX_TITLE = 200
M.MAX_TEXT = 1000
M.MAX_APP = 100
-- naughty.notificationClosedReason (4.3): code -> name
M.REASONS = { [-1] = "silent", [0] = "undefined", [1] = "expired",
              [2] = "dismissed_by_user", [3] = "dismissed_by_command" }

local Ring = {}
Ring.__index = Ring

-- items: oldest first
function M.new(size) return setmetatable({ size = size or M.SIZE, items = {} }, Ring) end

local function find(items, id)
  for i, e in ipairs(items) do
    if e.id == id then return i end
  end
end

-- e: { id, app?, title?, text?, preset?, actions?, icon?, timeout?, screen?, time? }
function Ring:record(e)
  local entry = { id = e.id, app = transport.clip(e.app, M.MAX_APP),
    title = transport.clip(e.title, M.MAX_TITLE), text = transport.clip(e.text, M.MAX_TEXT),
    preset = e.preset, actions = e.actions, icon = e.icon or false, timeout = e.timeout,
    screen = e.screen, time = e.time, updates = 0 }
  local i = find(self.items, e.id)
  if i then
    entry.updates = self.items[i].updates + 1
    table.remove(self.items, i)
  end
  self.items[#self.items + 1] = entry
  if #self.items > self.size then table.remove(self.items, 1) end
end

-- a notification went away; reason is naughty's numeric code
function Ring:closed(id, reason)
  local i = find(self.items, id)
  if i then self.items[i].closed = M.REASONS[reason] or "undefined" end
end

-- newest first. opts.limit (default all), opts.active (only the shown ones).
-- is_shown(id) (truthy) asks naughty: a notification can vanish without a destroy
-- callback (a silent replace keeps the id, but the box is new).
function Ring:list(opts, is_shown)
  local out = {}
  for i = #self.items, 1, -1 do
    local e = self.items[i]
    local active = e.closed == nil and not not is_shown(e.id)
    if active or not opts.active then
      local copy = { active = active }
      for k, v in pairs(e) do copy[k] = v end
      out[#out + 1] = copy
      if opts.limit and #out >= opts.limit then break end
    end
  end
  return out
end

-- the one ring of this awesome process
M.default = M.new()

return M
