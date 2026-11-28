-- bin/check-components.lua — component ownership between vimado and manga (t)ui, the
-- upstream of its manga skin. Checks the vimado design system's tools/manga-components.json
-- against both snapshots' components/ dirs and the components table in the
-- docs/vimado-design snapshot's README.md (make check-components; not vimado's README). Rules: docs/vimado-design README, "Upstream sync".
--
--   lua bin/check-components.lua <manifest.json> <vimado cards> <manga cards> <docs/vimado-design README.md>
--
-- The card lists are one name per line (git ls-tree --name-only <ref>:components). Exit 1 and
-- one line per problem on drift, 0 when in sync.
local M = {}

local OWNERS = { manga = true, split = true, vimado = true }

local function set(list)
  local s = {}
  for _, v in ipairs(list) do s[v] = true end
  return s
end

-- rows of the "## Components" table, minus the Group cell
local function table_rows(readme)
  local sec = readme:match("\n## Components\n(.-)\n## ") or readme:match("\n## Components\n(.*)$")
  if not sec then return nil end
  local rows = {}
  for l in sec:gmatch("[^\n]+") do
    local rest = l:match("^| [^|]+ | (.*)$")
    if rest and not l:match("^| Group ") then rows[#rows + 1] = rest end
  end
  return rows
end

-- the bracket tag that follows `name`'s first mention outside brackets, or nil
function M.tag(rows, name)
  for _, row in ipairs(rows) do
    local depth, i, n = 0, 1, #row
    while i <= n do
      local c = row:sub(i, i)
      if c == "[" then depth = depth + 1
      elseif c == "]" then depth = depth - 1
      elseif depth == 0 and row:sub(i, i + #name - 1) == name
        and not row:sub(i - 1, i - 1):match("%w") and not row:sub(i + #name, i + #name):match("%w") then
        return row:match("%[([^%]]*)%]", i) or ""
      end
      i = i + 1
    end
  end
end

-- a tag names manga (t)ui when one of its comma/plus parts starts with a bare "m"
function M.names_manga(tag)
  for part in tag:gmatch("[^,+]+") do
    if part:match("^%s*m%s") or part:match("^%s*m%s*$") then return true end
  end
  return false
end

-- returns a list of problems (empty when in sync)
function M.check(manifest, vimado_cards, manga_cards, readme)
  local errs = {}
  local function err(fmt, ...) errs[#errs + 1] = string.format(fmt, ...) end
  local comps, not_ported = manifest.components or {}, manifest.notPorted or {}
  local exclude = set(manifest.exclude or {})
  local vimado, manga = set(vimado_cards), set(manga_cards)
  local followed = {}

  for _, card in ipairs(vimado_cards) do
    if not exclude[card] and not comps[card] then err("%s: vimado card missing from the manifest", card) end
  end
  local names = {}
  for name in pairs(comps) do names[#names + 1] = name end
  table.sort(names)
  for _, name in ipairs(names) do
    local e = comps[name]
    local up = e.upstream or {}
    if not vimado[name] then err("%s: in the manifest but not a vimado card", name) end
    if not OWNERS[e.owner] then err("%s: owner %q is not manga, split or vimado", name, tostring(e.owner)) end
    if (e.owner == "manga" or e.owner == "split") and #up == 0 then
      err("%s: owner %s needs the upstream cards it follows", name, e.owner)
    end
    for _, u in ipairs(up) do
      followed[u] = true
      if not manga[u] then err("%s: upstream card %s does not exist in manga (t)ui", name, u) end
    end
    if e.owner == "vimado" and manga[name] and not e.note then
      err("%s: owner vimado, but manga (t)ui has a card of the same name; move it upstream or add a note", name)
    end
  end
  for _, card in ipairs(manga_cards) do
    if not exclude[card] and not followed[card] and not not_ported[card] then
      err("%s: manga (t)ui card neither followed by a vimado card nor listed in notPorted", card)
    end
  end
  for card in pairs(not_ported) do
    if not manga[card] then err("%s: in notPorted but not a manga (t)ui card", card) end
    if followed[card] then err("%s: both followed and in notPorted", card) end
  end

  local rows = table_rows(readme)
  if not rows then
    err("README: no \"## Components\" table")
  else
    for _, name in ipairs(names) do
      local tag = M.tag(rows, name)
      local up = #(comps[name].upstream or {}) > 0
      if tag == nil then
        err("%s: not in the README components table", name)
      elseif M.names_manga(tag) ~= up then
        err("%s: README tag [%s] %s m, but the manifest %s upstream cards", name, tag,
          M.names_manga(tag) and "has" or "lacks", up and "lists" or "lists no")
      end
    end
  end
  table.sort(errs)
  return errs
end

local function slurp(path)
  local f = assert(io.open(path, "r"))
  local s = f:read("a")
  f:close()
  return s
end

local function lines(path)
  local out = {}
  for l in slurp(path):gmatch("[^\n]+") do out[#out + 1] = l end
  return out
end

local function main(args)
  if #args ~= 4 then
    io.stderr:write("usage: check-components.lua <manifest.json> <vimado cards> <manga cards> <README.md>\n")
    os.exit(2)
  end
  package.path = "./?.lua;" .. package.path
  local json = require("vimado.vendor.dkjson")
  local manifest, _, jerr = json.decode(slurp(args[1]))
  if not manifest then
    io.stderr:write("check-components: bad manifest JSON: ", tostring(jerr), "\n")
    os.exit(2)
  end
  local errs = M.check(manifest, lines(args[2]), lines(args[3]), slurp(args[4]))
  for _, e in ipairs(errs) do io.stderr:write("check-components: ", e, "\n") end
  if #errs > 0 then os.exit(1) end
  local n = 0
  for _ in pairs(manifest.components) do n = n + 1 end
  print(string.format("check-components: %d vimado cards match manga (t)ui ownership", n))
end

if arg and arg[0] and arg[0]:match("check%-components%.lua$") then main(arg) end
return M
