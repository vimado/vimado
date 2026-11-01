-- vimado/mcp/registry.lua — the MCP tools a server offers, in add order.
-- Ported from AwesomeCPWM (MIT); per-instance instead of module state.
-- Pure: no AwesomeWM requires.
local policy = require("vimado.mcp.policy")

local R = {}
R.__index = R

function R.new() return setmetatable({ order = {}, by_name = {}, res_order = {}, by_uri = {} }, R) end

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

-- resource = { uri, name, mimeType, description?, read() -> text | nil, err }
function R:add_resource(res)
  local uri = res.uri
  if self.by_uri[uri] then error(("mcp: duplicate resource '%s'"):format(tostring(uri)), 2) end
  for _, f in ipairs{ "uri", "name", "mimeType", "read" } do
    if res[f] == nil then error(("mcp: resource '%s' needs a %s"):format(tostring(uri), f), 2) end
  end
  self.by_uri[uri] = res
  self.res_order[#self.res_order + 1] = res
end

function R:resource(uri) return self.by_uri[uri] end

-- MCP resource descriptors, in add order
function R:resources()
  local out = {}
  for _, r in ipairs(self.res_order) do
    out[#out + 1] = { uri = r.uri, name = r.name, description = r.description, mimeType = r.mimeType }
  end
  return out
end

return R
