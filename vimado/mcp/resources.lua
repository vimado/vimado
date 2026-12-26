-- vimado/mcp/resources.lua — MCP resources: the docs and design tokens an agent
-- should read before changing vimado, served from the checkout. Fixed URIs
-- only: a client can't name a path. Served with the `read` tier.
-- Pure: no AwesomeWM requires.
local config = require("vimado.config")
local json = require("vimado.vendor.dkjson")

local function doc(file, description)
  return {
    uri = "vimado://docs/" .. file, name = file, description = description, mimeType = "text/markdown",
    read = function()
      local f, err = io.open(config.root .. "docs/" .. file, "r")
      if not f then return nil, "can't read docs/" .. file .. ": " .. tostring(err) end
      local s = f:read("a")
      f:close()
      return s
    end,
  }
end

return {
  doc("mcp.md", "vimado's MCP server: tiers, threat model, live config, testing."),
  doc("CONFIG.md", "Every config.lua key: type, accepted values, default."),
  doc("CUSTOMIZING.md", "The guides to the config.lua keys: why, behaviour, examples."),
  doc("API.md", "vimado.api, the public API for user modules: entries, signals, ctx, versioning."),
  {
    uri = "vimado://tokens", name = "tokens", mimeType = "application/json",
    description = "The design tokens of all themes (vimado/tokens.lua, generated from the design system).",
    read = function() return json.encode(require("vimado.tokens"), { indent = false }) end,
  },
}
