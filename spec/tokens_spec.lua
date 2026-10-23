local tokens = require("vimado.tokens")

describe("vimado.tokens (generated)", function()
  -- one known value per manga theme, straight from tokens.json
  local KNOWN = {
    ["manga-kami"]   = { "tag_fg_empty", "#8c8778" },
    ["manga-yoru"]   = { "bg", "#161e33" },
    ["manga-yami"]   = { "bg", "#16151b" },
    ["manga-kuro"]   = { "bg", "#000000" },
    ["manga-shiro"]  = { "bg", "#ffffff" },
    ["manga-sakura"] = { "bg", "#f8e7ea" },
  }
  for id, kv in pairs(KNOWN) do
    it(id .. " has " .. kv[1] .. " = " .. kv[2], function()
      assert.are.equal(kv[2], tokens.themes[id][kv[1]])
    end)
  end

  it("resolves aliases (kami client_border_marked = ansi magenta)", function()
    assert.are.equal("#a23f7c", tokens.themes["manga-kami"].client_border_marked)
  end)

  it("holds only #rrggbb colors", function()
    for id, t in pairs(tokens.themes) do
      for k, v in pairs(t) do
        if k ~= "name" then assert.matches("^#%x%x%x%x%x%x$", v, id .. "." .. k) end
      end
    end
  end)
end)
