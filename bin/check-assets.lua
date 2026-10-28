-- bin/check-assets.lua — every font family tokens.json names is shipped (with a licence
-- file) in fonts/ or listed in docs/ASSETS.md. tokens.json on stdin (make check-assets).
-- Only the first name of each type.families entry counts; the generic fallbacks after it don't.
package.path = "./?.lua;" .. package.path
local json = require("vimado.vendor.dkjson")

local function norm(s) return (s:lower():gsub("[^%w]", "")) end

local function lines(cmd)
  local out = {}
  local p = assert(io.popen(cmd))
  for l in p:lines() do out[#out + 1] = l end
  p:close()
  return out
end

local tokens, _, err = json.decode(io.read("a"))
if not tokens then error("check-assets: tokens.json: " .. tostring(err)) end

-- fonts/<family>-... (normalised: "Inter Tight" -> intertight, darumadrop-one-v14 -> darumadroponev14)
local files = lines("ls fonts")
local function shipped(key)
  for _, f in ipairs(files) do
    if norm(f):sub(1, #key) == key and f:match("%.[ot]tf$") then return true end
  end
end
local function licensed(key)
  for _, f in ipairs(files) do
    if norm(f):sub(1, #key) == key and (f:match("OFL") or f:match("LICEN[SC]E")) then return true end
  end
end

-- first cell of each docs/ASSETS.md table row
local listed = {}
for l in assert(io.open("docs/ASSETS.md")):lines() do
  local cell = l:match("^|%s*([^|]-)%s*|")
  if cell then listed[norm(cell)] = true end
end

local names = {}
for id, stack in pairs(tokens.type.families) do
  local first = stack:match("^%s*[\"']?([^\"',]+)")
  names[#names + 1] = { id = id, name = first:gsub("%s+$", "") }
end
table.sort(names, function(a, b) return a.id < b.id end)

local bad = 0
for _, n in ipairs(names) do
  local key = norm(n.name)
  if shipped(key) then
    if not licensed(key) then
      bad = bad + 1
      io.stderr:write(("check-assets: %s (%s): shipped in fonts/ without a licence file\n"):format(n.name, n.id))
    end
  elseif not listed[key] then
    bad = bad + 1
    io.stderr:write(("check-assets: %s (%s): not in fonts/ and not in docs/ASSETS.md\n"):format(n.name, n.id))
  end
end
if bad > 0 then os.exit(1) end
print(("check-assets: %d families shipped or listed"):format(#names))
