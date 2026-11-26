local gtk = require("vimado.gtk")
local tokens = require("vimado.tokens")
local contrast = require("vimado.contrast")

local function ids()
  local out = {}
  for id in pairs(tokens.themes) do out[#out + 1] = id end
  table.sort(out)
  return out
end

local function read(path)
  local f = assert(io.open(path)); local s = f:read("a"); f:close()
  return s
end

-- every colour literal in a stylesheet is #rrggbb
local function colours_ok(css)
  for hex in css:gmatch("#(%x+)") do
    if #hex ~= 6 then return false, hex end
  end
  return true
end

local DEFINES3 = { "theme_bg_color", "theme_fg_color", "theme_base_color", "theme_text_color",
  "theme_selected_bg_color", "theme_selected_fg_color", "borders", "link_color" }
local DEFINES4 = { "accent_bg_color", "accent_fg_color", "accent_color", "window_bg_color",
  "window_fg_color", "view_bg_color", "view_fg_color", "headerbar_bg_color", "headerbar_fg_color",
  "sidebar_bg_color", "card_bg_color", "popover_bg_color", "dialog_bg_color" }
-- the parts S3 left Adwaita blue with a 5-rule layer, plus the base surfaces
local SELECTORS = { "headerbar", "%.view", "entry", ":selected", "button", "suggested%-action",
  "check:checked", "radio:checked", "outline%-color", "notebook > header%.top > tabs > tab:checked",
  "scale highlight", "progressbar progress", "levelbar block", "switch:checked", "%*:link", "stackswitcher button:checked", "rubberband",
  "menuitem:hover" }

describe("gtk", function()
  it("covers all 8 themes", function()
    assert.are.same(ids(), gtk.themes())
  end)

  it("renders the gtk3 colour layer on top of Adwaita in every theme", function()
    for _, id in ipairs(gtk.themes()) do
      local css = gtk.gtk3(id)
      assert.is_truthy(css:find(gtk.MARKER_CSS, 1, true) == 1, id .. ": marker first")
      local base = gtk.dark(id) and "gtk%-contained%-dark%.css" or "gtk%-contained%.css"
      assert.is_truthy(css:match('@import url%("resource:///org/gtk/libgtk/theme/Adwaita/' .. base .. '"%);'), id)
      for _, d in ipairs(DEFINES3) do
        assert.is_truthy(css:match("@define%-color " .. d .. " #%x%x%x%x%x%x;"), id .. ": " .. d)
      end
      for _, sel in ipairs(SELECTORS) do
        assert.is_truthy(css:match(sel), id .. ": " .. sel)
      end
      assert.is_true(colours_ok(css), id)
    end
  end)

  it("renders libadwaita colours both ways in every theme", function()
    for _, id in ipairs(gtk.themes()) do
      local css = gtk.gtk4(id)
      assert.is_truthy(css:find(gtk.MARKER_CSS, 1, true) == 1, id)
      for _, d in ipairs(DEFINES4) do
        local v = css:match("@define%-color " .. d .. " (#%x%x%x%x%x%x);")
        assert.is_truthy(v, id .. ": " .. d)
        assert.is_truthy(css:find("--" .. d:gsub("_", "-") .. ": " .. v .. ";", 1, true), id .. ": --" .. d)
      end
      assert.is_true(colours_ok(css), id)
    end
  end)

  it("knows dark themes from surface-0", function()
    assert.is_false(gtk.dark("manga-kami"))
    assert.is_true(gtk.dark("manga-yoru"))
    assert.is_true(gtk.dark("nahui-midnight"))
    assert.is_false(gtk.dark("nahui-paper"))
  end)

  it("follows opts.accent, not the token accent", function()
    local css3 = gtk.gtk3("manga-kami", { accent = "#123456" })
    assert.is_truthy(css3:find("@define-color theme_selected_bg_color #123456;", 1, true))
    assert.is_truthy(css3:find("background-color: #123456;", 1, true))
    local css4 = gtk.gtk4("manga-kami", { accent = "#123456" })
    assert.is_truthy(css4:find("@define-color accent_bg_color #123456;", 1, true))
    assert.is_truthy(css4:find("--accent-bg-color: #123456;", 1, true))
    assert.is_truthy(gtk.gtk3("manga-kami"):find("@define-color theme_selected_bg_color "
      .. tokens.themes["manga-kami"].accent .. ";", 1, true))
  end)

  it("keeps text on every tag ink readable (>= 3:1)", function()
    for _, id in ipairs(gtk.themes()) do
      for _, name in ipairs({ "red", "green", "yellow", "blue", "magenta", "cyan", "white" }) do
        local ink = tokens.themes[id]["ansi_" .. name]
        local fg = gtk.on_accent(id, ink)
        assert.is_true(contrast.ratio(fg, ink) >= 3, ("%s %s: %s on %s"):format(id, name, fg, ink))
      end
    end
  end)

  it("rejects an unknown theme, a bad accent and a missing token", function()
    assert.has_error(function() gtk.gtk3("manga-nope") end, "gtk: unknown theme 'manga-nope'")
    assert.has_error(function() gtk.gtk4("manga-kami", { accent = "red" }) end)
    local saved = tokens.themes["manga-kami"].surface_1
    tokens.themes["manga-kami"].surface_1 = nil
    local ok, err = pcall(gtk.gtk3, "manga-kami")
    tokens.themes["manga-kami"].surface_1 = saved
    assert.is_false(ok)
    assert.are.equal("gtk: manga-kami: missing token surface_1", err)
  end)

  it("writes settings.ini and the xsettingsd config", function()
    local ini = gtk.settings_ini("manga-yoru")
    assert.is_truthy(ini:find(gtk.MARKER_INI, 1, true) == 1)
    assert.is_truthy(ini:match("\ngtk%-theme%-name=vimado%-a\n"))
    assert.is_truthy(ini:match("\ngtk%-font%-name=Inter 10\n"))
    assert.is_truthy(ini:match("\ngtk%-application%-prefer%-dark%-theme=true\n"))
    assert.is_truthy(gtk.settings_ini("manga-kami"):match("prefer%-dark%-theme=false"))
    local xs = gtk.xsettings("vimado-b")
    assert.is_truthy(xs:match('\nNet/ThemeName "vimado%-b"\n'))
    assert.is_truthy(xs:match('\nGtk/FontName "Inter 10"\n'))
    assert.has_error(function() gtk.xsettings("Adwaita") end)
  end)

  it("flips between the two slots", function()
    assert.are.equal("vimado-b", gtk.next_slot(nil))
    assert.are.equal("vimado-b", gtk.next_slot(gtk.xsettings("vimado-a")))
    assert.are.equal("vimado-a", gtk.next_slot(gtk.xsettings("vimado-b")))
    assert.are.equal("vimado-b", gtk.next_slot("garbage"))
  end)

  it("owns only files it wrote", function()
    assert.is_true(gtk.ours(nil))
    assert.is_true(gtk.ours(gtk.gtk4("manga-kami")))
    assert.is_true(gtk.ours(gtk.settings_ini("manga-kami")))
    assert.is_false(gtk.ours("[Settings]\ngtk-theme-name=Adwaita\n"))
    assert.is_false(gtk.ours("window { color: red; }\n" .. gtk.MARKER_CSS))
  end)

  it("matches the committed gtk/*.css", function()
    for _, id in ipairs(gtk.themes()) do
      assert.are.equal(gtk.gtk3(id), read(("gtk/vimado-%s.gtk3.css"):format(id)), id)
      assert.are.equal(gtk.gtk4(id), read(("gtk/vimado-%s.gtk4.css"):format(id)), id)
    end
  end)
end)
