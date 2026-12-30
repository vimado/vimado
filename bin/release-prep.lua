-- bin/release-prep.lua — the file edits of a release, steps 3 and 7 of docs/MAINTAINING.md "Releases"
-- (make release-prep, make release-next). It writes vimado/version.lua, CHANGELOG.md and
-- packaging/arch/PKGBUILD, and nothing else: no commit, no tag, no push.
--
--   lua bin/release-prep.lua release X.Y.Z YYYY-MM-DD   -- step 3: X.Y.Z without -dev, Unreleased dated
--   lua bin/release-prep.lua next X.Y.Z                 -- step 7: X.Y.Z-dev, a new Unreleased
--
-- Run from the checkout's root. Exit 1 with one line on stderr when it refuses; then no file changed.
local M = {}

M.VERSION = "vimado/version.lua"
M.CHANGELOG = "CHANGELOG.md"
M.PKGBUILD = "packaging/arch/PKGBUILD"

-- "X.Y.Z" -> { X, Y, Z } as numbers, or nil
function M.parse(v)
  if type(v) ~= "string" then return nil end
  local a, b, c = v:match("^(%d+)%.(%d+)%.(%d+)$")
  if not a then return nil end
  return { tonumber(a), tonumber(b), tonumber(c) }
end

-- -1, 0 or 1, as SemVer orders two X.Y.Z
function M.cmp(x, y)
  local p, q = assert(M.parse(x)), assert(M.parse(y))
  for i = 1, 3 do
    if p[i] ~= q[i] then return p[i] < q[i] and -1 or 1 end
  end
  return 0
end

-- a real calendar day as YYYY-MM-DD
function M.is_date(d)
  local y, m, day = (d or ""):match("^(%d%d%d%d)%-(%d%d)%-(%d%d)$")
  if not y then return false end
  y, m, day = tonumber(y), tonumber(m), tonumber(day)
  if m < 1 or m > 12 or day < 1 then return false end
  local leap = (y % 4 == 0 and y % 100 ~= 0) or y % 400 == 0
  local days = { 31, leap and 29 or 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31 }
  return day <= days[m]
end

-- the version in version.lua's source: the one `return "..."` line bin/vimado --version reads
function M.current(src)
  local n, found = 0, nil
  for line in src:gmatch("[^\n]+") do
    local v = line:match('^return "(.*)"$')
    if v then n, found = n + 1, v end
  end
  if n ~= 1 then return nil end
  return found
end

local function set_version(src, v)
  local out, n = src:gsub('\nreturn "[^"\n]*"', '\nreturn "' .. v .. '"', 1)
  if n == 0 then out, n = src:gsub('^return "[^"\n]*"', 'return "' .. v .. '"', 1) end
  assert(n == 1)
  return out
end

-- the PKGBUILD with pkgver=v and pkgrel=1, or nil, why
local function set_pkg(src, v)
  local out, a = src:gsub("\npkgver=[^\n]*", "\npkgver=" .. v, 1)
  if a == 0 then return nil, M.PKGBUILD .. " has no pkgver= line" end
  local b
  out, b = out:gsub("\npkgrel=[^\n]*", "\npkgrel=1", 1)
  if b == 0 then return nil, M.PKGBUILD .. " has no pkgrel= line" end
  return out
end

