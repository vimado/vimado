local settings = require("vimado.settings")
local defaults = require("vimado.defaults")

local function tmpfile(body)
  local path = os.tmpname()
  local f = assert(io.open(path, "w")); f:write(body); f:close()
  return path
end

describe("settings.merge", function()
  it("deep-merges maps without touching the base", function()
    local base = { a = 1, m = { x = 1, y = 2 } }
    local out = settings.merge(base, { m = { y = 3, z = 4 } })
    assert.are.same({ a = 1, m = { x = 1, y = 3, z = 4 } }, out)
    assert.are.equal(2, base.m.y)
  end)

  it("replaces lists whole", function()
    local out = settings.merge({ l = { 1, 2, 3 } }, { l = { 9 } })
    assert.are.same({ 9 }, out.l)
  end)

  it("keeps top-level false", function()
    assert.is_false(settings.merge({ t = true }, { t = false }).t)
  end)

  it("keeps false at depth 1 and 2 in a map that is not a value map", function()
    local out = settings.merge({ s = { flag = true, d = { flag = true } } },
                               { s = { flag = false, d = { flag = false } } })
    assert.is_false(out.s.flag)
    assert.is_false(out.s.d.flag)
  end)

  it("keeps a false that has no base value", function()
    local out = settings.merge({ s = { a = 1 } }, { s = { flag = false } })
    assert.is_false(out.s.flag)
    assert.are.equal(1, out.s.a)
  end)

  it("still drops a key set to false in the value maps", function()
    local out = settings.merge({ app_tags = { Kitty = 1, Gimp = 3 } },
                               { app_tags = { Kitty = false, Weechat = false } })
    assert.are.same({ Gimp = 3 }, out.app_tags)
  end)

  it("keeps nested false through defaults < config.lua < setup opts", function()
    local root = "/opt/vimado/"
    local p = tmpfile("return { ai = { on = true, deep = { flag = true } } }")
    local cfg = settings.resolve({ ai = { on = false, deep = { flag = false } } },
                                 { root = root, path = p })
    assert.is_false(cfg.ai.on)
    assert.is_false(cfg.ai.deep.flag)
    os.remove(p)
    p = tmpfile("return { ai = { on = false, deep = { flag = false } } }")
    local from_file = settings.resolve(nil, { root = root, path = p })
    assert.is_false(from_file.ai.on)
    assert.is_false(from_file.ai.deep.flag)
    os.remove(p)
  end)
end)

