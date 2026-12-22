-- vimado/reload.lua — reload_on_save's decisions (#290): which directory events
-- concern the user config or the modules it required (#648), the debounce,
-- and whether a settled save restarts.
-- Pure; vimado/reloader.lua watches the directories and acts.
local R = {}

-- seconds without another event before a save counts as settled: editors
-- write in bursts (truncate, write, chmod) and rename-on-save is two events
R.DEBOUNCE = 0.3

-- events that never change what the file holds
local IGNORED = { ATTRIBUTE_CHANGED = true, PRE_UNMOUNT = true, UNMOUNTED = true }

local function split(path)
  local dir, base = path:match("^(.*)/([^/]+)$")
  if not dir then return ".", path end
  return dir == "" and "/" or dir, base
end

local function join(dir, base) return dir == "/" and "/" .. base or dir .. "/" .. base end

-- drop "." and fold ".." lexically: GIO reports canonical paths, and a
-- relative link's text joined to its dir isn't one
local function normalize(path)
  local out = {}
  for part in path:gmatch("[^/]+") do
    if part == ".." then
      if #out > 0 and out[#out] ~= ".." then out[#out] = nil
      elseif path:sub(1, 1) ~= "/" then out[#out + 1] = part end
    elseif part ~= "." then
      out[#out + 1] = part
    end
  end
  local abs = path:sub(1, 1) == "/"
  return (abs and "/" or "") .. table.concat(out, "/")
end

-- the directories to watch, as { dir, path }: the file's own (editors that
-- replace the file swap the inode a file monitor holds) and, for a symlink
-- (a dotfiles checkout), its target's. `target` is the link's text or nil.
function R.watches(path, target)
  path = normalize(path)
  local dir = split(path)
  local list = { { dir = dir, path = path } }
  if target and target ~= "" then
    if target:sub(1, 1) ~= "/" then target = join(dir, target) end
    target = normalize(target)
    local tdir = split(target)
    list[#list + 1] = { dir = tdir, path = target }
  end
  return list
end

-- the watches of several files as one list, each path once: `files` is
-- { { path = p, target = link text or nil }, ... } (config.lua, its modules)
function R.watch_all(files)
  local list, seen = {}, {}
  for _, f in ipairs(files) do
    for _, w in ipairs(R.watches(f.path, f.target)) do
      if not seen[w.path] then
        seen[w.path] = true
        list[#list + 1] = w
      end
    end
  end
  return list
end

-- the distinct directories of `watches`, in order: one monitor each
function R.dirs(watches)
  local list, seen = {}, {}
  for _, w in ipairs(watches) do
    if not seen[w.dir] then
      seen[w.dir] = true
      list[#list + 1] = w.dir
    end
  end
  return list
end

-- what the files hold, as one string for decide(): `paths[1]` is config.lua,
-- nil when it is missing; a missing module reads as empty. `read(p)` -> body | nil
function R.snapshot(paths, read)
  local parts = {}
  for i, p in ipairs(paths) do
    local body = read(p)
    if body == nil and i == 1 then return nil end
    parts[#parts + 1] = p .. "\0" .. (body or "")
  end
  return table.concat(parts, "\0")
end

-- true when a directory monitor's event concerns a watched file: `file`, or
-- for a rename (vim's backup, an editor's temp file moved over it) `other`
function R.relevant(watches, file, other, event)
  if IGNORED[event] then return false end
  for _, w in ipairs(watches) do
    if file == w.path or other == w.path then return true end
  end
  return false
end

-- an event at `now` (seconds): the debounce state, settling DEBOUNCE later
function R.poke(_, now) return { due = now + R.DEBOUNCE } end

-- seconds still to wait at `now`: > 0 re-arm, <= 0 settled, nil nothing pending
function R.wait(state, now)
  if not (state and state.due) then return nil end
  return state.due - now
end

-- a settled save: "keep" (no file, or the same bytes as `last`; both
-- snapshot()s), "refuse"
-- (`err`: it wouldn't load, so a restart would drop to the defaults) or
-- "restart". A missing file keeps the session too: mid-rename, or deleted,
-- which shouldn't silently reset the config either.
function R.decide(last, body, err)
  if body == nil or body == last then return "keep" end
  if err then return "refuse" end
  return "restart"
end

return R
