-- vimado/launchroles.lua — the launch substate's roles (#265): one letter per
-- everyday app, resolved to the user's default (vimado/mimeapps.lua) or a
-- vimado knob. The user `launch` knob (#266) adds, overrides or drops letters
-- (M.check, M.roles). Pure.
local utf8 = require("vimado.luacompat").utf8
local mimeapps = require("vimado.mimeapps")

local M = {}

-- in keyhint order. `from`: where the app comes from, first hit wins:
--   { "mime", type }      the XDG default for the MIME type
--   { "config", knob }    config[knob], a command (`terminal`: in config.terminal)
--   { "env", name }       an environment variable holding a command
--   { "desktop", id }     a desktop ID (the `launch` knob)
--   { "cmd", cmd }        a shell line or an argv table (the `launch` knob)
M.ROLES = {
  { key = "t", name = "terminal", from = { { "config", "terminal" } } },
  { key = "f", name = "files", from = { { "mime", "inode/directory" }, { "config", "file_manager" } } },
  { key = "w", name = "web", from = { { "mime", "x-scheme-handler/https" }, { "env", "BROWSER" } } },
  { key = "m", name = "mail", from = { { "mime", "x-scheme-handler/mailto" } } },
  { key = "e", name = "editor", from = { { "config", "editor", terminal = true }, { "mime", "text/plain" } } },
  { key = "p", name = "music", from = { { "mime", "audio/mpeg" } } },
}

-- the substate's placement prefixes, the insert keys (vimado/placement.lua):
-- they can't be role letters (#266 must refuse them). Short labels: the
-- keyhint strip lists them before the roles (key order).
M.PLACES = {
  { key = "a", label = "after cursor" },
  { key = "A", label = "line end" },
  { key = "I", label = "as master" },
  { key = "o", label = "next empty" },
  { key = "O", label = "prev empty" },
}

-- what no letter may be: the placement prefixes and ? (the mode palette)
local RESERVED = { ["?"] = "opens the mode palette" }
for _, p in ipairs(M.PLACES) do RESERVED[p.key] = "is the " .. p.label .. " placement" end

local function by_name()
  local out = {}
  for _, r in ipairs(M.ROLES) do out[r.name] = r end
  return out
end

local function sorted(t)
  local keys = {}
  for k in pairs(t) do keys[#keys + 1] = k end
  table.sort(keys)
  return keys
end

local function is_letter(k) return utf8.len(k) == 1 and not k:match("%s") end

-- a `launch` table (letter or role name -> desktop ID | shell line | argv |
-- false) -> nil, or the error naming the entry
function M.check(launch)
  local names = by_name()
  local taken = {}  -- letter -> the entry that set it
  for k in pairs(launch) do
    if type(k) ~= "string" then
      return ("'launch' keys must be letters or role names, got %s %s"):format(type(k), tostring(k))
    end
  end
  for _, k in ipairs(sorted(launch)) do
    local v, where = launch[k], ("'launch.%s'"):format(k)
    local letter
    if names[k] then
      letter = names[k].key
    elseif is_letter(k) then
      if RESERVED[k] then return ("%s: %s %s in the launch substate"):format(where, k, RESERVED[k]) end
      letter = k
    else
      local roles = {}
      for _, r in ipairs(M.ROLES) do roles[#roles + 1] = r.name end
      return ("%s: a key is one letter or a role (%s)"):format(where, table.concat(roles, ", "))
    end
    if taken[letter] then
      return ("'launch.%s' and %s both set the letter %s"):format(taken[letter], where, letter)
    end
    taken[letter] = k
    if type(v) == "table" then
      local n = 0
      for _ in pairs(v) do n = n + 1 end
      local ok = n > 0 and n == #v
      for _, a in ipairs(v) do ok = ok and type(a) == "string" and a ~= "" end
      if not ok then return where .. " must be an argv list of strings, like { \"steam\", \"-silent\" }" end
    elseif v ~= false and not (type(v) == "string" and v:match("%S")) then
      return where .. " must be a desktop ID (\"steam.desktop\"), a command (a string or an argv list) or false"
    end
  end
end

-- a desktop ID entry: "steam.desktop" (not a command: no space)
local function desktop_id(v) return type(v) == "string" and v:match("^%S+%.desktop$") ~= nil end

-- the substate's roles with a checked `launch` table applied, in keyhint
-- order: the defaults (a role name or its letter replaces its source, false
-- drops it), then the added letters by key. An added role has no name;
-- `what` (the desktop ID or program) labels it until it resolves.
function M.roles(launch)
  launch = launch or {}
  local function source(v)
    if desktop_id(v) then return { "desktop", v } end
    return { "cmd", v }
  end
  local out, used = {}, {}
  for _, r in ipairs(M.ROLES) do
    local v = launch[r.name]
    if v == nil then v = launch[r.key] end
    used[r.key] = true
    if v == nil then
      out[#out + 1] = r
    elseif v ~= false then
      out[#out + 1] = { key = r.key, name = r.name, from = { source(v) } }
    end
  end
  local names = by_name()
  for _, k in ipairs(sorted(launch)) do
    local v = launch[k]
    if not names[k] and not used[k] and v ~= false then
      local what = desktop_id(v) and v:gsub("%.desktop$", "") or nil
      out[#out + 1] = { key = k, from = { source(v) }, what = what }
    end
  end
  return out
end

-- a command's program name: "kitty -e nvim" -> "kitty", "/usr/bin/foo" -> "foo"
local function program(cmd)
  if type(cmd) == "table" then cmd = cmd[1] end
  local first = cmd:match("^%s*(%S+)") or cmd
  return first:match("([^/]+)$") or first
end
M.program = program

-- role, ctx -> { name, app? , cmd? } or { missing = reason }
-- ctx = { config = { terminal, editor, file_manager, ... }, env = fn(name),
--         lists = { mimeapps.parse()d, most important first },
--         app = fn(desktop id) -> the vimado/apps entry, nil when not shown }
-- app: launch through appscan.launch; cmd: a command line for awful.spawn,
-- run with the shell when `shell` is set (a `launch` string, as launcher_cmd).
function M.resolve(role, ctx)
  local why = {}
  for _, src in ipairs(role.from) do
    local kind, what = src[1], src[2]
    if kind == "mime" then
      local id = mimeapps.default(ctx.lists or {}, what, function(id) return ctx.app(id) ~= nil end)
      if id then
        local a = ctx.app(id)
        return { name = a.name, app = a }
      end
      why[#why + 1] = "no default app for " .. what
    elseif kind == "config" then
      local cmd = ctx.config[what]
      if type(cmd) == "string" and cmd ~= "" then
        if src.terminal then
          return { name = program(cmd), cmd = ctx.config.terminal .. " -e " .. cmd }
        end
        return { name = program(cmd), cmd = cmd }
      end
      why[#why + 1] = what .. " is unset"
    elseif kind == "env" then
      -- $BROWSER may be a ":" list (the old convention): its first command
      local cmd = (ctx.env(what) or ""):match("^[^:]+")
      if cmd and cmd:match("%S") then return { name = program(cmd), cmd = cmd } end
      why[#why + 1] = "$" .. what .. " is unset"
    elseif kind == "desktop" then
      local a = ctx.app(what)
      if a then return { name = a.name, app = a } end
      why[#why + 1] = what .. " is not installed (or NoDisplay)"
    elseif kind == "cmd" then
      return { name = program(what), cmd = what, shell = type(what) == "string" or nil }
    end
  end
  return { missing = table.concat(why, ", ") }
end

-- the keyhint label for a role and its resolve(); an added letter shows
-- just its app
function M.label(role, r)
  if not role.name then return r.missing and (role.what or "?") .. ": none" or r.name end
  return role.name .. ": " .. (r.missing and "none" or r.name)
end

-- the label before anything resolves: the role, or the added letter's
-- desktop ID / program
function M.placeholder(role)
  if role.name then return role.name end
  return role.what or program(role.from[1][2])
end

-- letter -> role, of `list` (M.roles(), default M.ROLES)
function M.by_key(list)
  local out = {}
  for _, r in ipairs(list or M.ROLES) do out[r.key] = r end
  return out
end

return M
