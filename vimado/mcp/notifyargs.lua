-- vimado/mcp/notifyargs.lua — vimado_notify's arguments -> what naughty.notify
-- gets. The appname is always "agent" (an agent can't pass as another app or
-- as vimado); text is escaped; an icon is a bare icon name that the caller
-- looks up in the system icon dirs, never a path (no reads of arbitrary
-- files). Pure: no AwesomeWM requires.
local transport = require("vimado.mcp.transport")

local M = {}

M.PRESETS = { "low", "normal", "critical" }
M.MAX_ACTIONS = 3
M.ICON_DIRS = { "/usr/share/pixmaps/", "/usr/share/icons/hicolor/" }
-- naughty's critical preset never times out; an agent's (act is on by
-- default) mustn't pile up on screen until someone clicks each one away
M.CRITICAL_TIMEOUT = 30

local function esc(s)
  return (s:gsub("[&<>'\"]", { ["&"] = "&amp;", ["<"] = "&lt;", [">"] = "&gt;",
    ["'"] = "&apos;", ['"'] = "&quot;" }))
end

-- args (schema-checked) -> { appname, title, text, preset, timeout|nil,
-- actions = {labels}, icon = name|nil }, or nil and an error
function M.build(args)
  local out = { appname = "agent", preset = args.preset or "normal",
    title = esc(transport.clip(args.title or "", 80)), text = esc(transport.clip(args.text, 400)),
    actions = {} }
  if out.preset == "critical" then out.timeout = M.CRITICAL_TIMEOUT end
  local seen = {}
  for i, label in ipairs(args.actions or {}) do
    if i > M.MAX_ACTIONS then return nil, ("at most %d actions"):format(M.MAX_ACTIONS) end
    local l = transport.clip(label, 24)
    if seen[l] then return nil, ("action '%s' given twice"):format(l) end
    seen[l] = true
    out.actions[i] = esc(l)
  end
  if args.icon ~= nil then
    -- a name, as icon themes use: no slash, no leading dot (no "..", no dotfiles)
    if not args.icon:match("^[%w_][%w_.%-]*$") or #args.icon > 64 then
      return nil, "icon must be an icon name (letters, digits, _ . -), not a path"
    end
    out.icon = args.icon
  end
  return out
end

return M
