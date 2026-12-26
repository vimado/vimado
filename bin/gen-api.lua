-- bin/gen-api.lua — docs/API.md's signals table from vimado/api.lua (#817).
-- Usage: lua5.3 bin/gen-api.lua <doc> > <out> (make gen-api / check-api),
-- from the checkout root. Rewrites the block between
-- <!-- gen:api:signals:start --> and <!-- gen:api:signals:end -->; the prose
-- around it stays as written. Rows keep the order the doc has them in; a new
-- signal goes last.
local api = require("vimado.api")

local path = arg[1] or error("usage: lua5.3 bin/gen-api.lua <doc>")

local function fail(msg)
  io.stderr:write("gen-api: ", msg, "\n")
  os.exit(1)
end

-- one field as the doc writes it: `name` (note)
local function field_cell(f)
  local out = "`" .. f[1] .. "`"
  if f[2] then out = out .. " (" .. f[2] .. ")" end
  return out
end

local function render(old)
  local order, rank = {}, {}
  for _, line in ipairs(old) do
    local id = line:match("^| `(vimado::[%w_]+)`")
    if id and not rank[id] then
      rank[id] = #order + 1
      order[#order + 1] = id
    end
  end
  local rows = {}
  for name, sig in pairs(api.SIGNALS) do rows[#rows + 1] = { name = name, sig = sig } end
  table.sort(rows, function(x, y)
    local rx, ry = rank[x.name] or math.huge, rank[y.name] or math.huge
    if rx ~= ry then return rx < ry end
    return x.name < y.name
  end)
  local out = { "| Signal | When | ctx |", "|---|---|---|" }
  for _, r in ipairs(rows) do
    local fields = {}
    for i, f in ipairs(r.sig.fields) do fields[i] = field_cell(f) end
    out[#out + 1] = ("| `%s` | %s | %s |"):format(r.name, r.sig.when,
      #fields > 0 and table.concat(fields, ", ") or "none")
  end
  return out
end

local f = io.open(path) or fail("can't read " .. path)
local lines = {}
for line in f:lines() do lines[#lines + 1] = line end
f:close()

local out, block, old, done = {}, nil, nil, false
for n, line in ipairs(lines) do
  local start = line:match("^<!%-%- gen:api:([%w_-]+):start %-%->$")
  local stop = line:match("^<!%-%- gen:api:([%w_-]+):end %-%->$")
  if start then
    if block then fail(("line %d: %s starts inside %s"):format(n, start, block)) end
    if start ~= "signals" then fail(("line %d: unknown block %s"):format(n, start)) end
    block, old = start, {}
    out[#out + 1] = line
  elseif stop then
    if stop ~= block then fail(("line %d: %s ends outside its block"):format(n, stop)) end
    for _, l in ipairs(render(old)) do out[#out + 1] = l end
    out[#out + 1] = line
    block = nil
    done = true
  elseif block then
    old[#old + 1] = line
  else
    out[#out + 1] = line
  end
end
if block then fail(block .. " has no end marker") end
if not done then fail("no <!-- gen:api:signals:start --> block in " .. path) end
io.write(table.concat(out, "\n"), "\n")
