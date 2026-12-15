-- vimado/tagfocus.lua — a tag switch focuses before the bars update (#524).
-- awful.autofocus picks the new line's client in a delayed call that runs after
-- the taglists' and the tasklist's: its "focus" queues them all again, and the
-- bar and the gutter draw twice per switch. The same pick, queued ahead of
-- them, lands in the update already pending. autofocus stays the backstop (no
-- focus to lose, another screen's): it finds the client focused and does nothing.
-- Runtime; setup() before any bar, for its handlers to queue first.
local awful = require("awful")
local gears = require("gears")

local M = {}

-- as awful.autofocus's check_focus: a sticky client never wins over the line's own
local function not_sticky(c) return not c.sticky and awful.client.focus.filter(c) end

local switched, pending  -- the screen whose tags changed; a check is queued

local function check()
  local s = switched
  switched, pending = nil, false
  if not s or not s.valid then return end
  if client.focus and client.focus:isvisible() then return end
  local history = awful.client.focus.history
  local c = history.get(s, 0, not_sticky) or history.get(s, 0, awful.client.focus.filter)
  if c then c:emit_signal("request::activate", "autofocus.check_focus", { raise = false }) end
end

local function queue()
  if pending then return end
  pending = true
  gears.timer.delayed_call(check)
end

function M.setup()
  -- hiding the focused client unfocuses it before the tag signals fire, and
  -- that "unfocus" already queues the bars. Any other focus change leaves
  -- `switched` unset, and the check does nothing.
  client.connect_signal("unfocus", queue)
  tag.connect_signal("property::selected", function(t)
    switched = t.screen
    queue()
  end)
end

return M
