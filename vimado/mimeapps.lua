-- vimado/mimeapps.lua — the user's default applications per MIME type, after
-- the XDG MIME applications spec (mimeapps.list), for the launch substate
-- (#265). Read once per resolve instead of an xdg-mime spawn per key press.
-- Pure: the runtime reads the files and hands their text in.
local M = {}

-- a mimeapps.list text -> { default = { mime = { ids } }, added = ..., removed = ... }
-- Values are ";"-separated desktop IDs, the trailing ";" optional. A
-- mimeinfo.cache (update-desktop-database: the installed apps' MimeType)
-- reads as added associations.
local GROUPS = {
  ["Default Applications"] = "default",
  ["Added Associations"] = "added",
  ["Removed Associations"] = "removed",
  ["MIME Cache"] = "added",
}

function M.parse(text)
  local out = { default = {}, added = {}, removed = {} }
  local group
  for raw in (text or ""):gmatch("[^\r\n]+") do
    local line = raw:match("^%s*(.-)%s*$")
    local name = line:match("^%[(.-)%]$")
    if name then
      group = GROUPS[name] and out[GROUPS[name]] or nil
    elseif group and line ~= "" and line:sub(1, 1) ~= "#" then
      local mime, value = line:match("^([^=]-)%s*=%s*(.*)$")
      if mime and mime ~= "" then
        local ids = {}
        for part in value:gmatch("[^;]+") do
          local id = part:match("^%s*(.-)%s*$")
          if id ~= "" then ids[#ids + 1] = id end
        end
        group[mime] = ids
      end
    end
  end
  return out
end

-- the ":" list `v`, else `default`, as a table
local function dirs(v, default)
  local out = {}
  for d in ((v and v ~= "") and v or default):gmatch("[^:]+") do out[#out + 1] = d end
  return out
end

-- env (os.getenv-like: name -> value) -> the mimeapps.list paths, most
-- important first: per config dir then per data dir's applications/,
-- the $desktop-mimeapps.list ones (XDG_CURRENT_DESKTOP, lowercased) before
-- the plain one; then each data dir's mimeinfo.cache, the installed apps
-- that take the type, which the spec ranks last
function M.paths(env)
  local home = env("HOME") or ""
  local desktops = {}
  for d in (env("XDG_CURRENT_DESKTOP") or ""):gmatch("[^:]+") do desktops[#desktops + 1] = d:lower() end
  local bases = {}
  local cfg_home = env("XDG_CONFIG_HOME")
  bases[#bases + 1] = (cfg_home and cfg_home ~= "") and cfg_home or home .. "/.config"
  for _, d in ipairs(dirs(env("XDG_CONFIG_DIRS"), "/etc/xdg")) do bases[#bases + 1] = d end
  local data_home = env("XDG_DATA_HOME")
  local data = { ((data_home and data_home ~= "") and data_home or home .. "/.local/share") .. "/applications" }
  for _, d in ipairs(dirs(env("XDG_DATA_DIRS"), "/usr/local/share:/usr/share")) do
    data[#data + 1] = d .. "/applications"
  end
  for _, d in ipairs(data) do bases[#bases + 1] = d end
  local out = {}
  for _, b in ipairs(bases) do
    for _, d in ipairs(desktops) do out[#out + 1] = b .. "/" .. d .. "-mimeapps.list" end
    out[#out + 1] = b .. "/mimeapps.list"
  end
  for i = #bases - #data + 1, #bases do out[#out + 1] = bases[i] .. "/mimeinfo.cache" end
  return out
end

-- lists (parse()d, most important first), a MIME type, installed(id) -> the
-- default desktop ID or nil. The first installed Default Applications entry
-- across the files wins; else the first installed Added Associations entry
-- that the same or a more important file doesn't remove.
function M.default(lists, mime, installed)
  for _, l in ipairs(lists) do
    for _, id in ipairs(l.default[mime] or {}) do
      if installed(id) then return id end
    end
  end
  local removed = {}
  for _, l in ipairs(lists) do
    for _, id in ipairs(l.removed[mime] or {}) do removed[id] = true end
    for _, id in ipairs(l.added[mime] or {}) do
      if not removed[id] and installed(id) then return id end
    end
  end
  return nil
end

return M
