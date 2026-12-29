-- vimado/fold.lua — the monitoring widgets folded (#326): a folded widget is
-- one lower-case letter and its value, polled less often; the toggle (the
-- group's ▾ / ›, or Zf) opens every widget, and the open flag survives
-- awesome.restart(). The `fold` knob says which widgets fold. Pure;
-- vimado/folder.lua holds the flag at runtime.
local idiv = require("vimado.luacompat").idiv
local json = require("vimado.vendor.dkjson")

local M = {}

M.VERSION = 1
-- a folded widget's poll interval is its own times this: a value that small
-- need not be fresh to the second
M.SLOW = 3

local function sorted_keys(t)
  local ks = {}
  for k in pairs(t) do ks[#ks + 1] = k end
  table.sort(ks)
  return ks
end

-- the widgets that fold: sysmon's cells, volume, battery
M.IDS = { cpu = true, mem = true, gpu = true, net = true, vol = true, bat = true }

-- over: the user's `fold` part (unknown keys), cfg: the merged one ->
-- nil, or the error naming the key
function M.check(over, cfg)
  for _, k in ipairs(sorted_keys(over or {})) do
    if not M.IDS[k] then
      return ("unknown key 'fold.%s' (one of: %s)"):format(k, table.concat(sorted_keys(M.IDS), ", "))
    end
  end
  for _, k in ipairs(sorted_keys(cfg)) do
    if type(cfg[k]) ~= "boolean" then return ("'fold.%s' must be a boolean"):format(k) end
  end
end

-- defaults: the `fold` knob; open: the toggle's flag
function M.folded(defaults, open, id)
  return not open and defaults[id] == true
end

-- whether the toggle means anything for a group of ids
function M.foldable(defaults, ids)
  for _, id in ipairs(ids) do
    if defaults[id] then return true end
  end
  return false
end

function M.label(id, folded)
  return folded and id:sub(1, 1):lower() or id:upper()
end

-- a folded value in at most 3 characters, so two letter + value pairs fit
-- the 32px gutter: a rate moves up a unit ("512B" -> "0K", "1023K" -> "0M"),
-- a full charging battery drops its "+", anything else is cut
local UNITS = { B = "K", K = "M", M = "G" }
function M.short(text)
  text = tostring(text)
  local n, unit = text:match("^(%d+)([BKMG])$")
  while n and #text > 3 and UNITS[unit] do
    n, unit = tostring(idiv(tonumber(n), 1024)), UNITS[unit]
    text = n .. unit
  end
  if #text > 3 then text = text:gsub("^%+", "") end
  return text:sub(1, 3)
end

function M.interval(base, folded)
  return folded and base * M.SLOW or base
end

-- the vertical gutter's rows: consecutive folded widgets two to a row, an
-- open one on a row of its own (.wm-aux-sys.is-folded: a 2-column grid).
-- single: folded ones a row each too (M.single)
function M.rows(ids, is_folded, single)
  local rows, half = {}, nil
  for _, id in ipairs(ids) do
    if single or not is_folded(id) then
      half = nil
      rows[#rows + 1] = { id }
    elseif half then
      half[2] = id
      half = nil
    else
      half = { id }
      rows[#rows + 1] = half
    end
  end
  return rows
end

-- the widest pair the gutter meets, as folded cells print it
M.PAIR = { { "g", "99" }, { "n", "99K" } }

-- whether folded widgets go one to a row: nahui's mono is wider than manga's,
-- and a pair of `pair` px would wrap in the 32px gutter's `room`. manga keeps
-- the grid: its narrow mono fits what the widgets really show.
function M.single(skin, room, pair) return skin == "nahui" and pair > room end

-- ── persistence: across awesome.restart(), dropped at logout ──────────

-- $XDG_RUNTIME_DIR/vimado/fold-<display>.json, or nil without a runtime dir
function M.path(runtime_dir, display)
  if not runtime_dir or runtime_dir == "" then return nil end
  local id = tostring(display or ""):gsub("^.*:", ""):gsub("[^%w._-]", "_")
  return ("%s/vimado/fold-%s.json"):format(runtime_dir, id)
end

function M.encode(open, pid)
  return json.encode({ version = M.VERSION, pid = pid, open = open == true })
end

-- text, pid (this awesome's: restart keeps it) -> open, or nil, err. A file
-- another awesome left (killed mid-restart) is refused, as vimado/docstate does.
function M.decode(text, pid)
  local t = json.decode(text or "")
  if type(t) ~= "table" then return nil, "not JSON" end
  if t.version ~= M.VERSION then return nil, "version " .. tostring(t.version) end
  if pid == nil or t.pid ~= pid then return nil, "written by another awesome" end
  if type(t.open) ~= "boolean" then return nil, "open must be a boolean" end
  return t.open
end

return M