describe("settings.validate", function()
  local function check(over)
    return settings.validate(over, settings.merge(defaults, over))
  end

  it("defaults warn_notify_owner on and takes false", function()
    assert.is_true(defaults.warn_notify_owner)
    assert.is_nil(check{ warn_notify_owner = false })
    assert.is_false(settings.merge(defaults, { warn_notify_owner = false }).warn_notify_owner)
    assert.matches("'warn_notify_owner' must be a boolean", check{ warn_notify_owner = "no" })
  end)

  it("accepts overriding one power command", function()
    assert.is_nil(check{ power = { lock = "slock" } })
  end)

  it("takes power.idle as whole seconds, 0 = never (#85)", function()
    assert.are.equal(600, defaults.power.idle)
    assert.is_nil(check{ power = { idle = 0 } })
    assert.is_nil(check{ power = { idle = 300 } })
    for _, bad in ipairs({ -1, 1.5, "600" }) do
      assert.matches("'power.idle' must be whole seconds", check{ power = { idle = bad } })
    end
  end)

  it("takes power.blank and power.suspend_after as whole seconds (#141)", function()
    assert.are.equal(900, defaults.power.blank)
    assert.are.equal(0, defaults.power.suspend_after)
    for _, k in ipairs({ "blank", "suspend_after" }) do
      assert.is_nil(check{ power = { [k] = 0 } })
      assert.is_nil(check{ power = { [k] = 1800 } })
      for _, bad in ipairs({ -1, 1.5, "600", false }) do
        assert.matches("'power." .. k .. "' must be whole seconds", check{ power = { [k] = bad } })
      end
    end
  end)

  it("rejects suspend_after without an idle lock to count from (#141)", function()
    assert.matches("'power.suspend_after' needs 'power.idle' > 0",
      check{ power = { idle = 0, suspend_after = 600 } })
    assert.is_nil(check{ power = { idle = 0, suspend_after = 0 } })
    assert.is_nil(check{ power = { idle = 600, suspend_after = 600 } })
  end)

  it("takes power.critical_action as an action name or false (#141)", function()
    assert.are.equal("suspend", defaults.power.critical_action)
    for _, ok in ipairs({ "suspend", "hibernate", "poweroff", false }) do
      assert.is_nil(check{ power = { critical_action = ok } })
    end
    assert.is_false(settings.merge(defaults, { power = { critical_action = false } }).power.critical_action)
    for _, bad in ipairs({ "reboot", "systemctl suspend", true, 1 }) do
      assert.matches("'power.critical_action' must be false or one of: hibernate, poweroff, suspend",
        check{ power = { critical_action = bad } })
    end
  end)

  it("keeps the critical action out of the agent's restart overlay (#141)", function()
    assert.is_nil(settings.RESTART_KEYS.power)
    assert.matches("'power' can't be overlaid",
      settings.restart_overlay(defaults, { power = { critical_action = "poweroff" } }))
  end)

  it("takes wibar.tasklist_min as a whole client count, default 2 (#168)", function()
    assert.are.same({ tasklist_min = 2 }, defaults.wibar)
    assert.is_nil(check{ wibar = { tasklist_min = 0 } })
    assert.is_nil(check{ wibar = { tasklist_min = 3 } })
    for _, bad in ipairs{ -1, 1.5, "2", false } do
      assert.matches("'wibar.tasklist_min' must be a whole number", check{ wibar = { tasklist_min = bad } })
    end
    assert.matches("unknown key 'wibar.x'", check{ wibar = { x = 1 } })
  end)

  it("takes battery thresholds as whole percents, critical <= low (#84)", function()
    assert.are.same({ low = 15, critical = 5 }, defaults.battery)
    assert.is_nil(check{ battery = { low = 20 } })
    assert.matches("'battery.low' must be a whole percent", check{ battery = { low = 101 } })
    assert.matches("'battery.critical' must be a whole percent", check{ battery = { critical = 2.5 } })
    assert.matches("unknown key 'battery.warn'", check{ battery = { warn = 10 } })
    assert.matches("'battery.critical' must not be above", check{ battery = { low = 4 } })
  end)

  it("rejects dropping or misnaming a power command", function()
    assert.matches("'power.lock' must be a string", check{ power = { lock = false } })
    assert.is_nil(check{ power = { suspend = "systemctl hybrid-sleep" } })
    assert.matches("unknown key 'power.hibernate'", check{ power = { hibernate = "systemctl hibernate" } })
  end)

  it("accepts a valid partial", function()
    assert.is_nil(check{ theme = "manga-yoru", app_tags = { gimp = 3, kitty = false } })
  end)

  it("accepts the nahui themes", function()
    assert.is_nil(check{ theme = "nahui-midnight" })
    assert.is_nil(check{ theme = "nahui-paper", global_ink = "yellow" })
  end)

  it("names the nahui themes when the theme is unknown", function()
    assert.matches("nahui%-midnight", check{ theme = "nahui" })
  end)

  it("rejects unknown keys by name", function()
    assert.matches("unknown key 'temrinal'", check{ temrinal = "foot" })
  end)

  it("rejects wrong types", function()
    assert.matches("'show_toast' must be a boolean", check{ show_toast = "yes" })
    assert.matches("'kitty' must be a boolean", check{ kitty = "yes" })
    assert.matches("'qt' must be a boolean", check{ qt = "yes" })
  end)

  it("rejects unknown theme and inks", function()
    assert.matches("theme", check{ theme = "sepia" })
    assert.matches("global_ink", check{ global_ink = "pink" })
    assert.matches("tags%[1%]%.ink", check{ tags = { { name = "a", layout = "max", ink = "pink" } } })
  end)

  it("rejects malformed tags", function()
    assert.matches("tags", check{ tags = {} })
    assert.matches("tags%[1%]%.name", check{ tags = { { layout = "max", ink = "red" } } })
  end)

  it("takes awesome layout names, or none", function()
    for _, name in ipairs{ "tile", "tileleft", "tilebottom", "fair", "fairh", "spiral", "dwindle", "max" } do
      assert.is_nil(check{ tags = { { name = "a", layout = name, ink = "red" } } })
    end
    assert.is_nil(check{ tags = { { name = "a", ink = "red" } } })
  end)

  it("rejects the old mockup layout names with the awesome one", function()
    local function err(name) return check{ tags = { { name = "a", layout = name, ink = "red" } } } end
    assert.are.equal("'tags[1].layout' 'master' was renamed: use tile", err("master"))
    assert.are.equal("'tags[1].layout' 'bsp' was renamed: use fairh", err("bsp"))
    assert.are.equal("'tags[1].layout' 'cols-2' was renamed: use fair", err("cols-2"))
    assert.are.equal("'tags[1].layout' 'mono' was renamed: use max", err("mono"))
  end)

  it("rejects unknown layouts with the vocabulary", function()
    assert.matches("'tags[1].layout' must be one of: dwindle, fair, fairh, max, spiral, tile,",
      check{ tags = { { name = "a", layout = "grid", ink = "red" } } }, 1, true)
    assert.matches("'tags[1].layout' must be a string",
      check{ tags = { { name = "a", layout = 1, ink = "red" } } }, 1, true)
  end)

  it("rejects app_tags pointing past the tag list", function()
    assert.matches("'app_tags.gimp' must be a tag index 1..1", check{
      tags = { { name = "a", layout = "max", ink = "red" } }, app_tags = { gimp = 2 } }, 1, true)
    assert.matches("'app_tags.gimp' must be a tag index", check{ app_tags = { gimp = "3" } }, 1, true)
    assert.matches("'app_tags.gimp' must be a tag index", check{ app_tags = { gimp = 2.5 } }, 1, true)
  end)

  it("rejects bad wallpaper modes and images", function()
    local function tag(wall) return { tags = { { name = "a", layout = "max", ink = "red", wallpaper = wall } } } end
    assert.is_nil(check{ wallpaper_mode = "full", wallpaper_images = { panel = "~/p.png", full = false } })
    assert.is_nil(check(tag{ mode = "panel", image = "/x.png" }))
    assert.matches("'wallpaper_mode' must be one of: full, panel, pattern", check{ wallpaper_mode = "tile" }, 1, true)
    assert.matches("'wallpaper_images.pattern'", check{ wallpaper_images = { pattern = "x.png" } }, 1, true)
    assert.matches("'wallpaper_images.full' must be a string", check{ wallpaper_images = { full = 3 } }, 1, true)
    assert.matches("'tags[1].wallpaper.mode'", check(tag{ image = "x.png" }), 1, true)
    assert.matches("'tags[1].wallpaper.mode'", check(tag("panel")), 1, true)
    assert.matches("'tags[1].wallpaper.image' must be a string", check(tag{ mode = "full", image = 1 }), 1, true)
  end)
end)

