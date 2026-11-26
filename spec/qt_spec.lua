local qt = require("vimado.qt")
local tokens = require("vimado.tokens")

local function read(path)
  local f = assert(io.open(path)); local s = f:read("a"); f:close()
  return s
end

-- key -> list of colours
local function colours(text, key)
  local list = text:match("\n" .. key .. "=([^\n]*)\n")
  local out = {}
  for c in list:gmatch("[^, ]+") do out[#out + 1] = c end
  return out
end

local function env(t) return function(k) return t[k] end end

describe("vimado.qt", function()
  it("renders 3 x 21 #aarrggbb colours for every theme", function()
    for _, id in ipairs(qt.themes()) do
      local s = qt.scheme(id)
      assert.are.equal(qt.MARKER, s:match("^[^\n]*"))
      assert.is_truthy(s:find("\n[ColorScheme]\n", 1, true))
      for _, key in ipairs({ "active_colors", "disabled_colors", "inactive_colors" }) do
        local cs = colours(s, key)
        assert.are.equal(21, #cs, id .. " " .. key)
        for _, c in ipairs(cs) do assert.is_truthy(c:match("^#%x%x%x%x%x%x%x%x$"), c) end
      end
    end
  end)

  it("maps roles: surfaces, text, accent, 50 % placeholder", function()
    local th = tokens.themes["manga-yoru"]
    local cs = colours(qt.scheme("manga-yoru", { accent = "#112233" }), "active_colors")
    local function role(name)
      for i, n in ipairs(qt.ROLES) do if n == name then return cs[i] end end
    end
    assert.are.equal("#ff" .. th.surface_0:sub(2), role("Window"))
    assert.are.equal("#ff" .. th.surface_1:sub(2), role("Base"))
    assert.are.equal("#ff" .. th.surface_1:sub(2), role("Button"))
    assert.are.equal("#ff" .. th.surface_3:sub(2), role("AlternateBase"))
    assert.are.equal("#ff" .. th.fg_1:sub(2), role("WindowText"))
    assert.are.equal("#ff112233", role("Highlight"))
    assert.are.equal("#ff" .. th.info:sub(2), role("Link"))
    assert.are.equal("#ff" .. th.violet:sub(2), role("LinkVisited"))
    assert.are.equal("#80" .. th.fg_4:sub(2), role("PlaceholderText"))
    local dis = colours(qt.scheme("manga-yoru"), "disabled_colors")
    assert.are.equal("#ff" .. th.fg_4:sub(2), dis[1])
    assert.are.equal("#ff" .. th.fg_4:sub(2), dis[8])  -- BrightText too
  end)

  it("follows opts.accent and defaults to the theme's", function()
    local a = qt.scheme("manga-kami", { accent = "#ff0000" })
    assert.are_not.equal(a, qt.scheme("manga-kami"))
    assert.are.equal(qt.scheme("manga-kami"), qt.scheme("manga-kami", {}))
    assert.matches("#ffff0000", colours(a, "active_colors")[13])
  end)

  it("errors on a bad theme, accent or missing token", function()
    assert.has_error(function() qt.scheme("sepia") end, "qt: unknown theme 'sepia'")
    assert.has_error(function() qt.scheme("manga-kami", { accent = "red" }) end,
      "qt: accent must be #rrggbb, got red")
    local saved = tokens.themes["manga-kami"].surface_1
    tokens.themes["manga-kami"].surface_1 = nil
    local ok, err = pcall(qt.scheme, "manga-kami")
    tokens.themes["manga-kami"].surface_1 = saved
    assert.is_false(ok)
    assert.are.equal("qt: manga-kami: missing token surface_1", err)
  end)

  it("writes qt6ct.conf", function()
    local c = qt.conf("/h/.config/qt6ct/colors/vimado.conf")
    assert.are.equal(qt.MARKER, c:match("^[^\n]*"))
    assert.is_truthy(c:find("\n[Appearance]\n", 1, true))
    assert.is_truthy(c:find("\ncolor_scheme_path=/h/.config/qt6ct/colors/vimado.conf\n", 1, true))
    assert.is_truthy(c:find("\ncustom_palette=true\n", 1, true))
    assert.is_truthy(c:find("\nstyle=Fusion\n", 1, true))
    assert.is_truthy(c:match('\ngeneral="Inter,10,'))
    assert.is_nil(c:find("icon_theme", 1, true))
    local with = qt.conf("/h/q.conf", { icon_theme = "Papirus-Dark" })
    assert.is_truthy(with:find("\nstyle=Fusion\nicon_theme=Papirus-Dark\n\n[Fonts]\n", 1, true))
    assert.has_error(function() qt.conf("relative") end)
  end)

  it("reads the icon theme from a GTK settings.ini", function()
    assert.are.equal("Papirus-Dark", qt.icon_theme("[Settings]\ngtk-icon-theme-name=Papirus-Dark\ngtk-x=1\n"))
    assert.are.equal("Adwaita", qt.icon_theme("[Settings]\ngtk-icon-theme-name = Adwaita\n"))
    assert.is_nil(qt.icon_theme(nil))
    assert.is_nil(qt.icon_theme("[Settings]\ngtk-font-name=Inter 10\n"))
    assert.is_nil(qt.icon_theme("[Settings]\ngtk-icon-theme-name=\n"))
    assert.is_nil(qt.icon_theme("[Settings]\ngtk-icon-theme-name=a,b\n"))
  end)

  it("owns only files with its marker line", function()
    assert.is_true(qt.ours(nil))
    assert.is_true(qt.ours(qt.scheme("manga-kami")))
    assert.is_true(qt.ours(qt.conf("/x")))
    assert.is_false(qt.ours("[Appearance]\nstyle=Fusion\n"))
    assert.is_false(qt.ours("[Appearance]\n" .. qt.MARKER))
    assert.are.equal(";", qt.MARKER:sub(1, 1))  -- QSettings' comment character
  end)

  it("writes nested only when all XDG dirs are overridden", function()
    local home = "/home/u"
    assert.is_true(qt.enabled(env({ HOME = home })))
    assert.is_false(qt.enabled(env({ HOME = home, VIMADO_SESSION = "0" })))
    assert.is_true(qt.enabled(env({ HOME = home, VIMADO_SESSION = "0", XDG_CONFIG_HOME = "/t/c",
      XDG_DATA_HOME = "/t/d", XDG_RUNTIME_DIR = "/t/r" })))
  end)

  it("matches the committed qt/*.conf", function()
    for _, id in ipairs(qt.themes()) do
      assert.are.equal(qt.scheme(id), read(("qt/vimado-%s.conf"):format(id)), id)
    end
  end)
end)
