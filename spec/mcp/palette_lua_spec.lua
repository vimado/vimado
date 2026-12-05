-- The palette's :lua / := (#270) runs typed Lua, so no MCP path may reach it:
-- an agent that could open the palette with a query filled in and accept it
-- would have the eval tool vimado.mcp.policy rules out.
local policy = require("vimado.mcp.policy")
local keymap = require("vimado.mcp.keymap")
local settings = require("vimado.settings")

local function sources()
  local out = {}
  local p = assert(io.popen("find vimado/mcp bin/vimado-mcp -type f"))
  for path in p:lines() do out[#out + 1] = path end
  p:close()
  assert.is_true(#out > 10, "found no MCP sources: run busted from the repo root")
  return out
end

local function read(path)
  local f = assert(io.open(path)); local s = f:read("a"); f:close()
  return s
end

describe("palette :lua stays out of MCP's reach (#270)", function()
  it("opens or hides the palette only, never with a query or rows", function()
    for _, path in ipairs(sources()) do
      local s = read(path)
      for call in s:gmatch("vimado%.cmdpalette\"?%)?([^\n]*)") do
        assert.truthy(call:match("^%.open%(%)") or call:match("^%.hide%(%)"),
          path .. " calls the palette with arguments: " .. call)
      end
      -- any other way in (a local alias, M.render, a key feed) needs a review here
      for use in s:gmatch("cmdpalette[%w_]*%.([%w_]+)") do
        assert.truthy(use == "open" or use == "hide", path .. " uses cmdpalette." .. use)
      end
    end
  end)

  it("serves no eval tool in any tier", function()
    for tier, tools in pairs(policy.TIERS) do
      for _, name in ipairs(tools) do
        assert.falsy(name:find("eval") or name:find("lua") or name:find("palette"), tier .. ": " .. name)
      end
    end
  end)

  it("refuses the palette key to send_keys (its grabber takes the query)", function()
    local kind, why = keymap.send_kind("command palette", "launcher")
    assert.is_nil(kind)
    assert.is_string(why)
  end)

  it("can't toggle palette.lua through vimado_restart's overlay", function()
    assert.is_nil(settings.RESTART_KEYS.palette)
  end)
end)
