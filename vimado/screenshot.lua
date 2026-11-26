-- vimado/screenshot.lua — shell command, file path and toast for the screenshot keys (#140).
-- Print = region, shift+Print = focused window, mod+Print = whole screen; maim saves a
-- PNG, xclip copies that file. Pure: no AwesomeWM requires (vimado/init.lua runs it).
local S = {}

local function q(s) return "'" .. tostring(s):gsub("'", "'\\''") .. "'" end

-- XDG_PICTURES_DIR from the text of ~/.config/user-dirs.dirs, $HOME expanded
local function userdir(text, home)
  local v = ("\n" .. text):match('\nXDG_PICTURES_DIR="([^"\n]*)"')
  if not v or v == "" then return nil end
  return (v:gsub("%${?HOME}?", function() return home end))
end

-- <pictures>/Screenshots: $XDG_PICTURES_DIR, else user-dirs.dirs (`userdirs` is
-- its text; the variable is usually not exported), else ~/Pictures
function S.dir(pictures, home, userdirs)
  local function need_home()
    if home == nil or home == "" then error("screenshot: HOME is not set", 0) end
    return home
  end
  if pictures == nil or pictures == "" then
    pictures = userdirs and userdir(userdirs, need_home())
  end
  if pictures == nil or pictures == "" then pictures = need_home() .. "/Pictures" end
  return pictures .. "/Screenshots"
end

function S.file(dir, stamp) return dir .. "/screenshot-" .. stamp .. ".png" end

local FLAGS = { region = "-s ", full = "" }

-- variant: "region" | "full" | "window" (needs the X window id, a number)
function S.command(variant, path, window)
  local flags = FLAGS[variant]
  if variant == "window" then
    if type(window) ~= "number" then error("screenshot: window needs a window id", 0) end
    flags = ("-i %d "):format(window)
  elseif not flags then
    error(("screenshot: unknown variant '%s'"):format(tostring(variant)), 0)
  end
  local dir = path:match("^(.*)/[^/]*$") or "."
  -- xclip -i forks to own the clipboard and keeps inherited pipes, stderr too,
  -- open, so awful.spawn's exit callback (the toast) would wait until the next
  -- copy; a missing xclip still shows as exit 127 (see toast)
  return ("mkdir -p %s && maim %s%s && xclip -selection clipboard -t image/png -i %s >/dev/null 2>&1")
    :format(q(dir), flags, q(path), q(path))
end

-- the toast for a finished command: { title, text, critical? }, nil to stay quiet
-- (Esc in the region picker is not an error)
function S.toast(code, stderr, path)
  if code == 0 then return { title = "screenshot", text = path } end
  if (stderr or ""):find("cancelled", 1, true) then return nil end
  if code == 127 then return { title = "screenshot failed", text = "maim or xclip not installed", critical = true } end
  local text = (stderr or "") ~= "" and stderr or ("exit " .. tostring(code))
  return { title = "screenshot failed", text = text, critical = true }
end

return S
