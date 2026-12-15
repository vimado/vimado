-- vimado/ai/ollama.lua — talks to the model server: vimado.ai.wire's argv through
-- curl, without blocking awesome. Runtime.
local wire = require("vimado.ai.wire")

local M = {}

-- on_response(envelope) | on_error(message)
function M.send(cfg, messages, on_response, on_error)
  local o = cfg.ollama
  require("awful").spawn.easy_async(wire.build_request(cfg, messages), function(stdout, stderr, _, code)
    if code ~= 0 then
      return on_error(("%scurl failed (exit %d): %s"):format(
        wire.error_prefix(o.host, o.port, o.model), code, stderr or ""))
    end
    local envelope, err = wire.parse_response(stdout, o.host, o.port, o.model, o.api)
    if err then return on_error(err) end
    on_response(envelope)
  end)
end

-- on_success(text) | on_fail(message)
function M.list_models(cfg, on_success, on_fail)
  local o = cfg.ollama
  require("awful").spawn.easy_async(wire.models_request(cfg), function(stdout, _, _, code)
    if code ~= 0 then return on_fail(("Ollama unreachable at %s:%s"):format(o.host, o.port)) end
    local text, err = wire.models_text(stdout, cfg)
    if not text then return on_fail(err) end
    on_success(text)
  end)
end

return M
