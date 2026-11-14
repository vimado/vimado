-- vimado/mcp/init.lua — MCP control of the live session for agents (Claude).
-- setup(cfg) serves the tools config.mcp.allow permits on a per-display Unix
-- socket; bin/vimado-mcp bridges it to an MCP client's stdio. See docs/mcp.md
-- and ADR 0004 (branch docs/adr). Loaded only when config.mcp is set.
local M = {}

-- every tool module; a tool outside config.mcp.allow is registered but never
-- listed or callable
M.TOOLS = { "windows", "tags", "vimado", "inspect", "chrome", "session", "screenshot", "danger", "dev" }

-- one line per event on awesome's stderr (the session log) and vimado_log's
-- ring: tool names and argument keys only, never values
local function log(line) require("vimado.mcp.log").audit(line) end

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
  for _, res in ipairs(require("vimado.mcp.resources")) do reg:add_resource(res) end
  local resources = policy.allows_tier(cfg.allow, "read")
  -- the launcher marks a nested session; the agent can't set awesome's env
  local allowed, dropped = policy.allowed_set(cfg.allow, { nested = os.getenv("VIMADO_NESTED") == "1" })
  if #dropped > 0 then
    gears.debug.print_warning("vimado: mcp: not nested (VIMADO_NESTED=1), dev tools off: " .. table.concat(dropped, ", "))
  end

  -- the agent cell and call acknowledgements listen to these (vimado/mcp/ack.lua)
  require("vimado.mcp.ack").setup(allowed, dropped, cfg.allow)
  local function emit(sig) return function(...) awesome.emit_signal(sig, ...) end end

  local path, err = transport.socket_path(os.getenv)
  local ok = path ~= nil
  if ok then
    ok, err = server.start{ path = path, log = log,
      session = function(on_ready)
        return protocol.new{ registry = reg, allowed = allowed, resources = resources,
          ring = require("vimado.mcp.logring").default, log = log,
          on_ready = on_ready, on_call = emit("vimado::mcp_call"),
          on_denied = emit("vimado::mcp_denied"), on_result = emit("vimado::mcp_result") }
      end }
  end
  if not ok then
    awesome.emit_signal("vimado::mcp_status", "error")
    return gears.debug.print_warning("vimado: mcp: not started: " .. tostring(err))
  end
  log("listening on " .. path .. " (allow: " .. table.concat(cfg.allow, ", ") .. ")")
  awesome.emit_signal("vimado::mcp_status", "listening")
end

return M
