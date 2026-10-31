-- vimado/mcp/registry.lua — the MCP tools a server offers, in add order.
-- Ported from AwesomeCPWM (MIT); per-instance instead of module state.
-- Pure: no AwesomeWM requires.
local policy = require("vimado.mcp.policy")

local R = {}
R.__index = R

function R.new() return setmetatable({ order = {}, by_name = {} }, R) end

-- tool = { name, description, inputSchema, handler(args) }; a tool without a
-- tier in vimado.mcp.policy can't be allowed or denied, so it is refused
function R:add(tool)
  local name = tool.name
  if not policy.tier_of(name) then error(("mcp: tool '%s' has no tier in vimado.mcp.policy"):format(tostring(name)), 2) end
  if self.by_name[name] then error(("mcp: duplicate tool '%s'"):format(name), 2) end
  for _, f in ipairs{ "description", "inputSchema", "handler" } do
    if tool[f] == nil then error(("mcp: tool '%s' needs a %s"):format(name, f), 2) end
  end
  self.by_name[name] = tool
  self.order[#self.order + 1] = tool
end

function R:get(name) return self.by_name[name] end

-- MCP tool descriptors for the names in set `allowed`
function R:list(allowed)
  local out = {}
  for _, t in ipairs(self.order) do
    if allowed[t.name] then
      out[#out + 1] = { name = t.name, description = t.description, inputSchema = t.inputSchema }
    end
  end
  return out
end

return R
