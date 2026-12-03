-- vimado/launchroles.lua — the launch substate's roles (#265): one letter per
-- everyday app, resolved to the user's default (vimado/mimeapps.lua) or a
-- vimado knob. The table is plain data keyed by letter so a user `launch`
-- knob (#266) can add, override or drop letters later. Pure.
local mimeapps = require("vimado.mimeapps")

local M = {}

-- in keyhint order. `from`: where the app comes from, first hit wins:
--   { "mime", type }      the XDG default for the MIME type
--   { "config", knob }    config[knob], a command (`terminal`: in config.terminal)
--   { "env", name }       an environment variable holding a command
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

-- a command's program name: "kitty -e nvim" -> "kitty", "/usr/bin/foo" -> "foo"
local function program(cmd)
  local first = cmd:match("^%s*(%S+)") or cmd
  return first:match("([^/]+)$") or first
end

-- role, ctx -> { name, app? , cmd? } or { missing = reason }
-- ctx = { config = { terminal, editor, file_manager, ... }, env = fn(name),
--         lists = { mimeapps.parse()d, most important first },
--         app = fn(desktop id) -> the vimado/apps entry, nil when not shown }
-- app: launch through appscan.launch; cmd: a command line for awful.spawn.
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
    end
  end
  return { missing = table.concat(why, ", ") }
end

-- the keyhint label for a role and its resolve()
function M.label(role, r)
  return role.name .. ": " .. (r.missing and "none" or r.name)
end

-- letter -> role
function M.by_key()
  local out = {}
  for _, r in ipairs(M.ROLES) do out[r.key] = r end
  return out
end

return M
