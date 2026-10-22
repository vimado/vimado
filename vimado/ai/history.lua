local json = require("vimado.vendor.dkjson")
local M = {}
M.load = function(path)
  local f, _ = io.open(path, "r")
  if not f then
    return {}
  else
    local _1_
    do
      local raw = f:read("*a")
      if (not raw or (raw == "")) then
        _1_ = {}
      else
        local data, _0, err = json.decode(raw)
        if (err or (type(data) ~= "table")) then
          _1_ = {}
        else
          _1_ = data
        end
      end
    end
    f:close()
    return _1_
  end
end
M.save = function(path, msgs)
  local tmp = (path .. ".tmp")
  local f, err = io.open(tmp, "w")
  if not f then
    return nil, ("history: cannot write to " .. tmp .. ": " .. tostring(err))
  else
    f:write(json.encode(msgs))
    f:close()
    local ok = os.rename(tmp, path)
    if ok then
      return true
    else
      os.remove(tmp)
      return nil, ("history: rename failed for " .. path)
    end
  end
end
M.append = function(path, msg)
  local msgs = M.load(path)
  msgs[(#msgs + 1)] = msg
  return M.save(path, msgs)
end
M.trim = function(msgs, limit)
  if (#msgs <= limit) then
    return msgs
  else
    local start = ((#msgs - limit) + 1)
    local tbl_26_ = {}
    local i_27_ = 0
    for i = start, #msgs do
      local val_28_ = msgs[i]
      if (nil ~= val_28_) then
        i_27_ = (i_27_ + 1)
        tbl_26_[i_27_] = val_28_
      else
      end
    end
    return tbl_26_
  end
end
M.archive = function(path)
  local dir = (path:match("^(.*)/[^/]+$") or ".")
  local ts = os.time()
  local dest = (dir .. "/history-" .. ts .. ".json")
  local ok = os.rename(path, dest)
  if not ok then
    local src = io.open(path, "r")
    if src then
      local content = src:read("*a")
      src:close()
      do
        local dst = io.open(dest, "w")
        if dst then
          dst:write(content)
          dst:close()
        else
        end
      end
      os.remove(path)
    else
    end
  else
  end
  return M.save(path, {})
end
M.default_path = function()
  local gears = require("gears")
  return (gears.filesystem.get_xdg_data_home() .. "/vimado/ai-history.json")
end
M.ensure_dir = function(path)
  local dir = path:match("^(.*)/[^/]+$")
  if dir then
    local gears = require("gears")
    return gears.filesystem.make_directories(dir)
  else
    return nil
  end
end
return M