describe("settings.tag_layout", function()
  it("keeps a tag's own layout", function()
    assert.are.equal("max", settings.tag_layout({ layout = "max" }, true))
    assert.are.equal("tile", settings.tag_layout({ layout = "tile" }, true))
  end)

  it("defaults to tile, tilebottom on portrait screens", function()
    assert.are.equal("tile", settings.tag_layout({}, false))
    assert.are.equal("tilebottom", settings.tag_layout({}, true))
  end)

  it("lets every default tag resolve to a layout", function()
    for _, t in ipairs(defaults.tags) do
      assert.is_true(settings.LAYOUTS[settings.tag_layout(t, false)])
    end
  end)
end)

describe("settings.load_user", function()
  it("returns nothing for a missing file", function()
    local t, err = settings.load_user("/nonexistent/manga.lua")
    assert.is_nil(t); assert.is_nil(err)
  end)

  it("loads a table", function()
    local p = tmpfile('return { theme = "night" }')
    assert.are.same({ theme = "night" }, (settings.load_user(p)))
    os.remove(p)
  end)

  it("reports syntax errors, runtime errors and non-tables", function()
    for _, body in ipairs{ "return {", "error('boom')", "return 42" } do
      local p = tmpfile(body)
      local t, err = settings.load_user(p)
      assert.is_nil(t); assert.is_string(err)
      os.remove(p)
    end
  end)
end)

