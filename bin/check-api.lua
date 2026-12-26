-- bin/check-api.lua — docs/API.md against vimado/api.lua (#817). Usage:
-- lua5.3 bin/check-api.lua [doc] (make check-api), from the checkout root.
-- Fails when a public vimado.api entry has no ### section (or a section has no
-- entry), api.version doesn't match, or a Lua block doesn't parse under 5.3.
local api = require("vimado.api")

local path = arg[1] or "docs/API.md"

local function read(p)
  local f = assert(io.open(p, "r"), "can't read " .. p)
  local lines = {}
  for line in f:lines() do lines[#lines + 1] = line end
  f:close()
  return lines
end

local lines = read(path)
local bad = 0
local function fail(fmt, ...)
  io.stderr:write("check-api: ", fmt:format(...), "\n")
  bad = bad + 1
end

-- entries that stay undocumented, with the reason
local UNDOCUMENTED = {
  ["api.check_init"] = "the settings check calls it, never user code",
  ["api.run_init"] = "vimado runs it from init, never user code",
  ["api.SIGNALS"] = "the shape functions api.on uses; their fields are the Signals section",
}

-- api.draw's primitives load lazily (vimado/draw.lua needs awesome), so name them
local LAZY = { "api.draw.canvas", "api.draw.row", "api.draw.spark", "api.draw.label" }

-- vimado.api's leaves (functions and values) and the namespaces holding them
local leaves, namespaces = {}, {}
local function walk(node, prefix)
  for k, v in pairs(node) do
    local p = prefix .. "." .. k
    if not UNDOCUMENTED[p] then
      if type(v) == "table" then
        namespaces[p] = true
        walk(v, p)
      else
        leaves[p] = true
      end
    end
  end
end
walk(api, "api")
-- M.draw is a lazy metatable: pairs finds nothing, so add its primitives
namespaces["api.draw"] = true
for _, p in ipairs(LAZY) do leaves[p] = true end

-- sections: "### api.on(name, fn)" and "#### api.draw.canvas(o)" -> entry path
local sections = {}
for n, line in ipairs(lines) do
  local name = line:match("^###+%s+(api%.[%w_%.]+)")
  if name then sections[name] = n end
end

for p in pairs(leaves) do
  if not sections[p] then fail("%s has no ### section", p) end
end
for p, n in pairs(sections) do
  if not leaves[p] and not namespaces[p] then fail("line %d: %s has no vimado.api entry", n, p) end
end

-- api.version matches M.version
local function section_body(from)
  local out = {}
  for i = from + 1, #lines do
    if lines[i]:match("^##") then break end
    out[#out + 1] = lines[i]
  end
  return table.concat(out, "\n")
end
local vn = sections["api.version"]
if vn and not section_body(vn):find('"' .. api.version .. '"', 1, true) then
  fail("api.version section doesn't name %q", api.version)
end

-- every Lua block parses under Lua 5.3
local block, start = nil, nil
for n, line in ipairs(lines) do
  if line:match("^```lua%s*$") then
    block, start = {}, n + 1
  elseif block and line:match("^```%s*$") then
    local src = table.concat(block, "\n")
    local fn, err = load(src, ("@%s:%d"):format(path, start), "t")
    if not fn then fail("Lua block at line %d doesn't parse: %s", start, err) end
    block = nil
  elseif block then
    block[#block + 1] = line
  end
end
if block then fail("unclosed Lua block at line %d", start) end

if bad > 0 then os.exit(1) end
print(("check-api: %s matches vimado.api"):format(path))
