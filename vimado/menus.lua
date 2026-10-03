-- vimado/menus.lua — pure spec for the desktop right-click menu (mockup
-- app.jsx context menu). Rendering + actions live in vimado/deskmenu.lua.
-- Entries: { section = "..." } | { sep = true } |
--          { prefix, label, keys = {...}, action, arg?, danger? }
local M = {}

-- tags named "·" are placeholders (see glyphs.desk); the menu skips them
local function named(name) return name and name ~= "" and name ~= "·" end

function M.desk(tags)
  local items = {
    { section = "awesome wm" },
    { prefix = "▣", label = "open launcher",   keys = { "mod", "r" },        action = "launcher" },
    -- prefix filled in at open time with the live layout glyph
    { prefix = nil, label = "cycle layout",    keys = { "mod", "spc" },      action = "layout" },
    { prefix = "↻", label = "restart awesome", keys = { "mod", "ctl", "r" }, action = "restart" },
    { sep = true },
    { section = "workspaces" },
  }
  for i, t in ipairs(tags or {}) do
    if named(t.name) then
      items[#items + 1] = { prefix = tostring(i), label = t.name,
        keys = { "mod", tostring(i) }, action = "tag", arg = i }
    end
  end
  items[#items + 1] = { sep = true }
  items[#items + 1] = { prefix = "⏻", label = "logout / shutdown", keys = {},
    action = "power", danger = true }
  return items
end

return M
