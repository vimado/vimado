-- vimado/mcp/init.lua — MCP control of the live session for agents (Claude).
-- setup(cfg) serves the tools config.mcp.allow permits on a per-display Unix
-- socket; bin/vimado-mcp bridges it to an MCP client's stdio. See docs/mcp.md
-- and ADR 0004 (branch docs/adr). Loaded only when config.mcp is set.
local M = {}

-- every tool module; a tool outside config.mcp.allow is registered but never
-- listed or callable
M.TOOLS = { "windows", "tags", "vimado", "screenshot", "danger" }

-- one line per event on awesome's stderr (the session log): tool names and
-- argument keys only, never values
local function log(line) io.stderr:write("vimado: mcp: ", line, "\n") end

function M.setup(cfg)
  local policy = require("vimado.mcp.policy")
  local registry = require("vimado.mcp.registry")
  local protocol = require("vimado.mcp.protocol")
  local server = require("vimado.mcp.server")
  local transport = require("vimado.mcp.transport")
  local gears = require("gears")

  local reg = registry.new()
  for _, mod in ipairs(M.TOOLS) do
    for _, tool in ipairs(require("vimado.mcp.tools." .. mod)) do reg:add(tool) end
  end
  local allowed = policy.allowed_set(cfg.allow)

  local path, err = transport.socket_path(os.getenv)
  local ok = path ~= nil
  if ok then
    ok, err = server.start{ path = path, log = log,
      session = function(on_ready)
        return protocol.new{ registry = reg, allowed = allowed, log = log, on_ready = on_ready }
      end }
  end
  if not ok then return gears.debug.print_warning("vimado: mcp: not started: " .. tostring(err)) end
  log("listening on " .. path .. " (allow: " .. table.concat(cfg.allow, ", ") .. ")")
end

return M
