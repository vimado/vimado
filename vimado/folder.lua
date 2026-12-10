-- vimado/folder.lua — the widgets' open flag at runtime (#326, vimado/fold.lua):
-- toggle() flips it and signals vimado::fold (open); the bars rebuild their
-- widget cells on it. The flag survives awesome.restart() in a 0600 runtime
-- file tied to this awesome's pid, as vimado/modes keeps the macros.
local gears = require("gears")
local config = require("vimado.config")
local fold = require("vimado.fold")

local M = {}

local open = false
local connected = false

local function path() return fold.path(os.getenv("XDG_RUNTIME_DIR"), os.getenv("DISPLAY")) end

local function own_pid()
  local f = io.open("/proc/self/stat", "r")
  if not f then return nil end
  local stat = f:read("l") or ""
  f:close()
  return tonumber(stat:match("^(%d+)"))
end

local function save()
  local p = path()
  if not p or not open then return end  -- folded is the start state: nothing to keep
  gears.filesystem.make_directories(p:match("^(.*)/"))
  local Gio = require("lgi").Gio
  local ok, err = pcall(function()
    assert(Gio.File.new_for_path(p):replace_contents(fold.encode(open, own_pid()), nil, false,
      Gio.FileCreateFlags.PRIVATE, nil))
  end)
  if not ok then gears.debug.print_warning("vimado: fold: can't keep it: " .. tostring(err)) end
end

-- read once and delete: a crash later must not bring it back
local function load()
  local p = path()
  local f = p and io.open(p, "r")
  if not f then return end
  local text = f:read("a")
  f:close()
  os.remove(p)
  local got, err = fold.decode(text, own_pid())
  if got == nil then return gears.debug.print_warning("vimado: fold: ignoring " .. p .. ": " .. tostring(err)) end
  open = got
end

-- before the bars: they read is_folded() as they build
function M.setup()
  if connected then return end
  connected = true
  load()
  awesome.connect_signal("exit", function(restart) if restart then save() end end)
end

function M.is_open() return open end
function M.is_folded(id) return fold.folded(config.fold, open, id) end
function M.foldable(ids) return fold.foldable(config.fold, ids) end

function M.toggle()
  open = not open
  awesome.emit_signal("vimado::fold", open)
end

return M
