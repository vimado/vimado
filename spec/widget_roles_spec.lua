-- palette.role keys are plain table fields: a typo (or a hyphen, the spec's
-- spelling) yields nil and nothing fails at runtime. Pin every key the
-- widgets read against every theme.
local FILES = {
  "vimado/wibar.lua", "vimado/sidebar.lua", "vimado/titlebars.lua",
  "vimado/cmdpalette.lua",
  "vimado/notifications.lua",
  "vimado/power.lua",
  "vimado/deskmenu.lua",
  "vimado/decor.lua",
  "vimado/ui.lua",
  "vimado/wallpaper.lua",
}
local IDS = { "manga-kami", "manga-yoru", "manga-yami", "manga-kuro", "manga-shiro", "manga-sakura" }

local function used_keys(path)
  local f = assert(io.open(path))
  local src = f:read("*a")
  f:close()
  local keys = {}
  for k in src:gmatch("palette%.role%.([%w_]+)") do keys[k] = true end
  -- palette.role["x-y"] would be a hyphenated (always nil) lookup
  assert.is_nil(src:find('palette%.role%['), path .. ": use palette.role.<snake_case>")
  return keys
end

describe("widget role tokens", function()
  local tokens = require("vimado.tokens")

  for _, path in ipairs(FILES) do
    it(path .. " reads only role keys every theme defines", function()
      local keys = used_keys(path)
      assert.is_truthy(next(keys), path .. " reads no role tokens")
      for k in pairs(keys) do
        for _, id in ipairs(IDS) do
          assert.is_string(tokens.themes[id][k], path .. ": " .. id .. " lacks role " .. k)
        end
      end
    end)
  end
end)
