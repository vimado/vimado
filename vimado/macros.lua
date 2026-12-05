-- vimado/macros.lua — vim macros (#281): q{a-z} records the keys the modes
-- keygrabber gets, q{A-Z} appends, @{a-z} replays them through vimado/modal,
-- {n}@a n times, @@ the last one. Pure: no AwesomeWM requires.
--
-- A macro is a list of keynames (modal.keyname: "j", "Control+w", "G"),
-- kept in its own store keyed by letter: vimado's registers hold clients
-- (vimado/registers.lua), so "ap and @a don't interact. vimado/modes.lua records
-- and drives the replay; a launch pauses it until the client is placed.
--
-- A player walks a replay: a stack of frames { keys, i, left }, one per
-- nested @. A nested @b splices b on top (depth capped at MAX_DEPTH), and a
-- replay feeds at most MAX_KEYS keys in all, so `qa@aq` then @a can't hang
-- the WM: it stops at a cap like vim's maxfuncdepth.
local json = require("vimado.vendor.dkjson")

local M = {}

M.MAX_DEPTH = 10
M.MAX_KEYS = 2000
M.VERSION = 1

-- a macro register letter: "a" .. "z" records, "A" .. "Z" appends
function M.valid(letter) return type(letter) == "string" and letter:match("^%a$") ~= nil end

function M.new() return { macros = {}, last = nil } end

-- start recording into `letter` -> the recording, or nil for a bad letter
function M.record(letter)
  if not M.valid(letter) then return nil end
  return { reg = letter:lower(), append = letter:match("^%u$") ~= nil, keys = {} }
end

-- one keyname typed while recording
function M.push(rec, name) rec.keys[#rec.keys + 1] = name end

-- the recording ends: store' (the input is not changed). An append adds to
-- the register's keys; an empty plain recording clears it, as in vim.
function M.finish(store, rec)
  local macros = {}
  for k, v in pairs(store.macros) do macros[k] = v end
  local keys = {}
  if rec.append then
    for _, k in ipairs(macros[rec.reg] or {}) do keys[#keys + 1] = k end
  end
  for _, k in ipairs(rec.keys) do keys[#keys + 1] = k end
  macros[rec.reg] = #keys > 0 and keys or nil
  return { macros = macros, last = store.last }
end

-- the register @{letter} replays: "@" is the last one -> reg or nil
function M.resolve(store, letter)
  if letter == "@" then return store.last end
  if M.valid(letter) then return letter:lower() end
  return nil
end

-- the keys of register `reg`, or nil when it is empty
function M.get(store, reg) return reg and store.macros[reg] or nil end

-- store with `reg` as the last replayed (for @@)
function M.played(store, reg) return { macros = store.macros, last = reg } end

-- the chip's text while recording: "rec @a"
function M.chip(rec) return rec and ("rec @" .. rec.reg) or nil end

-- ── replay ──────────────────────────────────────────────────────────────

local function frame(keys, count)
  return { keys = keys, i = 1, left = math.max(1, count or 1) }
end

-- a player for keys replayed count times
function M.player(keys, count)
  return { stack = { frame(keys, count) }, fed = 0 }
end

-- a nested @ inside a replay: its keys go on top -> true, or nil, err past
-- the depth cap
function M.splice(p, keys, count)
  if #p.stack >= M.MAX_DEPTH then
    return nil, ("recursion deeper than %d"):format(M.MAX_DEPTH)
  end
  p.stack[#p.stack + 1] = frame(keys, count)
  return true
end

-- the next keyname to feed -> name, or nil when the replay is done, or nil,
-- err past the key budget
function M.next(p)
  while #p.stack > 0 do
    local f = p.stack[#p.stack]
    if f.i <= #f.keys then
      if p.fed >= M.MAX_KEYS then return nil, ("more than %d keys"):format(M.MAX_KEYS) end
      local name = f.keys[f.i]
      f.i = f.i + 1
      p.fed = p.fed + 1
      return name
    end
    if f.left > 1 then
      f.left, f.i = f.left - 1, 1
    else
      table.remove(p.stack)
    end
  end
  return nil
end

-- the keys fed so far, for the abort toast's "step N"
function M.step(p) return p.fed end

-- ── persistence: across awesome.restart(), dropped at logout ──────────

-- $XDG_RUNTIME_DIR/vimado/macros-<display>.json, or nil without a runtime dir
function M.path(runtime_dir, display)
  if not runtime_dir or runtime_dir == "" then return nil end
  local id = tostring(display or ""):gsub("^.*:", ""):gsub("[^%w._-]", "_")
  return ("%s/vimado/macros-%s.json"):format(runtime_dir, id)
end

-- store, pid (the writing awesome's) -> JSON text
function M.encode(store, pid)
  local macros = {}
  for reg, keys in pairs(store.macros) do macros[reg] = setmetatable(keys, { __jsontype = "array" }) end
  return json.encode({ version = M.VERSION, pid = pid, last = store.last,
                       macros = setmetatable(macros, { __jsontype = "object" }) })
end

-- text, pid (this awesome's: restart keeps it) -> store, or nil, err. A file
-- another awesome left (killed mid-restart) is refused, as docstate does.
function M.decode(text, pid)
  local t = json.decode(text or "")
  if type(t) ~= "table" then return nil, "not JSON" end
  if t.version ~= M.VERSION then return nil, "version " .. tostring(t.version) end
  if pid == nil or t.pid ~= pid then return nil, "written by another awesome" end
  local store = M.new()
  for reg, keys in pairs(type(t.macros) == "table" and t.macros or {}) do
    if type(reg) == "string" and reg:match("^%l$") and type(keys) == "table" then
      local list = {}
      for _, k in ipairs(keys) do
        if type(k) == "string" then list[#list + 1] = k end
      end
      if #list > 0 then store.macros[reg] = list end
    end
  end
  if type(t.last) == "string" and store.macros[t.last] then store.last = t.last end
  return store
end

return M