describe("settings.user_path", function()
  local function env(t) return function(k) return t[k] end end

  it("prefers VIMADO_CONFIG", function()
    assert.are.equal("/x.lua", settings.user_path(env{ VIMADO_CONFIG = "/x.lua", HOME = "/h" }))
  end)

  it("falls back to XDG_CONFIG_HOME, then HOME", function()
    assert.are.equal("/c/vimado/config.lua", settings.user_path(env{ XDG_CONFIG_HOME = "/c" }))
    assert.are.equal("/h/.config/vimado/config.lua", settings.user_path(env{ HOME = "/h" }))
  end)
end)

describe("settings.resolve", function()
  local root = "/opt/vimado/"

  it("derives root; launcher_cmd stays unset (built per open from theme + ink)", function()
    local cfg = settings.resolve(nil, { root = root })
    assert.are.equal(root, cfg.root)
    assert.is_nil(cfg.launcher_cmd)
  end)

  it("keeps an explicit launcher_cmd", function()
    assert.are.equal("dmenu_run", settings.resolve({ launcher_cmd = "dmenu_run" }, { root = root }).launcher_cmd)
  end)

  it("defaults file_manager to thunar, keeps an override; rejects empty and non-string", function()
    assert.are.equal("thunar", settings.resolve(nil, { root = root }).file_manager)
    assert.are.equal("nautilus",
      settings.resolve({ file_manager = "nautilus" }, { root = root }).file_manager)
    assert.are.equal("'file_manager' must be a string", settings.validate({ file_manager = false }, {}))
    assert.are.equal("'file_manager' must not be empty",
      settings.validate({ file_manager = "" }, { file_manager = "", theme = "manga-kami" }))
    assert.are.equal("'file_manager' must not be empty",
      settings.validate({ file_manager = " \t" }, { file_manager = " \t", theme = "manga-kami" }))
  end)

  it("leaves screenshot_cmd unset, keeps an override; rejects a non-string", function()
    assert.is_nil(settings.resolve(nil, { root = root }).screenshot_cmd)
    assert.are.equal("flameshot gui",
      settings.resolve({ screenshot_cmd = "flameshot gui" }, { root = root }).screenshot_cmd)
    assert.are.equal("'screenshot_cmd' must be a string",
      settings.validate({ screenshot_cmd = false }, {}))
  end)

  it("layers defaults < user file < opts", function()
    local p = tmpfile('return { terminal = "foot", editor = "hx" }')
    local cfg, warn = settings.resolve({ terminal = "alacritty" }, { root = root, path = p })
    assert.is_nil(warn)
    assert.are.equal("alacritty", cfg.terminal)
    assert.are.equal("hx", cfg.editor)
    assert.are.equal("Mod4", cfg.modkey)
    os.remove(p)
  end)

  it("merges app_tags", function()
    local cfg = settings.resolve({ app_tags = { gimp = 3, kitty = false } }, { root = root })
    assert.are.equal(3, cfg.app_tags.gimp)
    assert.is_nil(cfg.app_tags.kitty)
    assert.are.equal(7, cfg.app_tags.mpv)
  end)

  it("prunes inherited app_tags past a shorter tag list", function()
    local cfg = settings.resolve({ tags = {
      { name = "a", layout = "max", ink = "red" }, { name = "b", layout = "max", ink = "red" } } },
      { root = root })
    assert.are.equal(1, cfg.app_tags.kitty)
    assert.are.equal(2, cfg.app_tags.jupyter)
    assert.is_nil(cfg.app_tags.mpv)
  end)

  it("skips a broken user file with a warning", function()
    local p = tmpfile('return { temrinal = "foot" }')
    local cfg, warn = settings.resolve(nil, { root = root, path = p })
    assert.matches(p, warn, 1, true)
    assert.matches("temrinal", warn)
    assert.are.equal("kitty", cfg.terminal)
    os.remove(p)
  end)

  it("errors on invalid opts", function()
    assert.has_error(function() settings.resolve({ theme = "sepia" }, { root = root }) end)
  end)
end)

