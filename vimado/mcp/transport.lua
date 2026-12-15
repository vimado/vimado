-- vimado/mcp/transport.lua — what the MCP socket server and bin/vimado-mcp agree
-- on: where the socket lives, newline framing, and clipping the untrusted
-- strings (window titles, classes) a result carries.
-- Pure: no AwesomeWM requires.
local utf8 = require("vimado.luacompat").utf8
local M = {}

M.MAX_LINE = 1024 * 1024

-- $XDG_RUNTIME_DIR is per user, 0700 and tmpfs: no fallback to /tmp
function M.socket_dir(getenv)
  local run = getenv("XDG_RUNTIME_DIR")
  if not run or run == "" then return nil, "XDG_RUNTIME_DIR is not set" end
  return run .. "/vimado"
end

-- one socket per display, so nested Xephyr sessions don't collide.
-- bin/vimado-mcp computes the same name: keep the two in step.
-- name: the socket's kind, "mcp" (default) or "dmenu" (vimado/dmenu.lua, #249)
function M.socket_path(getenv, name)
  local dir, err = M.socket_dir(getenv)
  if not dir then return nil, err end
  local display = getenv("DISPLAY")
  if not display or display == "" then return nil, "DISPLAY is not set" end
  local id = display:match("[^:]*$"):gsub("[^%w._-]", "_")
  return dir .. "/" .. (name or "mcp") .. "-" .. id .. ".sock"
end

-- vimado_restart's overlay, per display beside the socket (tmpfs: gone at logout)
function M.overlay_path(getenv)
  local sock, err = M.socket_path(getenv)
  if not sock then return nil, err end
  return (sock:gsub("/mcp%-([^/]*)%.sock$", "/overlay-%1.json"))
end

-- screenshot_diff's captures and snapshots, per display (tmpfs)
function M.diff_dir(getenv)
  local sock, err = M.socket_path(getenv)
  if not sock then return nil, err end
  return (sock:gsub("/mcp%-([^/]*)%.sock$", "/diff-%1"))
end

local Framer = {}
Framer.__index = Framer

-- bytes in, complete lines out; a peer that never sends "\n" can't grow the
-- buffer past `max`
function M.framer(max) return setmetatable({ buf = "", max = max or M.MAX_LINE }, Framer) end

function Framer:feed(chunk)
  local buf, lines, from = self.buf .. chunk, {}, 1
  while true do
    local nl = buf:find("\n", from, true)
    if not nl then break end
    local line = buf:sub(from, nl - 1):gsub("\r$", "")
    if #line > self.max then return nil, ("line over %d bytes"):format(self.max) end
    if #line > 0 then lines[#lines + 1] = line end
    from = nl + 1
  end
  self.buf = buf:sub(from)
  if #self.buf > self.max then return nil, ("line over %d bytes"):format(self.max) end
  return lines
end

-- at most n characters of valid UTF-8; invalid bytes become "?"
function M.clip(s, n)
  if s == nil then return nil end
  s = tostring(s)
  if not utf8.len(s) then s = s:gsub("[\128-\255]", "?") end
  if utf8.len(s) <= n then return s end
  return s:sub(1, utf8.offset(s, n + 1) - 1) .. "…"
end

return M
