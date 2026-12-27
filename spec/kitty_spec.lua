local kitty = require("vimado.kitty")
local tokens = require("vimado.tokens")

-- "key value" lines -> { key = value }; comments skipped
local function parse(conf)
  local t = {}
  for line in conf:gmatch("[^\n]+") do
    local k, v = line:match("^(%S+)%s+(.+)$")
    if k and not k:match("^#") then t[k] = v end
  end
  return t
end

local function ids()
  local out = {}
  for id in pairs(tokens.themes) do out[#out + 1] = id end
  table.sort(out)
  return out
end

local BRIGHT = { "black", "red", "green", "yellow", "blue", "magenta", "cyan", "white" }
local KEYS = { "foreground", "background", "cursor", "cursor_text_color",
  "selection_foreground", "selection_background", "url_color",
  "active_border_color", "inactive_border_color", "bell_border_color",
  "active_tab_foreground", "active_tab_background",
  "inactive_tab_foreground", "inactive_tab_background", "tab_bar_background" }
for i = 0, 15 do KEYS[#KEYS + 1] = "color" .. i end

describe("kitty", function()
  it("covers all 12 themes", function()
    assert.are.same(ids(), kitty.themes())
    assert.are.equal(12, #kitty.themes())
  end)

  it("renders every key as #rrggbb in every theme", function()
    for _, id in ipairs(kitty.themes()) do
      local c = parse(kitty.render(id))
      for _, k in ipairs(KEYS) do
        assert.is_truthy((c[k] or ""):match("^#%x%x%x%x%x%x$"), id .. ": " .. k .. " = " .. tostring(c[k]))
      end
    end
  end)

  it("maps the roles from vimado/tokens.lua", function()
    for _, id in ipairs(kitty.themes()) do
      local th, c = tokens.themes[id], parse(kitty.render(id))
      assert.are.equal(th.fg_1, c.foreground)
      assert.are.equal(th.surface_0, c.background)
      assert.are.equal(th.term_black, c.color0)
      assert.are.equal(th.ansi_red, c.color1)
      assert.are.equal(th.ansi_white, c.color7)
      for i, name in ipairs(BRIGHT) do
        assert.are.equal(th["ansi_bright_" .. name], c["color" .. (7 + i)])
      end
      assert.are.equal(th.accent, c.cursor)
      assert.are.equal(th.accent_fg, c.cursor_text_color)
      assert.are.equal(th.row_active_bg, c.selection_background)
      assert.are.equal(th.row_active_fg, c.selection_foreground)
      assert.are.equal(th.ansi_blue, c.url_color)
    end
  end)

  it("keeps color0 the dark end on dark themes", function()
    local th = tokens.themes["manga-yoru"]
    assert.are_not.equal(th.ansi_black, parse(kitty.render("manga-yoru")).color0)
  end)

  it("puts opts.accent on the cursor only", function()
    local base, c = parse(kitty.render("manga-kami")), parse(kitty.render("manga-kami", { accent = "#2f5f97" }))
    assert.are.equal("#2f5f97", c.cursor)
    c.cursor, base.cursor = nil, nil
    assert.are.same(base, c)
  end)

  it("blends translucent tokens over surface-0, not bg", function()
    local th = tokens.themes["nahui-midnight"]
    assert.are_not.equal(th.bg, th.surface_0)
    -- rgba(255, 245, 230, 0.10) over #141619
    assert.are.equal("#2c2c2e", parse(kitty.render("nahui-midnight")).inactive_border_color)
    -- glass-bg is surface-0 at 0.72: over surface-0 it is surface-0
    assert.are.equal(th.surface_0, parse(kitty.render("nahui-midnight")).tab_bar_background)
  end)

  it("raises on an unknown theme, a bad accent or a missing token", function()
    assert.has_error(function() kitty.render("manga-nope") end, "kitty: unknown theme 'manga-nope'")
    assert.has_error(function() kitty.render("manga-kami", { accent = "red" }) end)
    local saved = kitty.tokens
    kitty.tokens = { themes = { t = { fg_1 = "#000000" } }, rgba = {} }
    local ok, err = pcall(kitty.render, "t")
    kitty.tokens = saved
    assert.is_false(ok)
    assert.is_truthy(err:match("missing token"))
  end)

  it("conf adds the cursor style, and the mono face in manga only (#42)", function()
    local manga = parse(kitty.conf("manga-kami", { accent = "#2f5f97" }))
    assert.are.equal("#2f5f97", manga.cursor)
    assert.are.equal("beam", manga.cursor_shape)
    assert.are.equal("0.5", manga.cursor_blink_interval)
    assert.are.equal("Iosevka Charon Mono", manga.font_family)
    assert.are.equal("auto", manga.bold_font)
    assert.are.equal('family="Iosevka Charon Mono" style=Regular', manga.italic_font)
    assert.are.equal('family="Iosevka Charon Mono" style=Bold', manga.bold_italic_font)
    assert.is_nil(parse(kitty.conf("nahui-midnight")).font_family)
    assert.is_nil(parse(kitty.render("manga-kami")).font_family)
    assert.is_nil(parse(kitty.render("manga-kami")).cursor_shape)
  end)

  it("puts the live ink on the cursor in each skin", function()
    local palette, ink = require("vimado.palette"), require("vimado.ink")
    palette.apply("nahui-midnight")
    local nahui = parse(kitty.conf("nahui-midnight", { accent = ink.set("blue").color }))
    assert.are.equal(palette.role.accent, nahui.cursor)
    palette.apply("manga-kami")
    local manga = parse(kitty.conf("manga-kami", { accent = ink.set("blue").color }))
    assert.are.equal(palette.ansi.blue, manga.cursor)
    ink.set("red")
  end)

  it("write_atomic replaces the file through a temp file", function()
    local path = os.tmpname()
    assert.is_true(kitty.write_atomic(path, "a 1\n"))
    local f = assert(io.open(path)); local s = f:read("a"); f:close()
    assert.are.equal("a 1\n", s)
    assert.is_nil(io.open(path .. ".tmp"))
    os.remove(path)
    local ok, err = kitty.write_atomic("/nonexistent/dir/vimado.conf", "x")
    assert.is_nil(ok)
    assert.is_string(err)
  end)

  it("a nested or test session writes only into a config dir set elsewhere", function()
    local function on(env) return kitty.enabled(function(k) return env[k] end) end
    assert.is_true(on{ HOME = "/home/u" })
    for _, k in ipairs{ "VIMADO_NESTED", "VIMADO_SESSION" } do
      local v = k == "VIMADO_NESTED" and "1" or "0"
      assert.is_false(on{ HOME = "/home/u", [k] = v })
      assert.is_false(on{ HOME = "/home/u", [k] = v, XDG_CONFIG_HOME = "/home/u/.config" })
      assert.is_true(on{ HOME = "/home/u", [k] = v, XDG_CONFIG_HOME = "/tmp/x" })
    end
  end)

  it("matches the committed kitty/vimado-<theme>.conf (make check-kitty)", function()
    for _, id in ipairs(kitty.themes()) do
      local f = assert(io.open("kitty/vimado-" .. id .. ".conf"), "missing kitty/vimado-" .. id .. ".conf")
      local s = f:read("a"); f:close()
      assert.are.equal(kitty.render(id), s, id .. ": run make gen-kitty")
    end
  end)
end)
