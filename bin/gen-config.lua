-- bin/gen-config.lua — docs/CONFIG.md's knob reference from vimado/knobs.lua (#815).
-- Usage: lua5.3 bin/gen-config.lua <doc> > <out> (make gen-config / check-config),
-- from the checkout root. Rewrites the blocks between <!-- gen:config:<block>:start -->
-- and <!-- gen:config:<block>:end -->: `knobs` (one ### section per knob) and
-- `retired` (old names). The prose around them stays as written.
--
-- Descriptions come from vimado/knobs.lua; defaults, value lists and types from the
-- code it points at (vimado/knobref.lua). An entry that points at nothing, or a guide
-- link to an anchor its doc doesn't have, is an error.
local ref = require("vimado.knobref")
local settings = require("vimado.settings")

local function fail(msg)
  io.stderr:write("gen-config: ", msg, "\n")
  os.exit(1)
end

local function read_lines(path)
  local f = io.open(path) or fail("can't read " .. path)
  local lines = {}
  for line in f:lines() do lines[#lines + 1] = line end
  f:close()
  return lines
end

-- ── Lua values as config.lua writes them ─────────────────────────────────

local function num(v)
  if math.type(v) == "integer" or v % 1 == 0 then return ("%d"):format(v) end
  local short = ("%.4g"):format(v)
  if tonumber(short) == v then return short end
  for d = 2, 12 do
    local n = v * d
    if math.abs(n - math.floor(n + 0.5)) < 1e-9 then return ("%d/%d"):format(math.floor(n + 0.5), d) end
  end
  return tostring(v)
end

local function lua(v)
  if type(v) == "number" then return num(v) end
  if type(v) == "string" then return '"' .. v:gsub('[\\"]', "\\%0") .. '"' end
  if type(v) ~= "table" then return tostring(v) end
  local parts = {}
  if v[1] ~= nil then
    for i, x in ipairs(v) do parts[i] = lua(x) end
  else
    for _, k in ipairs(ref.sorted(v)) do
      local key = k:match("^[%a_][%w_]*$") and k or "[" .. lua(k) .. "]"
      parts[#parts + 1] = key .. " = " .. lua(v[k])
    end
  end
  if #parts == 0 then return "{}" end
  return "{ " .. table.concat(parts, ", ") .. " }"
end

local function code(s) return "`" .. s .. "`" end

local function each(list, fn)
  local out = {}
  for i, x in ipairs(list) do out[i] = fn(x) end
  return table.concat(out, ", ")
end

local function strings(v) return each(ref.names(v), function(s) return code(lua(s)) end) end

-- accepted keys; a set that holds their types (client_rules' properties) shows them
local function key_names(v)
  local set = ref.resolve(v)
  return each(ref.names(v), function(k)
    return code(k) .. (type(set[k]) == "string" and set[k] ~= k and " (" .. set[k] .. ")" or "")
  end)
end

-- ── a node's cells ───────────────────────────────────────────────────────

local function bounds(n)
  if n.min and n.max then return ", " .. num(n.min) .. " to " .. num(n.max) end
  if n.min then return ", " .. num(n.min) .. " or more" end
  if n.max then return ", up to " .. num(n.max) end
  return ""
end

-- ── lists ────────────────────────────────────────────────────────────────

-- A list two places of one entry would spell out is written once, in the entry's
-- bullets (#828). entry() sets `use(kind, field, text)`: the text, or nil where
-- the place has to point up at it instead. `field` is nil for the entry's own.
local use

local function listed(kind, field, text)
  local s = use(kind, field, text)
  return s and kind .. ": " .. s or kind .. ": listed above"
end

-- is `default` every id of `items`, in any order?
local function all_of(default, items)
  if type(default) ~= "table" or #default ~= #items then return false end
  local have = {}
  for _, x in ipairs(default) do have[x] = true end
  for _, x in ipairs(items) do
    if not have[x] then return false end
  end
  return true
end

local function items_text(n)
  -- the default already spells them
  if all_of(n.default, ref.names(n.entry.items)) then return "the ids in the default" end
  return strings(n.entry.items)
end

-- do the node's field rows already name every key it accepts?
local function has_rows(n)
  local have = {}
  for _, c in ipairs(n.children) do have[c.name] = true end
  for _, k in ipairs(ref.names(n.entry.names)) do
    if not have[k] then return false end
  end
  return true
end

-- field: in a field table, which lists a string's values in place of the word
local function type_text(n, field)
  local e, out = n.entry, {}
  for i, t in ipairs(n.types) do
    if t == "true" or t == "false" then t = code(t)
    elseif t == "list" then t = "list" .. (e.of and " of " .. e.of or "")
    elseif t == "string" and field and e.values then t = use("Values", field, strings(e.values)) or "one of the values above"
    elseif t == "string" and e.form then t = "string (" .. e.form .. ")"
    elseif n.types[i] == "number" or n.types[i] == "whole number" then t = t .. bounds(n) end
    out[i] = t
  end
  return table.concat(out, " or ")
end

local function default_text(n)
  if n.default ~= nil then return code(lua(n.default)) end
  return n.entry.required and "required" or "unset"
end

local function sentence(s) return s:sub(1, 1):upper() .. s:sub(2) end

local function what(parent, n, field)
  local e = n.entry
  local role = ref.role(parent, n)
  local s = (role and sentence(role) .. ". " or "") .. e.text
  if e.names and not has_rows(n) then s = s .. " " .. listed("Keys", field, key_names(e.names)) .. "." end
  if e.items then s = s .. " " .. listed("Items", field, items_text(n)) .. "." end
  if e.unset then s = s .. " Unset: " .. e.unset .. "." end
  return s
end

local function cell(s) return (s:gsub("|", "\\|")) end

-- field names are relative to their knob: `at.day`, `[].class`, `<name>.key`
local function rows(knob, parent, out)
  for _, n in ipairs(parent.children) do
    -- a table whose keys have rows of their own doesn't repeat their defaults
    local d = #n.children > 0 and type(n.default) == "table" and next(n.default) ~= nil and n.default[1] == nil
      and "below" or default_text(n)
    local field = code((n.label:sub(#knob + 1):gsub("^%.", "")))
    out[#out + 1] = ("| %s | %s | %s | %s |"):format(field, cell(type_text(n, field)), cell(d), cell(what(parent, n, field)))
    rows(knob, n, out)
  end
end

-- ── guide links ──────────────────────────────────────────────────────────

local anchors = {} -- doc -> anchor -> link text: the doc's title, then the heading it lands under
local function anchors_of(doc)
  if anchors[doc] then return anchors[doc] end
  local out, fenced, heading, title = {}, false, nil, nil
  local alone = {} -- anchors on their own line, waiting for the heading below
  for _, line in ipairs(read_lines("docs/" .. doc)) do
    if line:match("^%s*```") then fenced = not fenced end
    local h = not fenced and line:match("^#+%s+(.-)%s*$")
    if h then
      title = title or line:match("^#%s+(.-)%s*$")
      heading = h
      out[h:lower():gsub("[^%w%s_-]", ""):gsub("%s", "-")] = h
      for _, id in ipairs(alone) do out[id] = h end
      alone = {}
    end
    local only = line:match('^%s*<a id="([^"]+)"></a>%s*$')
    if only then
      alone[#alone + 1] = only
    else
      for id in line:gmatch('<a id="([^"]+)"></a>') do out[id] = heading end
      if not h and line:match("%S") then
        for _, id in ipairs(alone) do out[id] = heading end
        alone = {}
      end
    end
  end
  if not title then fail(("docs/%s has no # title"):format(doc)) end
  for id, h in pairs(out) do out[id] = h == title and title or title .. ": " .. h end
  anchors[doc] = out
  return out
end

local function guide(n)
  local g = n.entry.guide or fail(("'%s' has no guide"):format(n.name))
  local doc, id = g:match("^([%w_]+%.md)#(.+)$")
  if not doc then doc, id = "CUSTOMIZING.md", g end
  local text = anchors_of(doc)[id] or fail(("'%s': docs/%s has no anchor #%s"):format(n.name, doc, id))
  return ("[%s](%s#%s)"):format(text, doc, id)
end

-- ── blocks ───────────────────────────────────────────────────────────────

local BLOCKS = {}

function BLOCKS.knobs()
  local ok, nodes = pcall(ref.nodes)
  if not ok then fail(nodes) end
  local out = {}
  local function add(fmt, ...) out[#out + 1] = select("#", ...) > 0 and fmt:format(...) or fmt end
  local function entry(n)
    local e = n.entry
    add("")
    add("### %s", n.name)
    add("")
    add("%s", e.text)
    add("")
    add("- Type: %s", type_text(n))
    if e.values then add("- Values: %s", use("Values", nil, strings(e.values))) end
    if e.items then add("- Items: %s", use("Items", nil, items_text(n))) end
    if e.names and not has_rows(n) then add("- Keys: %s", use("Keys", nil, key_names(e.names))) end
    local per_field = type(n.default) == "table" and n.default[1] == nil and #n.children > 0 and #lua(n.default) > 60
    if per_field then add("- Default: per field, below")
    else add("- Default: %s%s", default_text(n), e.unset and " (" .. e.unset .. ")" or "") end
    add("- Restart: %s", settings.LIVE[n.name] and "not needed over MCP (`vimado_config_apply`)" or "needed")
    add("- Guide: %s", guide(n))
    if #n.children > 0 then
      add("")
      add("| field | type | default | what |")
      add("|---|---|---|---|")
      rows(n.name, n, out)
    end
  end
  for _, n in ipairs(nodes) do
    -- once to see which lists repeat, then again with each written once
    local seen, shared = {}, {}
    use = function(kind, field, text)
      local s = seen[text]
      if not s then
        s = { kind = kind, text = text, fields = {}, times = 0 }
        seen[text], shared[#shared + 1] = s, s
      end
      s.times = s.times + 1
      s.fields[#s.fields + 1] = field
      s.own = s.own or field == nil
      return text
    end
    local mark = #out
    entry(n)
    for i = #out, mark + 1, -1 do out[i] = nil end
    use = function(_, field, text)
      if field == nil or seen[text].times < 2 then return text end
    end
    entry(n)
    -- a repeated list the entry's own bullets don't have gets one, under Type
    local at = mark + 6
    for _, s in ipairs(shared) do
      if s.times > 1 and not s.own then
        at = at + 1
        table.insert(out, at, ("- %s of %s: %s"):format(s.kind, table.concat(s.fields, ", "), s.text))
      end
    end
  end
  add("")
  return out
end

function BLOCKS.retired()
  local out = { "| old | now |", "|---|---|" }
  for _, k in ipairs(ref.sorted(settings.ALIASES)) do
    out[#out + 1] = ("| `%s` | renamed: [`%s`](#%s) |"):format(k, settings.ALIASES[k], settings.ALIASES[k])
  end
  for _, id in ipairs(ref.sorted(settings.THEME_ALIASES)) do
    out[#out + 1] = ('| `theme = "%s"` | renamed: `"%s"` |'):format(id, settings.THEME_ALIASES[id])
  end
  for _, k in ipairs(ref.sorted(settings.DEPRECATED)) do
    out[#out + 1] = ("| `%s` | ignored: %s |"):format(k, settings.DEPRECATED_WHY[k])
  end
  return out
end

local path = arg[1] or error("usage: lua5.3 bin/gen-config.lua <doc>")
local out, block, done = {}, nil, {}
for n, line in ipairs(read_lines(path)) do
  local start = line:match("^<!%-%- gen:config:([%w_-]+):start %-%->$")
  local stop = line:match("^<!%-%- gen:config:([%w_-]+):end %-%->$")
  if start then
    if block then fail(("line %d: %s starts inside %s"):format(n, start, block)) end
    if not BLOCKS[start] then fail(("line %d: unknown block %q"):format(n, start)) end
    block = start
    out[#out + 1] = line
  elseif stop then
    if stop ~= block then fail(("line %d: %s ends outside its block"):format(n, stop)) end
    for _, l in ipairs(BLOCKS[block]()) do out[#out + 1] = l end
    out[#out + 1] = line
    done[block], block = true, nil
  elseif not block then
    out[#out + 1] = line
  end
end
if block then fail(block .. " has no end marker") end
for name in pairs(BLOCKS) do
  if not done[name] then fail(("no <!-- gen:config:%s:start --> block in %s"):format(name, path)) end
end
io.write(table.concat(out, "\n"), "\n")
