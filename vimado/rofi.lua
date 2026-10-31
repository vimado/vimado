-- vimado/rofi.lua — launcher colours for rofi from the live theme + ink.
-- Pure: no AwesomeWM requires. rofi/vimado.rasi names the variables; this
-- renders their values for `-theme-str` at launch.
local skin = require("vimado.skin")
local M = {}

-- rasi variable -> theme role token
local ROLES = {
  bg = "bg", bg2 = "surface_1", fg = "fg_1", fg3 = "fg_3", fg4 = "fg_4",
  border = "border_default", ["accent-fg"] = "accent_fg",
  ["row-bg"] = "row_active_bg", ["row-fg"] = "row_active_fg",
}

-- ink: ink.current() ({ color = "#rrggbb" }); in a skin with tag inks (manga)
-- it replaces the theme accent (prompt block, active-row rule) so the launcher
-- follows the tag. nahui keeps its one accent. skin: palette.skin, default manga.
function M.vars(role, ink, skin_name)
  local names = {}
  for k in pairs(ROLES) do names[#names + 1] = k end
  table.sort(names)
  local out = {}
  for _, k in ipairs(names) do
    out[#out + 1] = string.format("%s: %s;", k, assert(role[ROLES[k]], "missing role " .. ROLES[k]))
  end
  local tag_inks = skin.traits[skin_name or "manga"].tag_inks
  out[#out + 1] = string.format("accent: %s;", tag_inks and ink.color or role.accent)
  return "* { " .. table.concat(out, " ") .. " }"
end

local function quote(s) return "'" .. s:gsub("'", "'\\''") .. "'" end

-- drun launcher: theme from M.vars; Shift+Enter runs typed text in `terminal`.
-- dpi: the session DPI; rofi renders at 96 unless told (it ignores Xft.dpi)
function M.command(root, role, ink, terminal, skin_name, dpi)
  local parts = {
    "rofi -show drun",
    "-theme", quote(root .. "rofi/vimado.rasi"),
    "-theme-str", quote(M.vars(role, ink, skin_name)),
  }
  if terminal then parts[#parts + 1] = "-terminal " .. quote(terminal) end
  if dpi then parts[#parts + 1] = ("-dpi %d"):format(math.floor(dpi + 0.5)) end
  return table.concat(parts, " ")
end

return M
