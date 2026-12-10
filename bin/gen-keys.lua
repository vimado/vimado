-- bin/gen-keys.lua — docs/KEYBINDINGS.md's key tables from the keytables (#272).
-- Usage: lua5.3 bin/gen-keys.lua <doc> > <out> (make gen-keys / check-keys), from
-- the checkout root. Rewrites each block between
-- <!-- gen:keys:<block>:start --> and <!-- gen:keys:<block>:end -->; the prose
-- around them stays as written.
--
-- A row is one labelled key (vimado/modehint.lua leaves) or the keys sharing an
-- entry's `row`: the row's key cell, as written. Its text is the one `doc` of
-- its keys, else their labels. A sub-state with a doc or row is one key, not
-- walked. Rows keep the order the doc has them in; a new row goes last.
-- A mode's keys with a global of their own (media's XF86, Print) share one row
-- there; the global block lists them with the globals that aren't mod + a
-- normal-mode key (vimado/bindings.lua derive).
local modehint = require("vimado.modehint")
local bindings = require("vimado.bindings")
local normal = require("vimado.modes.normal")
local config = require("vimado.config")

local path = arg[1] or error("usage: lua5.3 bin/gen-keys.lua <doc>")

local function fail(msg)
  io.stderr:write("gen-keys: ", msg, "\n")
  os.exit(1)
end

-- the scratchpad leader and vimado AI's ga exist only with their knob: document
-- them with one
config.scratch = { { key = "t", cmd = "kitty" } }
config.ai = { keybinding = { config.modkey, "g" } }

-- the keytables, built on effects that do nothing
local nop = setmetatable({}, { __index = function() return function() end end })
local shared = {}
local normal_kt = normal.keytable(nop, shared)
local media_kt = require("vimado.mediamode").keytable(nop)

-- key names as the doc writes them
local DOC_KEY = { Return = "enter", BackSpace = "backspace", Tab = "tab", Escape = "esc", Print = "print",
                  Control = "ctrl", Mod1 = "alt", Mod4 = "mod" }
local function doc_key(k) return DOC_KEY[k] or k end

local function cell(s) return (s:gsub("|", "\\|")) end

-- does a row's key cell name this key? digits may be a range ({n}, 1 … 9)
local function names(text, key)
  if text:find(key, 1, true) then return true end
  return key:match("^%d$") and (text:find("{n}", 1, true) or text:find("…", 1, true) or text:find("..", 1, true))
end

