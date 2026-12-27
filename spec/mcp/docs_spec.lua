-- docs/mcp.md's tool list (#828) held to the tools a server registers: check-mcp
-- catches a stale page, this a generator that leaves something out.
local policy = require("vimado.mcp.policy")

-- tool -> its section's text
local function sections()
  local out, name, inside = {}, nil, false
  for line in io.lines("docs/mcp.md") do
    if line == "<!-- gen:mcp:tools:start -->" then inside = true
    elseif line == "<!-- gen:mcp:tools:end -->" then inside = false
    elseif inside then
      name = line:match("^### (.+)$") or name
      if name then out[name] = (out[name] or "") .. line .. "\n" end
    end
  end
  return out
end

describe("docs/mcp.md tool list", function()
  it("has every tool with its tier and arguments", function()
    local found = sections()
    for _, mod in ipairs(require("vimado.mcp").TOOLS) do
      for _, tool in ipairs(require("vimado.mcp.tools." .. mod)) do
        local text = assert(found[tool.name], tool.name .. " has no section")
        local tier = policy.tier_of(tool.name)
        assert.is_truthy(text:find("Tier `" .. tier .. "`", 1, true), tool.name .. ": tier")
        assert.are.equal(tier == "dev", text:find("nested session", 1, true) ~= nil and text:find("served only", 1, true) ~= nil,
          tool.name .. ": served only nested")
        local required = {}
        for _, k in ipairs(tool.inputSchema.required or {}) do required[k] = true end
        for k in pairs(tool.inputSchema.properties) do
          local row = text:match("\n| `" .. k .. "` |[^\n]*")
          assert.is_truthy(row, tool.name .. "." .. k .. " has no row")
          assert.is_truthy(row:find("| " .. (required[k] and "yes" or "no") .. " |", 1, true), tool.name .. "." .. k .. ": required")
        end
      end
    end
  end)
end)
