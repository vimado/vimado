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

-- every colour literal in a stylesheet is #rrggbb (#add-color-button is an id)
local function colours_ok(css)
  for hex in css:gmatch("#(%x+)%f[^%w%-]") do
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

  it("renders the plain GTK 4 slot on top of GTK 4's own Adwaita in every theme (#149)", function()
    local sels = { "^%.background", "headerbar", "\n%.view", "\nnotebook > header > tabs > arrow, button {",
      "button%.suggested%-action", "check:checked", "switch:checked", "progressbar > trough > progress",
      "scale > trough > highlight", "levelbar > trough > block", "row:selected", "entry:focus%-within",
      "link:visited", "rubberband", "notebook > header%.top > tabs > tab:checked", "@keyframes needs_attention" }
    for _, id in ipairs(gtk.themes()) do
      local css = gtk.gtk4_theme(id)
      assert.is_truthy(css:find(gtk.MARKER_CSS, 1, true) == 1, id .. ": marker first")
      local base = gtk.dark(id) and "Default%-dark%.css" or "Default%-light%.css"
      assert.is_truthy(css:match('@import url%("resource:///org/gtk/libgtk/theme/Default/' .. base .. '"%);'), id)
      for _, d in ipairs(DEFINES3) do
        assert.is_truthy(css:match("@define%-color " .. d .. " #%x%x%x%x%x%x;"), id .. ": " .. d)
      end
      for _, sel in ipairs(sels) do
        assert.is_truthy(css:match(sel) or css:match("\n" .. sel:gsub("^%^", "")), id .. ": " .. sel)
      end
      assert.is_true(colours_ok(css), id)
      assert.is_nil(css:find("%%[%w_]"), id .. ": unfilled placeholder")
      -- Adwaita's blues (light #3584e4, dark #15539e) never come back through the layer
      for _, blue in ipairs({ "#3584e4", "#15539e", "53, 132, 228", "21, 83, 158" }) do
        assert.is_nil(css:find(blue, 1, true), id .. ": " .. blue)
      end
    end
  end)

  it("derives the GTK 4 slot's accent shades from opts.accent", function()
    local css = gtk.gtk4_theme("manga-kami", { accent = "#123456" })
    assert.is_truthy(css:find("switch:checked { background-color: #123456;", 1, true))
    assert.is_truthy(css:find("outline-color: rgba(18, 52, 86, 0.5);", 1, true))
    assert.is_truthy(css:find("background-color: rgba(18, 52, 86, 0.3);", 1, true))
    assert.has_error(function() gtk.gtk4_theme("manga-kami", { accent = "blue" }) end)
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

  it("makes the two slots' tree views differ, so a flip repaints their cells (#150)", function()
    local a = gtk.gtk3("manga-kami", { slot = "vimado-a" })
    local b = gtk.gtk3("manga-kami", { slot = "vimado-b" })
    assert.is_truthy(a:find("treeview.view { border-image-slice: 100%; }", 1, true))
    assert.is_truthy(b:find("treeview.view { border-image-slice: 99%; }", 1, true))
    assert.is_falsy(gtk.gtk3("manga-kami"):find("border-image-slice", 1, true))
    assert.has_error(function() gtk.gtk3("manga-kami", { slot = "vimado-c" }) end, "gtk: unknown slot 'vimado-c'")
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
    local ini4 = gtk.settings_ini("manga-yoru", 4)
    assert.is_truthy(ini4:match("\ngtk%-font%-name=Inter 10\n"))
    assert.is_truthy(ini4:match("\ngtk%-theme%-name=vimado%-a\n"))
    assert.is_nil(ini4:find("prefer-dark", 1, true))
    local xs = gtk.xsettings("vimado-b")
    assert.is_truthy(xs:match('\nNet/ThemeName "vimado%-b"\n'))
    assert.is_truthy(xs:match('\nGtk/FontName "Inter 10"\n'))
    assert.has_error(function() gtk.xsettings("Adwaita") end)
    assert.are.equal(gtk.MARKER_INI .. "\n", gtk.xsettings(nil))
  end)

  it("reads the served slot and flips from it", function()
    assert.are.equal("vimado-a", gtk.slot_of(gtk.xsettings("vimado-a")))
    assert.are.equal("vimado-b", gtk.slot_of(gtk.xsettings("vimado-b")))
    assert.is_nil(gtk.slot_of(nil))
    assert.is_nil(gtk.slot_of(gtk.xsettings(nil)))
    assert.is_nil(gtk.slot_of('x\nNet/ThemeName "Adwaita"\n'))
    assert.are.equal("vimado-b", gtk.flip(nil))
    assert.are.equal("vimado-b", gtk.flip("vimado-a"))
    assert.are.equal("vimado-a", gtk.flip("vimado-b"))
  end)

  it("alternates on every settle, whatever the config file says", function()
    -- two quick ink changes: the served slot is kept in memory, so the second
    -- settle still flips away from what xsettingsd serves
    local served = "vimado-a"
    local seen = {}
    for i = 1, 4 do served = gtk.flip(served); seen[i] = served end
    assert.are.same({ "vimado-b", "vimado-a", "vimado-b", "vimado-a" }, seen)
  end)

  it("maps the settings to gsettings for somewm", function()
    local function keys(argvs)
      local out = {}
      for _, a in ipairs(argvs) do
        assert.are.equal("gsettings", a[1])
        assert.are.equal("org.gnome.desktop.interface", a[3])
        out[#out + 1] = a[2] == "reset" and ("reset " .. a[4]) or (a[4] .. "=" .. a[5])
      end
      return out
    end
    assert.are.same({ "color-scheme=prefer-dark", "gtk-theme=vimado-b", "font-name=Inter 10" },
      keys(gtk.gsettings({ dark = true, slot = "vimado-b" })))
    assert.are.same({ "color-scheme=prefer-light", "gtk-theme=vimado-a", "font-name=Inter 10", "cursor-theme=Bibata" },
      keys(gtk.gsettings({ dark = false, slot = "vimado-a", cursor = "Bibata" })))
    -- an empty XCURSOR_THEME is none
    assert.are.equal(3, #gtk.gsettings({ dark = false, slot = "vimado-a", cursor = "" }))
  end)

  it("hands gsettings the user's own settings.ini instead", function()
    local ini = "[Settings]\ngtk-theme-name = Materia\r\ngtk-font-name=Cantarell 11\n"
      .. "gtk-icon-theme-name=Papirus\ngtk-cursor-theme-name=Bibata\n"
    local function values(o)
      local out = {}
      for _, a in ipairs(gtk.gsettings(o)) do out[#out + 1] = a[2] .. " " .. a[4] .. " " .. (a[5] or "") end
      return out
    end
    assert.are.same({ "set color-scheme prefer-dark", "set gtk-theme Materia", "set font-name Cantarell 11",
      "set icon-theme Papirus", "set cursor-theme Bibata" },
      values({ dark = true, slot = "vimado-b", user = ini, cursor = "Adwaita" }))
    -- keys their file leaves out: vimado's own values are undone, only if it set them
    assert.are.same({ "set color-scheme prefer-light", "reset gtk-theme ", "reset font-name " },
      values({ dark = false, user = "[Settings]\n", served = "vimado-a" }))
    assert.are.same({ "set color-scheme prefer-light" }, values({ dark = false, user = "[Settings]\n" }))
  end)

  it("runs nested only with all three XDG dirs pointed away", function()
    local function env(t) return function(k) return t[k] end end
    local home = { HOME = "/home/u", XDG_RUNTIME_DIR = "/run/user/1001" }
    assert.is_true(gtk.enabled(env(home)))
    local nested = { HOME = "/home/u", VIMADO_SESSION = "0", XDG_RUNTIME_DIR = "/run/user/1001" }
    assert.is_false(gtk.enabled(env(nested)))
    assert.is_false(gtk.enabled(env({ HOME = "/home/u", VIMADO_NESTED = "1" })))
    nested.XDG_CONFIG_HOME, nested.XDG_DATA_HOME = "/tmp/t/conf", "/tmp/t/data"
    assert.is_false(gtk.enabled(env(nested)))
    nested.XDG_RUNTIME_DIR = "/tmp/t/run"
    assert.is_true(gtk.enabled(env(nested)))
    nested.XDG_CONFIG_HOME = "/home/u/.config"
    assert.is_false(gtk.enabled(env(nested)))
  end)

  it("owns only files it wrote, by type", function()
    local C, I = gtk.MARKER_CSS, gtk.MARKER_INI
    assert.is_true(gtk.ours(nil, C))
    assert.is_true(gtk.ours(gtk.gtk4("manga-kami"), C))
    assert.is_true(gtk.ours(gtk.settings_ini("manga-kami"), I))
    assert.is_false(gtk.ours(gtk.settings_ini("manga-kami"), C))
    assert.is_false(gtk.ours(gtk.gtk4("manga-kami"), I))
    assert.is_false(gtk.ours("[Settings]\ngtk-theme-name=Adwaita\n", I))
    assert.is_false(gtk.ours("window { color: red; }\n" .. C, C))
  end)

  it("matches the committed gtk/*.css", function()
    for _, id in ipairs(gtk.themes()) do
      assert.are.equal(gtk.gtk3(id), read(("gtk/vimado-%s.gtk3.css"):format(id)), id)
      assert.are.equal(gtk.gtk4(id), read(("gtk/vimado-%s.gtk4.css"):format(id)), id)
      assert.are.equal(gtk.gtk4_theme(id), read(("gtk/vimado-%s.gtk4-theme.css"):format(id)), id)
    end
  end)
end)
