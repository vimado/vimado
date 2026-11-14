-- vimado/mcp/log.lua — feed vimado.mcp.logring from the running awesome:
-- startup errors, debug::error, gears.debug.print_warning, and the MCP audit
-- lines (also kept on stderr, the session log). install() runs early in
-- vimado.setup, only with config.mcp, so later warnings are caught too.
-- Runtime module: nothing hooked at require time.
local logring = require("vimado.mcp.logring")

local M = {}

local installed = false

-- the MCP audit line: stderr as before, and the ring
function M.audit(line)
  io.stderr:write("vimado: mcp: ", line, "\n")
  logring.default:push("info", "mcp", line)
end

function M.install()
  if installed then return end
  installed = true
  local ring = logring.default
  if awesome.startup_errors then ring:push("error", "startup", awesome.startup_errors) end
  awesome.connect_signal("debug::error", function(err) ring:push("error", "awesome", tostring(err)) end)
  -- wrap, don't replace: awesome's own stderr line stays
  local gdebug = require("gears.debug")
  local warn = gdebug.print_warning
  gdebug.print_warning = function(msg, ...)
    warn(msg, ...)
    ring:push("warning", "vimado", logring.scrub(tostring(msg)))
  end
end

return M