describe("settings.wallpaper", function()
  local cfg = settings.resolve({
    wallpaper_mode = "panel",
    wallpaper_images = { full = "~/walls/city.png" },
    tags = {
      { name = "a", layout = "max", ink = "red" },
      { name = "b", layout = "max", ink = "red", wallpaper = { mode = "full" } },
      { name = "c", layout = "max", ink = "red", wallpaper = { mode = "panel", image = "/srv/c.jpg" } },
      { name = "d", layout = "max", ink = "red", wallpaper = { mode = "pattern" } },
    },
  }, { root = "/opt/vimado/" })

  it("uses the screen default, resolving relative paths against root", function()
    assert.are.same({ mode = "panel", image = "/opt/vimado/wallpapers/cat-warrior.svg", custom = false },
      settings.wallpaper(cfg, 1, "/home/k"))
  end)

  it("lets a tag override the mode, the image, or neither", function()
    assert.are.same({ mode = "full", image = "/home/k/walls/city.png", custom = true }, settings.wallpaper(cfg, 2, "/home/k"))
    assert.are.same({ mode = "panel", image = "/srv/c.jpg", custom = true }, settings.wallpaper(cfg, 3, "/home/k"))
    assert.are.same({ mode = "pattern", custom = true }, settings.wallpaper(cfg, 4, "/home/k"))
  end)

  it("falls back to the default for an unknown tag", function()
    assert.are.equal("panel", settings.wallpaper(cfg, nil, "/home/k").mode)
  end)
end)

describe("settings.replace", function()
  it("swaps the contents of a table in place", function()
    local live = { a = 1, b = 2 }
    local ref = live
    settings.replace(live, { c = 3 })
    assert.are.equal(ref, live)
    assert.are.same({ c = 3 }, live)
  end)
end)

describe("settings ai", function()
  local root = "/opt/vimado/"
  local function check(over) return settings.validate(over, settings.merge(defaults, over)) end

  it("is off by default", function()
    assert.is_false(settings.resolve(nil, { root = root }).ai)
  end)

  it("turns true into vimado AI's own defaults", function()
    assert.are.same({ keybinding = { "Mod4", "g" } }, settings.resolve({ ai = true }, { root = root }).ai)
  end)

  it("passes an options table through unchanged", function()
    local ai = { ollama = { model = "qwen2.5:3b", port = 11434 }, keybinding = { "Mod4", "g" } }
    assert.are.same(ai, settings.resolve({ ai = ai }, { root = root }).ai)
  end)

  it("rejects anything but a boolean or a table", function()
    assert.matches("'ai' must be a boolean or a table", check{ ai = "yes" })
    assert.is_nil(check{ ai = { ollama = { port = 1 } } })
  end)

  it("never loads vimado.ai itself", function()
    package.loaded["vimado.ai"] = nil
    settings.resolve({ ai = true }, { root = root })
    assert.is_nil(package.loaded["vimado.ai"])
  end)
end)

describe("settings mcp", function()
  local root = "/opt/vimado/"
  local function check(over) return settings.validate(over, settings.merge(defaults, over)) end

  it("is off by default", function()
    assert.is_false(settings.resolve(nil, { root = root }).mcp)
  end)

  it("turns true into the default tiers", function()
    assert.are.same({ allow = { "read", "act" } }, settings.resolve({ mcp = true }, { root = root }).mcp)
  end)

  it("fills a missing allow list, keeps an explicit one", function()
    assert.are.same({ allow = { "read", "act" } }, settings.resolve({ mcp = {} }, { root = root }).mcp)
    assert.are.same({ allow = { "read" } }, settings.resolve({ mcp = { allow = { "read" } } }, { root = root }).mcp)
  end)

  it("validates the table up front", function()
    assert.matches("'mcp' must be a boolean or a table", check{ mcp = "yes" })
    assert.are.equal("unknown key 'mcp.socket'", check{ mcp = { socket = "/tmp/s" } })
    assert.matches("'mcp.allow%[1%]' 'eval' is not a tier", check{ mcp = { allow = { "eval" } } })
    assert.is_nil(check{ mcp = { allow = { "read", "screen", "spawn" } } })
  end)

  it("never loads the server itself", function()
    package.loaded["vimado.mcp"] = nil
    settings.resolve({ mcp = true }, { root = root })
    assert.is_nil(package.loaded["vimado.mcp"])
  end)
end)

