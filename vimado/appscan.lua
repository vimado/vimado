-- vimado/appscan.lua — the installed applications, from awesome 4.3's menubar
-- (#248): menubar.utils.parse_dir scans each XDG applications dir
-- asynchronously through Gio and parses the .desktop files; vimado/apps.lua
-- dedupes them into palette rows. Runtime: requires menubar (beautiful, lgi).
--
-- parse_dir rather than menu_gen.generate: generate drops GenericName,
-- Keywords and the file, and collapses Categories into its 11 menu buckets.
-- The list is cached: get() never waits. refresh() rescans (a palette open)
-- and reports only a changed list. Launch counts live in menubar's own
-- menu_count_file, so its counts carry over.
local apps = require("vimado.apps")

local M = {}

local list = {}      -- apps.dedupe() of the last finished scan
local waiting        -- callbacks of the scan in flight; nil when idle
local counts         -- name -> launches, read once

local function signature(l)
  local parts = {}
  for i, a in ipairs(l) do parts[i] = a.name .. "\0" .. a.cmdline .. "\0" .. (a.generic or "") end
  return table.concat(parts, "\n")
end

-- cb(changed): called when the scan lands. Concurrent calls share one scan.
function M.refresh(cb)
  if waiting then
    if cb then waiting[#waiting + 1] = cb end
    return
  end
  waiting = { cb }
  local utils = require("menubar.utils")
  -- missing XDG dirs (often /usr/local/share/applications) would warn on every open
  local dirs, gfs = {}, require("gears.filesystem")
  for _, d in ipairs(require("menubar.menu_gen").all_menu_dirs) do
    if gfs.dir_readable(d) then dirs[#dirs + 1] = d end
  end
  utils.terminal = require("vimado.config").terminal
  -- per dir, joined in XDG order once all are back: the first copy of an app wins
  local per, left = {}, #dirs
  local function done()
    local entries = {}
    for i = 1, #dirs do
      for _, e in ipairs(per[i] or {}) do entries[#entries + 1] = e end
    end
    local new = apps.dedupe(entries)
    local changed = signature(new) ~= signature(list)
    list = new
    local cbs = waiting
    waiting = nil
    for _, f in ipairs(cbs) do f(changed) end
  end
  if left == 0 then return done() end
  for i, dir in ipairs(dirs) do
    utils.parse_dir(dir, function(entries)
      per[i] = entries or {}
      left = left - 1
      if left == 0 then done() end
    end)
  end
end

-- the cached list (empty before the first scan lands)
function M.get() return list end

local function count_path()
  return require("gears.filesystem").get_cache_dir() .. "menu_count_file"
end

function M.counts()
  if not counts then
    local f = io.open(count_path())
    counts = apps.parse_counts(f and f:read("a"))
    if f then f:close() end
  end
  return counts
end

-- one more launch of `name`; a write that fails only loses the count
function M.launched(name)
  apps.bump(M.counts(), name)
  local f = io.open(count_path(), "w")
  if not f then return end
  f:write(apps.format_counts(counts))
  f:close()
end

return M
