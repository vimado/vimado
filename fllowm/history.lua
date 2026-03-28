-- fllowm/history.lua
local json = require("dkjson")

local M = {}

-- Load messages from path. Returns {} on missing or malformed file.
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

-- Save messages to path atomically (write to tmp, rename).
function M.save(path, msgs)
  local tmp = path .. ".tmp"
  local f, err = io.open(tmp, "w")
  if not f then
    return nil, "history: cannot write to " .. tmp .. ": " .. tostring(err)
  end
  f:write(json.encode(msgs))
  f:close()
  local ok = os.rename(tmp, path)
  if not ok then
    os.remove(tmp)
    return nil, "history: rename failed for " .. path
  end
  return true
end

-- Append one message to the history file.
function M.append(path, msg)
  local msgs = M.load(path)
  msgs[#msgs + 1] = msg
  return M.save(path, msgs)
end

-- Return the last `limit` messages from the list.
function M.trim(msgs, limit)
  if #msgs <= limit then return msgs end
  local result = {}
  local start = #msgs - limit + 1
  for i = start, #msgs do result[#result + 1] = msgs[i] end
  return result
end

-- Archive: rename history file to history-TIMESTAMP.json, start fresh.
-- Falls back to copy+delete if os.rename fails (different filesystems).
function M.archive(path)
  local dir  = path:match("^(.*)/[^/]+$") or "."
  local ts   = os.time()
  local dest = dir .. "/history-" .. ts .. ".json"
  local ok = os.rename(path, dest)
  if not ok then
    -- Cross-filesystem fallback: copy then delete
    local src = io.open(path, "r")
    if src then
      local content = src:read("*a")
      src:close()
      local dst = io.open(dest, "w")
      if dst then dst:write(content); dst:close() end
      os.remove(path)
    end
  end
  -- Create new empty history file for fresh session
  M.save(path, {})
end

-- Resolve default history path using gears (only called inside AwesomeWM).
function M.default_path()
  local gears = require("gears")
  return gears.filesystem.get_xdg_data_home() .. "/fllowm/history.json"
end

-- Ensure history directory exists (called at widget init inside AwesomeWM).
function M.ensure_dir(path)
  local dir = path:match("^(.*)/[^/]+$")
  if dir then
    -- gears.filesystem.make_directories creates all intermediate directories
    local gears = require("gears")
    gears.filesystem.make_directories(dir)
  end
end

return M