describe("settings ai keybinding", function()
  local root = "/opt/vimado/"

  it("defaults the chat key to the configured modkey", function()
    assert.are.same({ "Mod1", "g" }, settings.resolve({ modkey = "Mod1", ai = true }, { root = root }).ai.keybinding)
  end)

  it("keeps an explicit chat key", function()
    local ai = settings.resolve({ modkey = "Mod1", ai = { keybinding = { "Mod4", "F1" } } }, { root = root }).ai
    assert.are.same({ "Mod4", "F1" }, ai.keybinding)
  end)
end)

describe("settings modal (#156)", function()
  local root = "/opt/vimado/"
  local function check(over)
    return settings.validate(over, settings.merge(defaults, over))
  end

  it("is on by default (ADR 0014); false still turns it off", function()
    assert.is_true(defaults.modal)
    assert.are.same({ key = "Mod4+semicolon" }, settings.resolve(nil, { root = root }).modal)
    assert.is_false(settings.resolve({ modal = false }, { root = root }).modal)
  end)

  it("takes true or a table, the entry key following modkey", function()
    assert.are.same({ key = "Mod1+semicolon" },
      settings.resolve({ modkey = "Mod1", modal = true }, { root = root }).modal)
    assert.are.same({ key = "Mod4+semicolon" }, settings.resolve({ modal = {} }, { root = root }).modal)
    assert.are.same({ key = "Control+Mod1+m" },
      settings.resolve({ modal = { key = "Control+Mod1+m" } }, { root = root }).modal)
  end)

  it("rejects other types, unknown keys and bad combos", function()
    assert.matches("'modal' must be a boolean or a table", check{ modal = "on" })
    assert.matches("unknown key 'modal.timeout' %(one of: key%)", check{ modal = { timeout = 1 } })
    for _, bad in ipairs({ 1, "", "Mod4+", "Super+semicolon", "Mod4 + a", "+a", "Mod2+semicolon", "Lock+a" }) do
      assert.matches("'modal.key' must be modifiers %(Control, Mod1, Mod3, Mod4, Mod5, Shift%) %+ a keysym",
        check{ modal = { key = bad } })
    end
  end)

  it("rejects a key that types a character without Control or a Mod", function()
    for _, bad in ipairs({ "semicolon", "Shift+semicolon", "a", "space", "Return" }) do
      assert.matches("'modal.key' needs Control or a Mod modifier", check{ modal = { key = bad } })
    end
    for _, ok in ipairs({ "F12", "Shift+F1", "XF86Tools", "Menu", "Control+semicolon", "Mod1+Shift+a" }) do
      assert.is_nil(check{ modal = { key = ok } })
    end
  end)

  it("stays out of the agent's restart overlay: it binds a key", function()
    assert.matches("'modal' can't be overlaid", settings.restart_overlay(defaults, { modal = true }))
  end)
end)

describe("settings.key_combo", function()
  it("splits modifiers from the keysym", function()
    local mods, key = settings.key_combo("Mod4+Shift+semicolon")
    assert.are.same({ "Mod4", "Shift" }, mods)
    assert.are.equal("semicolon", key)
    mods, key = settings.key_combo("F12")
    assert.are.same({}, mods)
    assert.are.equal("F12", key)
  end)
end)

describe("settings keyhint", function()
  local root = "/tmp/vimado-root"

  it("is off by default", function()
    assert.is_false(defaults.keyhint)
    assert.is_false(settings.resolve(nil, { root = root }).keyhint)
  end)

  it("takes a boolean and nothing else", function()
    assert.is_true(settings.resolve({ keyhint = true }, { root = root }).keyhint)
    assert.matches("'keyhint' must be a boolean", settings.validate({ keyhint = "yes" }, defaults))
  end)
end)

