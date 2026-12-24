-- vimado/docstate.lua — the document kept across awesome.restart() (#225, ADR
-- 0015). awesome rebuilds tags from config and retags clients by
-- _NET_WM_DESKTOP, which would fold every screen onto its one starting line;
-- vimado/liner.lua writes this state on exit (restart) and reads it back once.
-- Pure: no AwesomeWM requires.
--
-- state = { version = 2, pid = awesome's pid, screens = { [screen index] = {
--   selected = line index, viewed = { line index, ... }, zen = boolean?,
--   lines = { { name = string?, layout = awesome layout name?, mwfact = number?,
--               nmaster = integer?, pinned = true?, zen = boolean?, ink = string?, fold = integer?,
--               closed = true?, windows = { X id, ... }, stashed = { X id, ... }? }, ... } } },
--   marks = { [letter] = X id }?, marked = { X id, ... }? }
-- zen (#331, optional so version 2 files still read): a screen's the global
-- flag, a line's its own (scope line); vimado/zen.lua reads them. ink (#229,
-- optional too): the line's paragraph ink, nil for global_ink. fold / closed
-- (#231, optional too): a line's fold id and whether it is closed (vimado/linefold).
-- stashed (#736, optional too): its floating clients ^W z hid (vimado/floater).
-- marks / marked (#806, optional too): the session's letter marks (vimado/marks)
-- and the clients flagged marked (c.marked), both top level: a client kept on
-- several lines is one entry each, not one per line. vimado/liner.lua writes
-- them, vimado/modes/cmd.lua applies them at startup, dropping a letter or flag
-- whose client went during the restart (M.keep). On somewm a Wayland client's
-- raw window is 0, but the id here is compat.client_id (its c.id, #409).
--
-- The pid ties the file to the awesome that wrote it: restart execs in
-- place, so only that process reads it back. A file left behind (the new
-- rc.lua erred before reading it, a test display killed mid-restart) is
-- refused by the next awesome on that display, which reuses window ids.
local luacompat = require("vimado.luacompat")
local json = require("vimado.vendor.dkjson")

local M = {}

M.VERSION = 2

-- where the state lives: the runtime dir (per user, 0700, gone at logout),
-- one file per display; nil without a runtime dir
function M.path(runtime_dir, display)
  if not runtime_dir or runtime_dir == "" then return nil end
  local id = tostring(display or ""):gsub("^.*:", ""):gsub("[^%w._-]", "_")
  return ("%s/vimado/document-%s.json"):format(runtime_dir, id)
end

local function array(t) return setmetatable(t, { __jsontype = "array" }) end

-- screens: { [index] = { selected = i, viewed = { i, ... }?, zen?, lines = { { name?,
-- layout?, mwfact?, nmaster?, pinned?, zen?, fold?, closed?, windows } } } }, pid: the writing awesome's
-- -> the JSON text
function M.encode(screens, pid, marks, marked)
  local out = { version = M.VERSION, pid = pid, screens = {} }
  if marks and next(marks) then
    local m = {}
    for letter, id in pairs(marks) do m[letter] = id end
    out.marks = m
  end
  if marked and #marked > 0 then
    local md = {}
    for k, id in ipairs(marked) do md[k] = id end
    out.marked = array(md)
  end
  for si, s in pairs(screens) do
    local lines = {}
    for i, l in ipairs(s.lines) do
      local ws = {}
      for k, id in ipairs(l.windows or {}) do ws[k] = id end
      local st
      if l.stashed and #l.stashed > 0 then
        st = {}
        for k, id in ipairs(l.stashed) do st[k] = id end
        st = array(st)
      end
      lines[i] = { name = l.name, layout = l.layout, mwfact = l.mwfact, nmaster = l.nmaster,
                   pinned = l.pinned or nil, zen = l.zen, ink = l.ink, fold = l.fold, closed = l.closed or nil,
                   windows = array(ws), stashed = st }
    end
    local viewed = {}
    for k, i in ipairs(s.viewed or { s.selected }) do viewed[k] = i end
    out.screens[tostring(si)] = { selected = s.selected, viewed = array(viewed), zen = s.zen, lines = lines }
  end
  return json.encode(out)
end

-- an X id as JSON keeps it: an integer (5.3) or a whole number (LuaJIT)
local function is_id(id)
  return luacompat.math_type(id) == "integer" or (type(id) == "number" and id % 1 == 0)
end

local function valid_line(l)
  if type(l) ~= "table" then return false end
  if l.name ~= nil and type(l.name) ~= "string" then return false end
  if l.layout ~= nil and type(l.layout) ~= "string" then return false end
  if l.mwfact ~= nil and (type(l.mwfact) ~= "number" or l.mwfact <= 0 or l.mwfact >= 1) then return false end
  if l.nmaster ~= nil and (type(l.nmaster) ~= "number" or l.nmaster < 0 or l.nmaster % 1 ~= 0) then return false end
  if l.pinned ~= nil and type(l.pinned) ~= "boolean" then return false end
  if l.zen ~= nil and type(l.zen) ~= "boolean" then return false end
  if l.ink ~= nil and type(l.ink) ~= "string" then return false end
  if l.fold ~= nil and (type(l.fold) ~= "number" or l.fold < 1 or l.fold % 1 ~= 0) then return false end
  if l.closed ~= nil and type(l.closed) ~= "boolean" then return false end
  local function ids(list)
    if type(list) ~= "table" then return false end
    for _, id in ipairs(list) do
      if not is_id(id) then return false end
    end
    return true
  end
  if not ids(l.windows) then return false end
  if l.stashed ~= nil and not ids(l.stashed) then return false end
  return true
end

-- the JSON text, this awesome's pid -> screens (as encode takes them, by
-- numeric index), or nil and why. Anything off-shape is refused whole: a
-- half-restored document is worse than starting on one line.
function M.decode(text, pid)
  local t, _, err = json.decode(text or "")
  if type(t) ~= "table" then return nil, "not JSON: " .. tostring(err) end
  if t.version ~= M.VERSION then return nil, "version " .. tostring(t.version) end
  if pid ~= nil and t.pid ~= pid then
    return nil, ("written by another awesome (pid %s, this is %s)"):format(tostring(t.pid), tostring(pid))
  end
  if type(t.screens) ~= "table" then return nil, "no screens" end
  local marks, marked
  if t.marks ~= nil then
    if type(t.marks) ~= "table" then return nil, "bad marks" end
    for letter, id in pairs(t.marks) do
      if type(letter) ~= "string" or not letter:match("^%l$") then return nil, "bad mark letter" end
      if not is_id(id) then return nil, "bad mark id" end
    end
    marks = t.marks
  end
  if t.marked ~= nil then
    if type(t.marked) ~= "table" then return nil, "bad marked" end
    for _, id in ipairs(t.marked) do
      if not is_id(id) then return nil, "bad marked id" end
    end
    marked = t.marked
  end
  local out = {}
  for k, s in pairs(t.screens) do
    local si = tonumber(k)
    if not si or type(s) ~= "table" or type(s.lines) ~= "table" or #s.lines == 0
      or (s.zen ~= nil and type(s.zen) ~= "boolean") then
      return nil, "bad screen " .. tostring(k)
    end
    for _, l in ipairs(s.lines) do
      if not valid_line(l) then return nil, "bad line on screen " .. tostring(k) end
    end
    local sel = tonumber(s.selected)
    sel = (sel and sel >= 1 and sel <= #s.lines) and math.floor(sel) or 1
    local viewed = {}
    for _, i in ipairs(type(s.viewed) == "table" and s.viewed or {}) do
      if type(i) == "number" and i % 1 == 0 and i >= 1 and i <= #s.lines then viewed[#viewed + 1] = i end
    end
    out[si] = { selected = sel, viewed = #viewed > 0 and viewed or { sel }, zen = s.zen, lines = s.lines }
  end
  return out, nil, { marks = marks, marked = marked }
end

-- marks / marked -> only those whose client is still there (#806): `alive` is
-- a set of the ids managed at startup. A letter or a flag whose client went
-- during the restart is dropped.
function M.keep(marks, marked, alive)
  local ms
  for letter, id in pairs(marks or {}) do
    if alive[id] then
      ms = ms or {}
      ms[letter] = id
    end
  end
  local md
  for _, id in ipairs(marked or {}) do
    if alive[id] then
      md = md or {}
      md[#md + 1] = id
    end
  end
  return ms, md
end

-- a layout of `list` (awesome layout objects) by its awesome name, as save
-- stores it (t.layout.name: "fairv", not vimado's config name "fair"), or nil
function M.find_layout(list, name)
  if not name then return nil end
  for _, l in ipairs(list) do if l.name == name then return l end end
  return nil
end

-- keep at most `max` lines a screen (max_lines may have shrunk, or the file
-- holds more): the selected / viewed lines past it go to the first ->
-- how many lines went
function M.cap(screens, max)
  local dropped = 0
  for _, s in pairs(screens) do
    while #s.lines > max do
      table.remove(s.lines)
      dropped = dropped + 1
    end
    if s.selected > #s.lines then s.selected = 1 end
    local viewed = {}
    for _, i in ipairs(s.viewed or {}) do if i <= #s.lines then viewed[#viewed + 1] = i end end
    s.viewed = #viewed > 0 and viewed or { s.selected }
  end
  return dropped
end

-- screens -> { [window id] = { screen = index, lines = { line index, ... }, stashed = true? } }:
-- where each client goes back to (a yanked client is on several lines), and
-- whether ^W z had it hidden
function M.index(screens)
  local out = {}
  for si, s in pairs(screens) do
    for i, l in ipairs(s.lines) do
      for _, id in ipairs(l.windows) do
        local e = out[id]
        if not e then e = { screen = si, lines = {} }; out[id] = e end
        if e.screen == si then e.lines[#e.lines + 1] = i end
      end
      for _, id in ipairs(l.stashed or {}) do
        if out[id] and out[id].screen == si then out[id].stashed = true end
      end
    end
  end
  return out
end

return M
