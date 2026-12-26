-- vimado/wallrotate.lua — wallpaper rotation (#289): a `wallpaper_images` entry
-- that names a directory (or { dir, portrait, interval, order, recursive })
-- cycles its images per screen. Knob shape + validation, the directory for a screen's
-- orientation, the find argv, the listing filter and the pick order. Pure; vimado/wallcycle.lua
-- lists the directories and runs the timers.
local M = {}

M.ORDERS = { random = true, name = true }
M.DEFAULTS = { interval = 60, order = "random" }
-- a shorter tick re-lists and re-renders a screen-sized surface too often
M.MIN_INTERVAL = 5
-- what GdkPixbuf's stock loaders read
M.EXTS = { png = true, jpg = true, jpeg = true, svg = true, webp = true,
           gif = true, bmp = true, tif = true, tiff = true }

M.KEYS = { dir = "string", portrait = "string", interval = "number", order = "string",
               recursive = "boolean" }

-- nil if v is a valid `wallpaper_images.<mode>` value, else the error
function M.validate(mode, v)
  local name = "wallpaper_images." .. mode
  if type(v) == "string" then return nil end
  if type(v) ~= "table" then
    return ("'%s' must be a path or a table { dir, portrait, interval, order, recursive }"):format(name)
  end
  local keys = {}
  for k in pairs(v) do keys[#keys + 1] = tostring(k) end
  table.sort(keys)
  for _, k in ipairs(keys) do
    if not M.KEYS[k] then
      return ("unknown key '%s.%s' (one of: dir, interval, order, portrait, recursive)"):format(name, k)
    end
    if type(v[k]) ~= M.KEYS[k] then return ("'%s.%s' must be a %s"):format(name, k, M.KEYS[k]) end
  end
  if not v.dir then return ("'%s.dir' is required"):format(name) end
  if v.interval and (v.interval % 1 ~= 0 or v.interval < M.MIN_INTERVAL) then
    return ("'%s.interval' must be a whole number of seconds >= %d"):format(name, M.MIN_INTERVAL)
  end
  if v.order and not M.ORDERS[v.order] then
    return ("'%s.order' must be one of: name, random"):format(name)
  end
end

-- `path` made absolute: ~/ against home, relative against root (the checkout)
function M.resolve(path, home, root)
  if path:sub(1, 2) == "~/" then return (home or "~") .. path:sub(2) end
  if path:sub(1, 1) ~= "/" then return (root or "") .. path end
  return path
end

-- a validated table value -> { dir, portrait, interval, order, recursive }
-- with absolute paths and the defaults filled in
function M.spec(v, home, root)
  return {
    dir = M.resolve(v.dir, home, root),
    portrait = v.portrait and M.resolve(v.portrait, home, root) or nil,
    interval = v.interval or M.DEFAULTS.interval,
    order = v.order or M.DEFAULTS.order,
    recursive = v.recursive or nil,
  }
end

-- a plain directory path: the defaults
function M.dir_spec(dir)
  return { dir = dir, interval = M.DEFAULTS.interval, order = M.DEFAULTS.order }
end

-- the directory for a w x h screen: `portrait` when taller than wide and set
function M.dir_for(spec, w, h)
  if h > w and spec.portrait then return spec.portrait end
  return spec.dir
end

-- the listing command. Recursive prunes hidden files and folders, but not `dir`
-- itself (-mindepth 1): a hidden wallpaper folder is still listed
function M.find_argv(dir, recursive)
  if not recursive then return { "find", "-L", dir, "-maxdepth", "1", "-type", "f" } end
  return { "find", "-L", dir, "-mindepth", "1", "-name", ".*", "-prune", "-o", "-type", "f", "-print" }
end

-- `find_argv` output -> the image paths, sorted by name.
-- Hidden files are skipped (thumbnails, editor backups).
function M.images(stdout)
  local out = {}
  for line in (stdout or ""):gmatch("[^\n]+") do
    local base = line:match("([^/]+)$")
    local ext = base and base:match("%.([^.]+)$")
    if base and base:sub(1, 1) ~= "." and ext and M.EXTS[ext:lower()] then
      out[#out + 1] = line
    end
  end
  table.sort(out)
  return out
end

-- a finished listing -> the images, or nil and what to warn. A tree with a
-- symlink loop or an unreadable folder makes find exit non-zero after listing
-- the rest, so a recursive listing that found images counts
function M.listing(stdout, stderr, code, recursive)
  local list = M.images(stdout)
  if #list > 0 and (code == 0 or recursive) then return list end
  if code ~= 0 then return nil, ((stderr or ""):gsub("%s+$", "")) end
  return nil, recursive and "no images" or "no images (recursive = true also searches subfolders)"
end

-- the image after `prev` in `list`: name order wraps; random never repeats
-- `prev` straight away when there is a choice. rand(n) -> 1..n (math.random).
-- nil for an empty list.
function M.pick(list, order, prev, rand)
  local n = #list
  if n == 0 then return nil end
  local at
  for i, p in ipairs(list) do if p == prev then at = i break end end
  if order == "name" then
    if at then return list[at % n + 1] end
    -- prev was removed (or none yet): the first name after it
    if prev then
      for _, p in ipairs(list) do if p > prev then return p end end
    end
    return list[1]
  end
  if n == 1 then return list[1] end
  if not at then return list[rand(n)] end
  local i = rand(n - 1)
  if i >= at then i = i + 1 end
  return list[i]
end

return M
