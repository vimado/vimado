-- vimado/adr.lua — the ADRs (the orphan branch `docs/adr`) as `help adr` rows (#821):
-- the branch's file names, the YAML front matter's status, the `# N. ...` heading and
-- title matching. Pure; vimado/adrscan.lua runs git, vimado/rowsrc.lua builds the rows,
-- vimado/modes/cmd.lua opens one. No status when the branch predates the front matter.
local M = {}

-- the branch's file names (`git ls-tree --name-only`, git's order): `0012-slug.md`
-- -> { n (12), num ("0012"), slug, file, title }; the title starts as the slug
function M.names(text)
  local out, seen = {}, {}
  for name in (text or ""):gmatch("[^\r\n]+") do
    local num, slug = name:match("^(%d+)%-(.+)%.md$")
    if num and not seen[num] then
      seen[num] = true
      out[#out + 1] = { n = tonumber(num), num = num, slug = slug, file = name,
        title = slug:gsub("%-", " ") }
    end
  end
  return out
end

-- the `git grep -n -E -e '^status:' -e '^# ' <ref>` lines (`<ref>:<file>:<line>:<text>`):
-- fills in each ADR's `status` (the front matter, nil when there is none) and its real
-- `title` (the first `# N. ...` heading). The first line of each kind wins, so a `# `
-- comment later in the body never becomes the title. Files and refs we didn't ask for
-- are ignored.
function M.annotate(adrs, out, ref)
  local by, got = {}, {}
  for _, a in ipairs(adrs or {}) do by[a.file] = a end
  local prefix = (ref or "") .. ":"
  for line in (out or ""):gmatch("[^\r\n]+") do
    if line:sub(1, #prefix) == prefix then
      local file, text = line:sub(#prefix + 1):match("^([^:]+):%d+:(.*)$")
      local a = file and by[file]
      if a then
        local status = text:match("^status:%s*(%S.*)$")
        if status then
          if not got[file] then got[file] = {} end
          if not got[file].status then got[file].status = true; a.status = (status:gsub("%s+$", "")) end
        else
          local h = text:match("^#%s+(.*)$")
          if h then
            if not got[file] then got[file] = {} end
            if not got[file].title then got[file].title = true; a.title = (h:gsub("^%d+[%.%)]%s*", "")) end
          end
        end
      end
    end
  end
  return adrs
end

local function words(s)
  local w = {}
  for x in (s or ""):gmatch("%S+") do w[#w + 1] = x end
  return w
end

-- `help adr [what]` -> the matching ADRs, in git's order. No words: every one.
-- A number (`12`, `0012`): the one numbered 12. Title words: every ADR whose
-- number and title hold each word (case-insensitive substring), as heading does.
function M.match(adrs, what)
  local ws = words(what)
  if #ws == 0 then
    local out = {}
    for i, a in ipairs(adrs or {}) do out[i] = a end
    return out
  end
  if #ws == 1 and ws[1]:match("^%d+$") then
    local n = tonumber(ws[1])
    for _, a in ipairs(adrs or {}) do if a.n == n then return { a } end end
    return {}
  end
  local out = {}
  for _, a in ipairs(adrs or {}) do
    local hay = (a.num .. " " .. (a.title or a.slug or "")):lower()
    local ok = true
    for _, w in ipairs(ws) do
      if not hay:find(w:lower(), 1, true) then ok = false break end
    end
    if ok then out[#out + 1] = a end
  end
  return out
end

-- the ADR text without its leading YAML front matter block, for the viewer: the
-- status is read into the record (M.annotate), not shown with the body.
function M.body(text)
  local s = text or ""
  local lines = {}
  for line in (s .. "\n"):gmatch("(.-)\r?\n") do lines[#lines + 1] = line end
  if lines[1] ~= "---" then return s end
  local close
  for i = 2, #lines do
    if lines[i] == "---" or lines[i] == "..." then close = i; break end
  end
  if not close then return s end
  local from = close + 1
  while lines[from] == "" do from = from + 1 end
  local out = {}
  for i = from, #lines do out[#out + 1] = lines[i] end
  return table.concat(out, "\n")
end

return M
