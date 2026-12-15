-- vimado/dmenu.lua — what bin/vimado-dmenu and vimado/dmenusrv.lua agree on (#249):
-- the socket's name, the request (a header, a blank line, the rows, then the
-- client's half-close) and the one-line reply. The rows are data: nothing a
-- client sends is ever run as Lua.
-- Pure: no AwesomeWM requires.
local luacompat = require("vimado.luacompat")
local transport = require("vimado.mcp.transport")

local M = {}

M.HEADER = "vimado-dmenu 1"
-- the whole request; past it the reply is an error, not a palette
M.MAX_INPUT = 32 * 1024 * 1024
-- a row's label on screen; the pick prints the line as it came
M.MAX_LABEL = 200

-- $XDG_RUNTIME_DIR/vimado/dmenu-<display>.sock, beside the MCP socket.
-- bin/vimado-dmenu computes the same name: keep the two in step.
function M.socket_path(getenv) return transport.socket_path(getenv, "dmenu") end

-- the request -> { prompt?, lines?, rows = { { label, line } } }, or nil and
-- an error. Header keys a newer client sends and this one doesn't know are
-- ignored; empty rows are dropped.
function M.parse(data)
  if #data > M.MAX_INPUT then return nil, ("input over %d bytes"):format(M.MAX_INPUT) end
  local head_end = data:find("\n\n", 1, true)
  if not head_end then return nil, "no header" end
  local req, first = { rows = {} }, true
  for raw in data:sub(1, head_end):gmatch("([^\n]*)\n") do
    local line = raw:gsub("\r$", "")
    if first then
      if line ~= M.HEADER then return nil, "not a vimado-dmenu 1 request" end
      first = false
    else
      local k, v = line:match("^([%w_]+)=(.*)$")
      if not k then return nil, "bad header line" end
      if k == "prompt" and v ~= "" then
        req.prompt = transport.clip(v, M.MAX_LABEL)
      elseif k == "lines" and v ~= "" then
        local n = luacompat.tointeger(tonumber(v))
        if not n or n < 0 then return nil, "lines must be a count" end
        if n > 0 then req.lines = n end
      end
    end
  end
  local rows = req.rows
  for raw in data:sub(head_end + 2):gmatch("([^\n]*)\n?") do
    local line = raw:gsub("\r$", "")
    if line ~= "" then rows[#rows + 1] = { label = transport.clip(line, M.MAX_LABEL), line = line } end
  end
  return req
end

-- what Enter prints, like dmenu: the selected row's line; the typed query when
-- nothing matches or with Shift (dmenu's S-Return)
function M.pick_text(row, query, alt)
  if row and not alt then return row.line end
  return (query or ""):gsub("[\r\n]", " ")
end

function M.reply_ok(text) return "ok\t" .. text .. "\n" end
M.REPLY_CANCEL = "cancel\n"
function M.reply_error(msg) return "error\t" .. (msg:gsub("[\r\n]", " ")) .. "\n" end

return M
