-- vimado/ai/history.lua — the chat's history: a JSON list of { role, content, ts }
-- in one file. Pure but for the file itself; gears only names its directory.
local json = require("vimado.vendor.dkjson")

local M = {}

local function dirname(path) return path:match("^(.*)/[^/]+$") end

-- {} for a missing, empty or malformed file
function M.load(path)
  local f = io.open(path, "r")
  if not f then return {} end
  local raw = f:read("*a")
  f:close()
  if not raw or raw == "" then return {} end
  local data, _, err = json.decode(raw)
  if err or type(data) ~= "table" then return {} end
  return data
end

-- atomic: a crash mid-write leaves the old file. -> true | nil, error
function M.save(path, msgs)
  local tmp = path .. ".tmp"
  local f, err = io.open(tmp, "w")
  if not f then return nil, "history: cannot write to " .. tmp .. ": " .. tostring(err) end
  f:write(json.encode(msgs))
  f:close()
  if not os.rename(tmp, path) then
    os.remove(tmp)
    return nil, "history: rename failed for " .. path
  end
  return true
end

-- the last `limit` messages
function M.trim(msgs, limit)
  if #msgs <= limit then return msgs end
  local out = {}
  for i = #msgs - limit + 1, #msgs do out[#out + 1] = msgs[i] end
  return out
end

-- move the file aside as history-<time>.json and start an empty one
function M.archive(path)
  local dest = (dirname(path) or ".") .. "/history-" .. os.time() .. ".json"
  if not os.rename(path, dest) then
    local src = io.open(path, "r")
    if src then
      local content = src:read("*a")
      src:close()
      local dst = io.open(dest, "w")
      if dst then
        dst:write(content)
        dst:close()
      end
      os.remove(path)
    end
  end
  return M.save(path, {})
end

-- a nested session's chat goes to the cache dir, throwaway in bin/test-xephyr.sh,
-- not into the user's own history
function M.default_path(getenv)
  local fs = require("gears").filesystem
  if (getenv or os.getenv)("VIMADO_NESTED") == "1" then return fs.get_cache_dir() .. "vimado-ai-history.json" end
  return fs.get_xdg_data_home() .. "/vimado/ai-history.json"
end

function M.ensure_dir(path)
  local dir = dirname(path)
  if dir then require("gears").filesystem.make_directories(dir) end
end

return M
