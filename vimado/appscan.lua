-- vimado/appscan.lua — the installed applications, from awesome 4.3's menubar
-- (#248): menubar.utils.parse_dir scans each XDG applications dir
-- asynchronously through Gio and parses the .desktop files; vimado/apps.lua
-- dedupes them into palette rows. Runtime: requires menubar (beautiful, lgi).
--
-- parse_dir rather than menu_gen.generate: generate drops GenericName,
-- Keywords, Path and the file, and collapses Categories into its 11 buckets.
-- The list is cached: get() never waits. refresh() rescans (a palette open)
-- only when a dir changed or the last scan is old, and reports only a
-- changed list. Launch counts live in menubar's own menu_count_file.
local luacompat = require("vimado.luacompat")
local apps = require("vimado.apps")

local M = {}

-- a scan whose parse_dir never reports (an error inside its Gio coroutine)
-- ends after this many seconds with what it has, so refresh never wedges
M.TIMEOUT = 15
-- a rescan with no dir mtime change still runs after this long: a change in
-- a subdir (applications/wine/) doesn't touch the dir's own mtime
M.MAX_AGE = 300

local list = {}      -- apps.dedupe() of the last finished scan
local waiting        -- callbacks of the scan in flight; nil when idle
local counts         -- count key -> launches, read once
local last           -- { at = os.time(), mtimes = { dir = mtime } } of the last scan

local function signature(l)
  local parts = {}
  for i, a in ipairs(l) do
    parts[i] = table.concat({ a.id or "", a.name, a.cmdline, a.generic or "", a.path or "",
      table.concat(a.categories or {}, ";"), table.concat(a.keywords or {}, ";") }, "\0")
  end
  return table.concat(parts, "\n")
end

local function mtime(dir)
  local Gio = require("lgi").Gio
  local ok, info = pcall(Gio.File.query_info, Gio.File.new_for_path(dir), "time::modified", "NONE")
  return ok and info and info:get_attribute_uint64("time::modified") or nil
end

-- an entry whose TryExec names no executable doesn't show (desktop entry spec)
local function tryexec_ok(e, gfs, cache)
  if not e.TryExec or e.TryExec == "" then return true end
  if cache[e.TryExec] == nil then
    cache[e.TryExec] = false
    for _, p in ipairs(apps.tryexec_paths(e.TryExec, os.getenv("PATH"))) do
      if gfs.file_executable(p) then cache[e.TryExec] = true; break end
    end
  end
  return cache[e.TryExec]
end

-- cb(changed): called when the scan lands (or is skipped: unchanged).
-- Concurrent calls share one scan.
function M.refresh(cb)
  if waiting then
    if cb then waiting[#waiting + 1] = cb end
    return
  end
  local gfs = require("gears.filesystem")
  -- missing XDG dirs (often /usr/local/share/applications) would warn on every open
  local dirs, mtimes = {}, {}
  for _, d in ipairs(require("menubar.menu_gen").all_menu_dirs) do
    if gfs.dir_readable(d) then dirs[#dirs + 1] = d; mtimes[d] = mtime(d) or -1 end
  end
  if last and os.time() - last.at < M.MAX_AGE then
    local same = true
    for _, d in ipairs(dirs) do if last.mtimes[d] ~= mtimes[d] then same = false end end
    for d in pairs(last.mtimes) do if not mtimes[d] then same = false end end
    if same then
      if cb then cb(false) end
      return
    end
  end
  waiting = { cb }
  local utils = require("menubar.utils")
  utils.terminal = require("vimado.config").terminal
  -- per dir, joined in XDG order once all are back: the first copy of an app wins
  local per, left, finished = {}, #dirs, false
  local timer
  local function done()
    if finished then return end
    finished = true
    if timer then timer:stop() end
    local entries, seen = {}, {}
    for i, dir in ipairs(dirs) do
      for _, e in ipairs(per[i] or {}) do
        e.id = apps.desktop_id(e.file, dir)
        if not tryexec_ok(e, gfs, seen) then e.show = false end
        entries[#entries + 1] = e
      end
    end
    local new = apps.dedupe(entries)
    local changed = signature(new) ~= signature(list)
    list = new
    -- a scan cut short by the timeout isn't trusted: the next open rescans
    last = left == 0 and { at = os.time(), mtimes = mtimes } or nil
    local cbs = waiting
    waiting = nil
    for _, f in ipairs(cbs) do f(changed) end
  end
  if left == 0 then return done() end
  timer = require("gears.timer").start_new(M.TIMEOUT, function()
    require("gears.debug").print_warning("vimado.appscan: a dir scan never reported; using what came back")
    done()
    return false
  end)
  for i, dir in ipairs(dirs) do
    local function report(entries)
      if finished or per[i] then return end
      per[i] = entries or {}
      left = left - 1
      if left == 0 then done() end
    end
    -- a raise before the Gio coroutine starts must not leave the dir pending
    if not pcall(utils.parse_dir, dir, report) then report({}) end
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

-- one more launch of app `a`; a write that fails only loses the count
local function launched(a)
  apps.bump(M.counts(), apps.count_key(a))
  local f = io.open(count_path(), "w")
  if not f then return end
  f:write(apps.format_counts(counts))
  f:close()
end

-- spawn app `a` (an apps.dedupe entry), `cmd` its command line (default
-- a.cmdline), in its Path when it has one, and count the launch. Returns
-- vimado/spawn's pid, snid (a string error instead of a pid on failure).
function M.launch(a, cmd)
  local spawn = require("vimado.spawn").spawn
  cmd = cmd or a.cmdline
  local pid, snid
  if a.path then
    -- awful.spawn has no cwd: env -C (coreutils >= 8.28) execs in place, so the pid stays the app's
    local ok, argv = pcall(require("lgi").GLib.shell_parse_argv, cmd)
    if not ok or not argv then return "vimado.appscan: can't parse " .. cmd end
    pid, snid = spawn({ "env", "-C", a.path, luacompat.unpack(argv) })
  else
    pid, snid = spawn(cmd)
  end
  if type(pid) == "number" then launched(a) end
  return pid, snid
end

return M