-- every "## X.Y.Z (date)" heading's version, top first
local function released(changelog)
  local list = {}
  for line in changelog:gmatch("[^\n]+") do
    local v = line:match("^## (%d+%.%d+%.%d+) %(%d%d%d%d%-%d%d%-%d%d%)$")
    if v then list[#list + 1] = v end
  end
  return list
end

local function count_unreleased(changelog)
  local n = 0
  for line in changelog:gmatch("[^\n]+") do
    if line == "## Unreleased" then n = n + 1 end
  end
  return n
end

-- what lies under "## Unreleased", up to the next "## " heading
local function unreleased_body(changelog)
  local _, e = changelog:find("\n## Unreleased\n", 1, true)
  if not e then return "" end
  local rest = changelog:sub(e + 1)
  local nxt = ("\n" .. rest):find("\n## ", 1, true)
  return nxt and rest:sub(1, nxt - 1) or rest
end

-- step 3. files = { version, changelog, pkgbuild } (their text); returns the new texts, or nil, why
function M.release(files, v, date)
  if not M.parse(v) then return nil, "VERSION must be X.Y.Z, not '" .. tostring(v) .. "'" end
  if not M.is_date(date) then return nil, "DATE must be YYYY-MM-DD, not '" .. tostring(date) .. "'" end
  local cur = M.current(files.version)
  if not cur then return nil, M.VERSION .. " has no single 'return \"...\"' line" end
  local base = cur:match("^(%d+%.%d+%.%d+)%-dev$")
  if not base then
    return nil, M.VERSION .. " is " .. cur .. ", not a -dev version: this release is prepared already"
  end
  if M.cmp(v, base) < 0 then
    return nil, v .. " is older than main's " .. cur .. " (a release is that version or a later one)"
  end
  local done = released(files.changelog)
  for _, r in ipairs(done) do
    if r == v then return nil, M.CHANGELOG .. " has a " .. v .. " section already" end
  end
  if done[1] and M.cmp(v, done[1]) <= 0 then
    return nil, v .. " is not after the last release, " .. done[1]
  end
  local n = count_unreleased(files.changelog)
  if n ~= 1 then return nil, M.CHANGELOG .. " needs one '## Unreleased' heading, it has " .. n end
  if not unreleased_body(files.changelog):match("%S") then
    return nil, M.CHANGELOG .. "'s Unreleased section is empty: nothing to release"
  end
  local pkg, why = set_pkg(files.pkgbuild, v)
  if not pkg then return nil, why end
  return {
    version = set_version(files.version, v),
    changelog = (files.changelog:gsub("\n## Unreleased\n", "\n## " .. v .. " (" .. date .. ")\n", 1)),
    pkgbuild = pkg,
  }
end

-- step 7: main carries `v`-dev and a new, empty Unreleased above the release
function M.next(files, v)
  if not M.parse(v) then return nil, "VERSION must be X.Y.Z, not '" .. tostring(v) .. "'" end
  local cur = M.current(files.version)
  if not cur then return nil, M.VERSION .. " has no single 'return \"...\"' line" end
  if not M.parse(cur) then
    return nil, M.VERSION .. " is " .. cur .. ", not a release: run make release-prep first"
  end
  if M.cmp(v, cur) <= 0 then return nil, v .. " is not after the release, " .. cur end
  if count_unreleased(files.changelog) ~= 0 then
    return nil, M.CHANGELOG .. " has a '## Unreleased' heading already"
  end
  local s = files.changelog:find("\n## " .. cur:gsub("%.", "%%.") .. " %(%d%d%d%d%-%d%d%-%d%d%)\n")
  if not s then return nil, M.CHANGELOG .. " has no '## " .. cur .. " (YYYY-MM-DD)' section" end
  local pkg, why = set_pkg(files.pkgbuild, v)
  if not pkg then return nil, why end
  return {
    version = set_version(files.version, v .. "-dev"),
    changelog = files.changelog:sub(1, s) .. "## Unreleased\n\n" .. files.changelog:sub(s + 1),
    pkgbuild = pkg,
  }
end

local function slurp(path)
  local f, err = io.open(path, "rb")
  if not f then return nil, err end
  local s = f:read("a")
  f:close()
  return s
end

local function spit(path, s)
  local tmp = path .. ".new"
  local f = assert(io.open(tmp, "wb"))
  f:write(s)
  f:close()
  assert(os.rename(tmp, path))
end

local function main(args)
  local mode, v, date = args[1], args[2], args[3]
  local function die(msg)
    io.stderr:write("release-prep: ", msg, "\n")
    os.exit(1)
  end
  if mode ~= "release" and mode ~= "next" then
    die("usage: lua bin/release-prep.lua release X.Y.Z YYYY-MM-DD | next X.Y.Z")
  end
  local files = {}
  for k, path in pairs({ version = M.VERSION, changelog = M.CHANGELOG, pkgbuild = M.PKGBUILD }) do
    local s, err = slurp(path)
    if not s then die(err) end
    files[k] = s
  end
  if mode == "release" and M.parse(v) then
    local p = io.popen("git tag -l 'v" .. v .. "'")
    local tags = p and p:read("a") or ""
    if p then p:close() end
    if tags:match("%S") then die("the tag v" .. v .. " exists already") end
  end
  local out, why
  if mode == "release" then out, why = M.release(files, v, date) else out, why = M.next(files, v) end
  if not out then die(why) end
  spit(M.VERSION, out.version)
  spit(M.CHANGELOG, out.changelog)
  spit(M.PKGBUILD, out.pkgbuild)
  if mode == "release" then
    print("release-prep: " .. v .. " in " .. M.VERSION .. ", " .. M.CHANGELOG .. " and " .. M.PKGBUILD .. ".")
    print("Next: make check, commit, merge to main; then tag that commit (git tag v" .. v .. ")"
      .. " once 'git show v" .. v .. ":" .. M.VERSION .. "' says " .. v .. ".")
  else
    print("release-next: main carries " .. v .. "-dev, with a new Unreleased section. Commit it.")
  end
end

if arg and arg[0] and arg[0]:match("release%-prep%.lua$") then main(arg) end
return M
