-- vimado/ai/toast.lua — the one way vimado AI raises a toast. vimado/notifications.lua
-- keys the `ai` variant (border, tile, primary action, head band) on this appname,
-- so a toast without it shows as a system alert in the accent (#480). Runtime.
local compat = require("vimado.compat")

local T = {}

T.APPNAME = "vimado AI"  -- vimado/notifications.lua AI_APP

-- args as naughty.notify's; returns the notification
function T.notify(args)
  args.appname = T.APPNAME
  return compat.notify(args)
end

return T