describe("settings.overlay", function()
  local function live() return settings.resolve(nil, { root = "/opt/vimado/" }) end
  local function retagged(f)
    local cfg = live()
    local tags = settings.merge({ t = cfg.tags }).t
    f(tags)
    return tags
  end

  it("applies keys that can change without a restart", function()
    local cfg = live()
    local out, keys = settings.overlay(cfg, { global_ink = "cyan", wallpaper_mode = "panel" })
    assert.are.equal("cyan", out.global_ink)
    assert.are.equal("panel", out.wallpaper_mode)
    assert.are.same({ "global_ink", "wallpaper_mode" }, keys)
    assert.are.equal("red", cfg.global_ink)  -- the live table is untouched
  end)

  it("refuses restart-only keys, naming them", function()
    local out, err = settings.overlay(live(), { theme = "manga-yoru", global_ink = "cyan" })
    assert.is_nil(out)
    assert.are.equal("'theme' needs a restart: set it in config.lua", err)
    assert.matches("'mcp' needs a restart", select(2, settings.overlay(live(), { mcp = { allow = { "danger" } } })))
  end)

  it("validates like the startup does", function()
    local out, err = settings.overlay(live(), { global_ink = "pink" })
    assert.is_nil(out)
    assert.matches("'global_ink' must be one of", err)
  end)

  it("takes the whole tag list, changing only ink, layout and wallpaper", function()
    local tags = retagged(function(t) t[2].ink = "cyan"; t[3].layout = "max" end)
    local out = settings.overlay(live(), { tags = tags })
    assert.are.equal("cyan", out.tags[2].ink)
    assert.are.equal("max", out.tags[3].layout)
  end)

  it("refuses a tag list that adds, drops or renames tags", function()
    local fewer = retagged(function(t) t[9] = nil end)
    assert.are.equal("'tags' needs a restart to change the tag count (9)", select(2, settings.overlay(live(), { tags = fewer })))
    local renamed = retagged(function(t) t[1].name = "code" end)
    assert.are.equal("'tags[1].name' needs a restart", select(2, settings.overlay(live(), { tags = renamed })))
  end)
end)