-- rows: { id, text } in walk order, from leaves -> rows with one text each
local function add(rows, by, id, member)
  local r = by[id]
  if not r then
    r = { id = id, members = {} }
    by[id] = r
    rows[#rows + 1] = r
  end
  r.members[#r.members + 1] = member
end

local function text_of(r, block)
  local doc
  for _, m in ipairs(r.members) do
    if m.doc then
      if doc and doc ~= m.doc then fail(("%s: row %s has two docs"):format(block, r.id)) end
      doc = m.doc
    end
  end
  if doc then return doc end
  local seen, labels = {}, {}
  for _, m in ipairs(r.members) do
    if m.label and not seen[m.label] then
      seen[m.label] = true
      labels[#labels + 1] = m.label
    end
  end
  return table.concat(labels, " / ")
end

-- a mode block: keytable kt, its keys shown after prefix, joined by sep
local function mode_rows(block, kt, prefix, sep)
  local rows, by, system, seen = {}, {}, {}, {}
  for _, l in ipairs(modehint.leaves(kt, { rows = true })) do
    -- an alias (comma for ",") is the same entry under a second name
    if l.entry == nil or not seen[l.entry] then
      if l.entry ~= nil then seen[l.entry] = true end
      local keys = {}
      for i, k in ipairs(prefix) do keys[i] = k end
      for _, k in ipairs(l.keys) do keys[#keys + 1] = doc_key(k) end
      if type(l.entry) == "table" and type(l.entry.global) == "string" then
        system[#system + 1] = l.label
      elseif l.row then
        if not names(l.row, keys[#keys]) then
          fail(("%s: row %s doesn't name its key %s"):format(block, l.row, keys[#keys]))
        end
        add(rows, by, l.row, l)
      else
        add(rows, by, "`" .. table.concat(keys, sep) .. "`", l)
      end
    end
  end
  local out = {}
  for _, r in ipairs(rows) do out[#out + 1] = { id = cell(r.id), cells = { cell(text_of(r, block)) } } end
  if #system > 0 then
    out[#out + 1] = { id = "the keys with a global of their own",
                      cells = { "as their [global](#global-keys): " .. table.concat(system, ", ") } }
  end
  return out
end

-- a global combo as the doc writes it: "mod+Shift+#10" -> "mod+shift+1"
local function combo(global)
  local parts = {}
  for p in global:gmatch("[^+]+") do
    local k = bindings.keysym(p)
    parts[#parts + 1] = (DOC_KEY[k] or k):gsub("^(%u%l+)$", string.lower)
  end
  return table.concat(parts, "+")
end

-- the globals that aren't mod + their normal-mode key
local function global_rows()
  local entries = bindings.entries(normal_kt, normal.globals(), { { media_kt, "media" } })
  local bound, warnings = bindings.derive(entries, { modkey = "Mod4", modal = true })
  if #warnings > 0 then fail(table.concat(warnings, "; ")) end
  local rows, by = {}, {}
  for _, b in ipairs(bound) do
    if not (b.mode == "normal" and not b.path and b.global == bindings.global_of(b.keys[1])) then
      local runs
      if b.mode == "normal" then
        local keys = {}
        for i, k in ipairs(b.keys) do keys[i] = doc_key(require("vimado.modal").display(k)) end
        runs = "`" .. table.concat(keys):gsub(b.path and "%d" or "^$", "{n}") .. "`"
      else
        runs = ("[%s mode](#%s-mode)"):format(b.mode, b.mode)
      end
      b.label, b.runs = b.description, runs
      add(rows, by, b.row or ("`" .. combo(b.global) .. "`"), b)
    end
  end
  local out = {}
  for _, r in ipairs(rows) do
    local runs = r.members[1].runs
    for _, m in ipairs(r.members) do
      if m.runs ~= runs then fail(("global: row %s runs %s and %s"):format(r.id, runs, m.runs)) end
    end
    out[#out + 1] = { id = cell(r.id), cells = { runs, cell(text_of(r, "global")) } }
  end
  return out
end

local fx = nop
local BLOCKS = {
  global = { head = { "keys", "runs", "action" }, rows = global_rows },
  normal = { rows = function() return mode_rows("normal", normal_kt, {}, "") end },
  tag = { rows = function() return mode_rows("tag", normal_kt.t, { "t" }, " ") end },
  launch = { head = { "keys", "role" }, rows = function() return mode_rows("launch", normal_kt.s, { "s" }, " ") end },
  visual = { rows = function() return mode_rows("visual", require("vimado.visualmode").keytable(fx, shared), {}, "") end },
  client = { rows = function() return mode_rows("client", require("vimado.clientmode").keytable(fx), {}, "") end },
  media = { rows = function() return mode_rows("media", media_kt, {}, "") end },
  pointer = { rows = function() return mode_rows("pointer", require("vimado.pointer").keytable(), {}, "") end },
}

-- a table line's first cell, as written: "| `j` / `k` | ..." -> "`j` / `k`"
local function first_cell(line)
  local i = 3
  while true do
    local s = line:find(" | ", i, true)
    if not s then return nil end
    if line:sub(s - 1, s - 1) ~= "\\" then return line:sub(3, s - 1) end
    i = s + 1
  end
end

local function render(name, old)
  local b = BLOCKS[name] or fail("unknown block " .. name)
  local rows = b.rows()
  local order, rank = {}, {}
  for _, line in ipairs(old) do
    local id = line:match("^|") and first_cell(line)
    if id and not rank[id] then
      rank[id] = #order + 1
      order[#order + 1] = id
    end
  end
  table.sort(rows, function(x, y)
    local rx, ry = rank[x.id] or math.huge, rank[y.id] or math.huge
    if rx ~= ry then return rx < ry end
    return x.walk < y.walk
  end)
  local head = b.head or { "keys", "action" }
  local sep = {}
  for i, h in ipairs(head) do sep[i] = ("-"):rep(#h + 2) end
  local out = { "| " .. table.concat(head, " | ") .. " |", "|" .. table.concat(sep, "|") .. "|" }
  for _, r in ipairs(rows) do out[#out + 1] = "| " .. r.id .. " | " .. table.concat(r.cells, " | ") .. " |" end
  return out
end

-- give rows their walk order before render sorts them
for _, b in pairs(BLOCKS) do
  local rows = b.rows
  b.rows = function()
    local out = rows()
    for i, r in ipairs(out) do r.walk = i end
    return out
  end
end

local f = io.open(path) or fail("can't read " .. path)
local lines = {}
for line in f:lines() do lines[#lines + 1] = line end
f:close()

local out, block, old, done = {}, nil, nil, {}
for n, line in ipairs(lines) do
  local start = line:match("^<!%-%- gen:keys:([%w_-]+):start %-%->$")
  local stop = line:match("^<!%-%- gen:keys:([%w_-]+):end %-%->$")
  if start then
    if block then fail(("line %d: %s starts inside %s"):format(n, start, block)) end
    block, old = start, {}
    out[#out + 1] = line
  elseif stop then
    if stop ~= block then fail(("line %d: %s ends outside its block"):format(n, stop)) end
    for _, l in ipairs(render(block, old)) do out[#out + 1] = l end
    out[#out + 1] = line
    done[block], block = true, nil
  elseif block then
    old[#old + 1] = line
  else
    out[#out + 1] = line
  end
end
if block then fail(block .. " has no end marker") end
for name in pairs(BLOCKS) do
  if not done[name] then fail(("no <!-- gen:keys:%s:start --> block in %s"):format(name, path)) end
end
io.write(table.concat(out, "\n"), "\n")
