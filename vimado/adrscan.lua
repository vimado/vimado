-- vimado/adrscan.lua — the ADR list and one ADR's text behind `help adr` (#821):
-- git on the orphan branch `docs/adr` (local first, then origin), argv, no shell,
-- async and cached. Without git, a repo or the branch the list is empty and
-- nothing toasts. Runtime; vimado/adr.lua parses, vimado/rowsrc.lua builds the rows.
local adr = require("vimado.adr")
local luacompat = require("vimado.luacompat")

local M = {}

local LOCAL = "refs/heads/docs/adr"
local ORIGIN = "refs/remotes/origin/docs/adr"

local list   -- nil before the first scan, {} after one that found nothing
local ref    -- the branch the list came from, nil without one
local waiting

-- argv (`git -C root ...`)'s whole stdout in one read: cb(out, code), code -1
-- when it can't start (no git, no repo). A read in flight is cancelled on
-- awesome's "exit", as vimado/mediamode's is.
local reading
local function run(root, args, cb)
  local Gio = require("lgi").Gio
  local argv = { "git", "-C", root }
  for _, a in ipairs(args) do argv[#argv + 1] = a end
  local ok, proc = pcall(Gio.Subprocess.new, argv,
    { Gio.SubprocessFlags.STDOUT_PIPE, Gio.SubprocessFlags.STDERR_SILENCE })
  if not ok or not proc then return cb("", -1) end
  if not reading then
    reading = Gio.Cancellable()
    awesome.connect_signal("exit", function() reading:cancel() end)
  end
  proc:communicate_async(nil, reading, function(p, res)
    if reading:is_cancelled() then return end
    local read, out = pcall(p.communicate_finish, p, res)
    local code = p:get_if_exited() and luacompat.tointeger(p:get_exit_status()) or -1
    cb(read and out and out:get_data() or "", code)
  end)
end

-- one ref's files: `ls-tree --name-only` then one `grep` for the statuses and titles;
-- cb(adrs, ref) with nil adrs when the ref (or the repo) isn't there
local function read_ref(root, chosen, cb)
  run(root, { "ls-tree", "--name-only", chosen }, function(out, code)
    if code ~= 0 or out == "" then return cb(nil) end
    local adrs = adr.names(out)
    run(root, { "grep", "-n", "-E", "-e", "^status:", "-e", "^# ", chosen }, function(grep, gcode)
      if gcode == 0 then adr.annotate(adrs, grep, chosen) end
      cb(adrs, chosen)
    end)
  end)
end

local function scan(done)
  local root = require("vimado.config").root
  read_ref(root, LOCAL, function(adrs, chosen)
    if adrs then return done(adrs, chosen) end
    read_ref(root, ORIGIN, function(from_origin, origin)
      done(from_origin or {}, from_origin and origin or nil)
    end)
  end)
end

-- cb(changed): called once the scan lands. Scans once; later calls share the
-- cached list (nil -> {} stays a cache hit, so the palette never re-spawns git).
function M.refresh(cb)
  if list then if cb then cb(false) end return end
  if waiting then if cb then waiting[#waiting + 1] = cb end return end
  waiting = { cb }
  scan(function(adrs, chosen)
    list, ref = adrs, chosen
    local cbs = waiting
    waiting = nil
    for _, f in ipairs(cbs) do if f then f(#adrs > 0) end end
  end)
end

-- the cached list (nil before the first scan) and the branch it came from (#821)
function M.get() return list end
function M.ref() return ref end

-- one ADR's text as the viewer sees it (front matter stripped): cb(path) on a
-- temp file under the runtime dir, cb(nil) when git can't or the read fails (no
-- error toast: the palette just closes).
function M.show(file, cb)
  if not ref then return cb(nil) end
  local root = require("vimado.config").root
  run(root, { "show", ref .. ":" .. file }, function(out, code)
    if code ~= 0 or out == "" then return cb(nil) end
    local dir = (os.getenv("XDG_RUNTIME_DIR") or "/tmp") .. "/vimado"
    require("gears").filesystem.make_directories(dir)
    local path = dir .. "/" .. file
    local f = io.open(path, "w")
    if not f then return cb(nil) end
    f:write(adr.body(out))
    f:close()
    cb(path)
  end)
end

return M