describe("settings.tags_add / tags_remove", function()
  local function live() return settings.resolve(nil, { root = "/opt/vimado/" }) end
  local function eight()
    local cfg = live()
    cfg.tags[9] = nil
    return cfg
  end

  it("appends a tag with the global ink by default, leaving the live table alone", function()
    local cfg = eight()
    local tags = assert(settings.tags_add(cfg, { name = "scratch" }))
    assert.are.equal(9, #tags)
    assert.are.same({ name = "scratch", ink = cfg.global_ink }, tags[9])
    assert.are.equal(8, #cfg.tags)
  end)

  it("validates the new tag and caps the list at 9", function()
    assert.matches("'tags%[9%]%.ink' must be one of", select(2, settings.tags_add(eight(), { name = "x", ink = "pink" })))
    assert.matches("'tags%[9%]%.layout' must be one of", select(2, settings.tags_add(eight(), { name = "x", layout = "grid" })))
    assert.are.equal("vimado has 9 tags already (mod+1..9)", select(2, settings.tags_add(live(), { name = "x" })))
    local cfg = eight()
    assert.are.equal(("a tag named '%s' exists"):format(cfg.tags[1].name),
      select(2, settings.tags_add(cfg, { name = cfg.tags[1].name })))
  end)

  it("removes a tag and shifts app_tags past it", function()
    local cfg = live()
    cfg.app_tags = { firefox = 3, gimp = 5, mpv = 2 }
    local tags, app_tags = assert(settings.tags_remove(cfg, 3))
    assert.are.equal(8, #tags)
    assert.are.equal(cfg.tags[4].name, tags[3].name)
    assert.are.same({ gimp = 4, mpv = 2 }, app_tags)
    assert.are.equal(9, #cfg.tags)
  end)

  it("keeps the last tag and names a missing one", function()
    local cfg = live()
    cfg.tags = { cfg.tags[1] }
    assert.are.equal("the last tag can't go", select(2, settings.tags_remove(cfg, 1)))
    assert.are.equal("no tag 4", select(2, settings.tags_remove(cfg, 4)))
  end)
end)

describe("settings vimado_restart overlay", function()
  local function live() return settings.resolve(nil, { root = "/opt/vimado/" }) end

  it("takes restart-only looks, validated", function()
    assert.is_nil(settings.restart_overlay(live(), { theme = "nahui-paper", density = "tv", keyhint = true }))
    assert.matches("'density' must be one of", settings.restart_overlay(live(), { density = "huge" }))
  end)

  it("refuses what runs commands, grants the agent more or writes outside the session", function()
    for _, k in ipairs({ "mcp", "ai", "power", "terminal", "editor", "file_manager", "screenshot_cmd", "modkey", "kitty", "qt" }) do
      assert.are.equal(("'%s' can't be overlaid: set it in config.lua"):format(k),
        settings.restart_overlay(live(), { [k] = defaults[k] or true }))
    end
  end)

  it("layers over config.lua and under setup opts, and lists the keys still in effect", function()
    local user = tmpfile('return { theme = "manga-yoru", global_ink = "green" }')
    local cfg = settings.resolve({ global_ink = "blue" },
      { root = "/r/", path = user, overlay = { theme = "nahui-paper", global_ink = "cyan" } })
    os.remove(user)
    assert.are.equal("nahui-paper", cfg.theme)
    assert.are.equal("blue", cfg.global_ink)
    assert.are.same({ "theme" }, cfg.overlaid)  -- opts set global_ink
  end)

  it("skips a bad overlay with a warning, keeping config.lua", function()
    local cfg, warn = settings.resolve(nil, { root = "/r/", overlay = { mcp = { allow = { "danger" } } } })
    assert.is_false(cfg.mcp)
    assert.is_nil(cfg.overlaid)
    assert.matches("vimado_restart overlay: 'mcp' can't be overlaid", warn)
  end)

  it("loads the JSON file, or nothing", function()
    local path = tmpfile('{"theme":"nahui-midnight","tags":[{"name":"a","ink":"red"}]}')
    local t = assert(settings.load_overlay(path))
    assert.are.equal("nahui-midnight", t.theme)
    assert.are.equal("a", t.tags[1].name)
    local f = assert(io.open(path, "w")); f:write("[1,"); f:close()
    assert.matches(path, select(2, settings.load_overlay(path)), nil, true)
    os.remove(path)
    assert.is_nil(select(2, settings.load_overlay(path)))
  end)
end)

describe("settings keys (ADR 0014)", function()
  local function check(over)
    return settings.validate(over, settings.merge(defaults, over))
  end

  it("takes combos (mod standing for modkey) and false, merging across layers", function()
    assert.is_nil(check{ keys = { ["focus next"] = "mod+n", ["toggle mark"] = false, mute = "XF86AudioMute" } })
    local user = settings.merge(defaults, { keys = { ["toggle mark"] = false } })
    local cfg = settings.merge(user, { keys = { ["focus next"] = "Mod1+n" } })
    assert.are.same({ ["toggle mark"] = false, ["focus next"] = "Mod1+n" }, cfg.keys)
  end)

  it("rejects a bad combo or value, naming the id", function()
    assert.matches("'keys%[\"focus next\"%]' needs Control or a Mod modifier", check{ keys = { ["focus next"] = "n" } })
    assert.matches("'keys%[\"x\"%]' must be modifiers .*, or false", check{ keys = { x = true } })
    assert.matches("'keys' must be a table", check{ keys = "mod+n" })
  end)

  it("rejects an id that isn't a string (review of #211)", function()
    assert.are.equal("'keys' ids must be strings (an awful.key description), got number 1",
      check{ keys = { [1] = false } })
    assert.are.equal("'keys' ids must be strings (an awful.key description), got number 1",
      check{ keys = { "mod+n" } })
  end)
end)
