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
    local out = settings.merge({ wallpaper_images = { panel = "p", full = "f" } },
                               { wallpaper_images = { panel = false, x = false } })
    assert.are.same({ full = "f" }, out.wallpaper_images)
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

  it("takes palette.lua as a bool, default on like vanilla's mod+x (#270)", function()
    assert.is_true(defaults.palette.lua)
    assert.is_nil(check{ palette = { lua = false } })
    assert.matches("'palette.lua' must be a boolean", check{ palette = { lua = "yes" } })
    assert.matches("'palette.shell' must be a boolean", check{ palette = { shell = 1 } })
    assert.matches("'palette.launcher_run' must be a boolean", check{ palette = { launcher_run = "no" } })
    assert.matches("unknown key 'palette.x'", check{ palette = { x = true } })
  end)

  it("takes palette.view as a view or one by source, the launcher a grid (#510)", function()
    assert.are.same({ launcher = "grid" }, defaults.palette.view)
    assert.is_nil(check{ palette = { view = "list" } })
    assert.is_nil(check{ palette = { view = { dmenu = "grid", media = "list" } } })
    assert.matches("'palette.view' must be one of", check{ palette = { view = "tiles" } })
    assert.matches("unknown key 'palette.view.apps'", check{ palette = { view = { apps = "grid" } } })
  end)

  it("merges a palette.view table over the default; a string replaces it (#510)", function()
    local view = settings.merge(defaults, { palette = { view = { dmenu = "grid" } } }).palette.view
    assert.are.same({ launcher = "grid", dmenu = "grid" }, view)
    assert.are.equal("list", settings.merge(defaults, { palette = { view = "list" } }).palette.view)
    assert.are.same({ launcher = "list" },
      settings.merge(defaults, { palette = { view = { launcher = "list" } } }).palette.view)
  end)

  it("keeps palette.lua out of the agent's restart overlay (#270)", function()
    assert.is_nil(settings.RESTART_KEYS.palette)
    assert.matches("'palette' can't be overlaid", settings.restart_overlay(defaults, { palette = { lua = true } }))
  end)

  it("takes tasklist.max_chars as a whole character count, default 12 (#322)", function()
    assert.are.same({ max_chars = 12 }, defaults.tasklist)
    assert.is_nil(check{ tasklist = { max_chars = 2 } })
    assert.is_nil(check{ tasklist = { max_chars = 40 } })
    for _, bad in ipairs{ 1, 0, -3, 7.5, "12", false } do
      assert.matches("'tasklist.max_chars' must be a whole number", check{ tasklist = { max_chars = bad } })
    end
    assert.matches("unknown key 'tasklist.x'", check{ tasklist = { x = 1 } })
    assert.matches("'tasklist' must be a table", check{ tasklist = 12 })
    assert.is_nil(settings.restart_overlay(defaults, { tasklist = { max_chars = 8 } }))
  end)

  it("takes titlebar.props as a list of property ids, all by default (#321)", function()
    assert.are.same(require("vimado.clientprops").ORDER, defaults.titlebar.props)
    assert.is_nil(check{ titlebar = { props = { "master", "frozen" } } })
    assert.is_nil(check{ titlebar = { props = {} } })
    assert.are.same({}, settings.merge(defaults, { titlebar = { props = {} } }).titlebar.props)
    assert.matches("'titlebar.props' must list property ids", check{ titlebar = { props = { "master", "nope" } } })
    assert.matches("'titlebar.props' must list property ids", check{ titlebar = { props = { master = true } } })
    assert.matches("'titlebar.props' must be a list", check{ titlebar = { props = "master" } })
    assert.matches("'titlebar.props' lists \"agent\" twice", check{ titlebar = { props = { "agent", "agent" } } })
    assert.is_false(defaults.titlebar.foot)
    assert.is_nil(check{ titlebar = { foot = true } })
    assert.matches("'titlebar.foot' must be a boolean", check{ titlebar = { foot = "yes" } })
    assert.matches("unknown key 'titlebar.x'", check{ titlebar = { x = 1 } })
    assert.matches("'titlebar' must be a table", check{ titlebar = true })
    assert.is_nil(settings.restart_overlay(defaults, { titlebar = { props = { "master" } } }))
  end)

  it("takes client_actions as false or a list of action ids (#323)", function()
    assert.is_nil(check{ client_actions = false })
    assert.is_nil(check{ client_actions = { "close", "line" } })
    assert.are.same({ "mark" }, settings.merge(defaults, { client_actions = { "mark" } }).client_actions)
    assert.is_false(settings.merge(defaults, { client_actions = false }).client_actions)
    assert.matches("'client_actions' must be false or a list", check{ client_actions = true })
    assert.matches("'client_actions' must be a boolean or a table", check{ client_actions = "close" })
    assert.matches("unknown action \"kill\"", check{ client_actions = { "kill" } })
  end)

  it("takes wibar.tasklist_min as a whole client count, default 2 (#168)", function()
    assert.are.equal(2, defaults.wibar.tasklist_min)
    assert.are.equal("%d %b %H:%M", defaults.wibar.clock_format)
    assert.is_true(defaults.wibar.focus_edge)
    assert.is_nil(check{ wibar = { tasklist_min = 0 } })
    assert.is_nil(check{ wibar = { tasklist_min = 3 } })
    for _, bad in ipairs{ -1, 1.5, "2", false } do
      assert.matches("'wibar.tasklist_min' must be a whole number", check{ wibar = { tasklist_min = bad } })
    end
    assert.matches("unknown key 'wibar.x'", check{ wibar = { x = 1 } })
    assert.is_nil(check{ wibar = { clock_format = "%H:%M" } })
    assert.is_nil(check{ wibar = { focus_edge = false } })
    assert.matches("'wibar.focus_edge' must be true or false", check{ wibar = { focus_edge = "yes" } })
    for _, bad in ipairs{ "", 5, false } do
      assert.matches("'wibar.clock_format' must be a non%-empty", check{ wibar = { clock_format = bad } })
    end
  end)

  it("takes the dock knob (#646), merged over its defaults", function()
    assert.are.same({ size = 1 / 3, snap = false }, defaults.dock)
    assert.is_nil(check{ dock = { size = 0.5 } })
    assert.is_nil(check{ dock = { snap = true } })
    assert.matches("'dock.snap' must be true or false", check{ dock = { snap = 1 } })
    assert.matches("unknown key 'dock.snp'", check{ dock = { snp = true } })
    assert.matches("'dock.size' must be a number", check{ dock = { size = 2 } })
  end)

  it("takes the zen knob (#331), merged over its defaults", function()
    assert.are.same({ on = false, scope = "global", titlebar = "top", size = 14 }, defaults.zen)
    assert.is_nil(check{ zen = { scope = "line", titlebar = "bottom" } })
    assert.matches("unknown key 'zen.hide'", check{ zen = { hide = true } })
    assert.matches("'zen.scope' must be one of", check{ zen = { scope = "tag" } })
    assert.matches("'zen.size' must be a whole number", check{ zen = { size = 2 } })
  end)

  it("takes line_rules, a list (#228)", function()
    assert.are.same({}, defaults.line_rules)
    assert.is_nil(check{ line_rules = { { class = "firefox", line = "web", follow = true } } })
    assert.matches("'line_rules' must be a list", check{ line_rules = { web = { class = "firefox" } } }, 1, true)
    assert.matches("'line_rules[1]' needs a class", check{ line_rules = { { line = "web" } } }, 1, true)
    assert.matches("'line_rules' must be a table", check{ line_rules = "web" }, 1, true)
  end)

  it("takes osk.cmd, an external keyboard's program or argv (#466)", function()
    assert.are.same({ enabled = true, layout = "terminal" }, defaults.osk)
    assert.is_nil(check{ osk = { cmd = "onboard" } })
    assert.is_nil(check{ osk = { cmd = { "wvkbd-mobintl", "-L", "300" } } })
    assert.matches("'osk.cmd' is a string with spaces", check{ osk = { cmd = "wvkbd-mobintl -L 300" } }, 1, true)
    assert.matches("'osk.cmd' must be", check{ osk = { cmd = {} } }, 1, true)
    assert.matches("'osk.cmd' must be a list of strings", check{ osk = { cmd = { "onboard", 3 } } }, 1, true)
    assert.matches("'osk' must be", check{ osk = "onboard" }, 1, true)
  end)

  it("takes autostart, a list of commands (#458)", function()
    assert.are.same({}, defaults.autostart)
    assert.is_nil(check{ autostart = { "kwalletd6", { "nextcloud", "--background" } } })
    assert.matches("'autostart[1]' must be", check{ autostart = { 3 } }, 1, true)
    assert.matches("'autostart' must be a table", check{ autostart = "nextcloud" }, 1, true)
    assert.is_nil(settings.RESTART_KEYS.autostart)  -- it runs commands
  end)

  it("takes a fold flag per monitoring widget (#326)", function()
    assert.is_true(defaults.fold.cpu)
    assert.is_nil(check{ fold = { cpu = false } })
    assert.matches("unknown key 'fold.disk'", check{ fold = { disk = true } })
    assert.matches("'fold.vol' must be a boolean", check{ fold = { vol = 1 } })
  end)

  it("takes battery thresholds as whole percents, critical <= low (#84)", function()
    assert.are.same({ low = 15, critical = 5 }, defaults.battery)
    assert.is_nil(check{ battery = { low = 20 } })
    assert.matches("'battery.low' must be a whole percent", check{ battery = { low = 101 } })
    assert.matches("'battery.critical' must be a whole percent", check{ battery = { critical = 2.5 } })
    assert.matches("unknown key 'battery.warn'", check{ battery = { warn = 10 } })
    assert.matches("'battery.critical' must not be above", check{ battery = { low = 4 } })
  end)

  it("takes scroll settings: edge, widths and sidescrolloff (#611)", function()
    assert.are.same({ edge = "tabs", widths = { 1 / 3, 1 / 2, 2 / 3 }, sidescrolloff = 0 }, defaults.scroll)
    assert.is_nil(check{ scroll = { edge = "cut" } })
    assert.is_nil(check{ scroll = { widths = { 1 / 4, 3 / 4 } } })
    assert.is_nil(check{ scroll = { sidescrolloff = 2 } })
    assert.matches("'scroll.edge' must be one of: cut, tabs", check{ scroll = { edge = "both" } })
    assert.matches("unknown key 'scroll.margin'", check{ scroll = { margin = 8 } })
    assert.matches("'scroll.widths' must be a list of fractions", check{ scroll = { widths = "half" } })
    assert.matches("'scroll.widths%[2%]' must be a fraction", check{ scroll = { widths = { 1 / 2, 1.2 } } })
    assert.matches("'scroll.sidescrolloff' must be a whole number", check{ scroll = { sidescrolloff = -1 } })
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

  it("accepts a day/night pair and checks its ids and times (#286)", function()
    assert.is_nil(check{ theme = { day = "manga-kami", night = "manga-yoru" } })
    assert.is_nil(check{ theme = { day = "nahui-paper", night = "nahui-midnight",
      at = { day = "07:00", night = "19:30" }, defer = "idle" } })
    assert.is_nil(check{ theme = { day = "nahui-aero", night = "nahui-vaporwave" } })
    assert.matches("'theme.night' \"sepia\" is not a theme", check{ theme = { day = "manga-kami", night = "sepia" } })
    assert.matches("'theme.day' \"paper\" was renamed to \"manga%-kami\"",
      check{ theme = { day = "paper", night = "manga-yoru" } })
    assert.matches("'theme.at.night' must be", check{ theme = { day = "manga-kami", night = "manga-yoru",
      at = { day = "07:00", night = "7pm" } } })
    assert.matches("'theme' must be a string or a table", check{ theme = 3 })
  end)

  it("rejects unknown theme and inks", function()
    assert.matches("theme", check{ theme = "sepia" })
    assert.matches("global_ink", check{ global_ink = "pink" })
  end)

  it("accepts the keys dynamic lines retired, type-checked only (ADR 0015)", function()
    assert.is_nil(check{ tags = { { name = "a", layout = "grid", ink = "pink" } } })
    assert.is_nil(check{ app_tags = { gimp = 42 } })
    assert.is_nil(check{ tag_inks = false })
    assert.matches("'tags' must be a table", check{ tags = "dev" }, 1, true)
    assert.matches("'tag_inks' must be a boolean", check{ tag_inks = 1 }, 1, true)
  end)

  it("takes max_lines 1..100", function()
    assert.is_nil(check{ max_lines = 5 })
    assert.matches("'max_lines' must be a whole number 1..100", check{ max_lines = 0 }, 1, true)
    assert.matches("'max_lines' must be a whole number 1..100", check{ max_lines = 2.5 }, 1, true)
  end)

  it("rejects bad wallpaper modes and images", function()
    assert.is_nil(check{ wallpaper_mode = "full", wallpaper_images = { panel = "~/p.png", full = false } })
    assert.matches("'wallpaper_mode' must be one of: full, panel, pattern", check{ wallpaper_mode = "tile" }, 1, true)
    assert.matches("'wallpaper_images.pattern'", check{ wallpaper_images = { pattern = "x.png" } }, 1, true)
    assert.matches("'wallpaper_images.full' must be a path or a table", check{ wallpaper_images = { full = 3 } }, 1, true)
    assert.is_nil(check{ wallpaper_images = { full = { dir = "~/w", portrait = "~/p", interval = 5 } } })
    assert.matches("'wallpaper_images.full.interval' must be", check{ wallpaper_images = { full = { dir = "w", interval = 1 } } }, 1, true)
  end)
end)

describe("settings.tag_layout", function()
  it("keeps a tag's own layout", function()
    assert.are.equal("max", settings.tag_layout({ layout = "max" }))
    assert.are.equal("tile", settings.tag_layout({ layout = "tile" }))
  end)

  it("defaults to scroll", function()
    assert.are.equal("scroll", settings.tag_layout({}))
  end)

  it("resolves every layout name it knows", function()
    for name in pairs(settings.LAYOUTS) do
      assert.are.equal(name, settings.tag_layout({ layout = name }, false))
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

describe("config modules (#648)", function()
  local dir, saved_path
  local function write(rel, body)
    os.execute("mkdir -p '" .. (dir .. "/" .. rel):match("^(.*)/") .. "'")
    local f = assert(io.open(dir .. "/" .. rel, "w")); f:write(body); f:close()
  end
  before_each(function()
    saved_path = package.path
    local p = os.tmpname(); os.remove(p)
    dir = p .. ".d"
    assert(os.execute("mkdir -p '" .. dir .. "'"))
  end)
  after_each(function()
    package.path = saved_path
    settings.uninstall_searchers()
    package.loaded["mine.bar"], package.loaded["mine.baz"], package.loaded["mine"] = nil, nil, nil
    os.execute("rm -rf '" .. dir .. "'")
  end)

  it("builds the module templates", function()
    assert.are.equal("/c/?.lua;/c/?/init.lua", settings.module_path("/c"))
  end)

  it("never resolves vimado.* from the config dir", function()
    assert.is_true(settings.reserved("vimado"))
    assert.is_true(settings.reserved("vimado.palette"))
    assert.is_false(settings.reserved("vimadofoo"))
    assert.is_true(settings.reserved("vimado/palette"))
    assert.is_false(settings.reserved("mine.vimado"))
    write("vimado/palette.lua", "return 'fake'")
    local find = settings.config_searcher(settings.module_path(dir))
    assert.is_string(find("vimado.palette"))
    write("mine/bar.lua", "return 1")
    assert.is_function(find("mine.bar"))
    assert.is_string(find("mine.none"))
  end)

  it("leaves package.path alone and installs one searcher per dir", function()
    write("config.lua", "return {}")
    local n = #(package.searchers or package.loaders)
    settings.load_user(dir .. "/config.lua")
    settings.load_user(dir .. "/config.lua", true)
    assert.are.equal(saved_path, package.path)
    assert.are.equal(n + 1, #(package.searchers or package.loaders))
  end)

  it("loads a module beside config.lua and lists its file", function()
    write("mine/bar.lua", "return { theme = 'manga-yoru' }")
    write("mine/init.lua", "return { n = 1 }")
    write("config.lua", "local m = require('mine'); return { theme = require('mine.bar').theme }")
    local t, err, mods = settings.load_user(dir .. "/config.lua")
    assert.is_nil(err)
    assert.are.same({ theme = "manga-yoru" }, t)
    assert.are.same({ dir .. "/mine/bar.lua", dir .. "/mine/init.lua" }, mods)
    -- startup keeps them loaded: a later require gets the same table
    assert.is_table(package.loaded["mine.bar"])
  end)

  it("loads a config kept beside a vimado/ dir (the checkout), with vimado's own modules", function()
    write("vimado/palette.lua", "return 'fake'")
    write("vimado/zz_only_here.lua", "return 'fake'")
    write("mine/bar.lua", "return { theme = 'manga-yoru' }")
    write("config.lua", [[
      assert(require("vimado.palette") ~= "fake")
      assert(not pcall(require, "vimado.zz_only_here"))
      return require("mine.bar")]])
    local t, err, mods = settings.load_user(dir .. "/config.lua")
    assert.is_nil(err)
    assert.are.same({ theme = "manga-yoru" }, t)
    assert.are.same({ dir .. "/mine/bar.lua" }, mods)
    assert.is_nil(package.loaded["vimado.zz_only_here"])
  end)

  it("names a failing module's path", function()
    write("mine/bar.lua", "return {")
    write("config.lua", "return require('mine.bar')")
    local _, err, mods = settings.load_user(dir .. "/config.lua")
    assert.truthy(err:find(dir .. "/mine/bar.lua", 1, true))
    assert.are.same({ dir .. "/mine/bar.lua" }, mods)
    write("mine/bar.lua", "error('boom')")
    _, err = settings.load_user(dir .. "/config.lua")
    assert.truthy(err:find("mine/bar.lua:1: boom", 1, true))
  end)

  it("check_user reads modules as saved now and leaves package.loaded alone", function()
    write("mine/bar.lua", "return { theme = 'manga-yoru' }")
    write("config.lua", "return { theme = require('mine.bar').theme }")
    assert.is_table((settings.load_user(dir .. "/config.lua")))
    local live = package.loaded["mine.bar"]
    write("mine/bar.lua", "return { theme = 1 }")
    write("mine/baz.lua", "return {}")
    write("config.lua", "require('mine.baz'); return { theme = require('mine.bar').theme }")
    local err, mods = settings.check_user(dir .. "/config.lua")
    assert.is_string(err)
    assert.are.same({ dir .. "/mine/bar.lua", dir .. "/mine/baz.lua" }, mods)
    assert.are.equal(live, package.loaded["mine.bar"])
    assert.is_nil(package.loaded["mine.baz"])
  end)

  it("resolve() records the modules for reload_on_save", function()
    write("mine/bar.lua", "return {}")
    write("config.lua", "require('mine.bar'); return {}")
    local cfg = settings.resolve(nil, { root = "/r/", path = dir .. "/config.lua" })
    assert.are.same({ dir .. "/mine/bar.lua" }, cfg.user_modules)
    assert.are.same({}, settings.resolve(nil, { root = "/r/" }).user_modules)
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

  it("ignores and warns about the keys dynamic lines retired (ADR 0015)", function()
    local p = tmpfile('return { tags = { { name = "dev", ink = "blue" } }, app_tags = { kitty = 1 }, theme = "manga-yoru" }')
    local cfg, warn = settings.resolve(nil, { root = root, path = p })
    assert.are.equal("manga-yoru", cfg.theme)
    assert.is_nil(cfg.tags)
    assert.is_nil(cfg.app_tags)
    assert.matches("'tags' is ignored", warn, 1, true)
    assert.matches("'app_tags' is ignored", warn, 1, true)
    assert.matches("line_rules route apps", warn, 1, true)
    assert.is_nil(warn:find("skipped", 1, true))
    os.remove(p)
  end)

  it("loads the old aux_bar key as gutter and warns (#324)", function()
    local p = tmpfile('return { aux_bar = false, terminal = "foot" }')
    local cfg, warn = settings.resolve(nil, { root = root, path = p })
    assert.is_false(cfg.gutter)
    assert.is_nil(cfg.aux_bar)
    assert.are.equal("foot", cfg.terminal)
    assert.matches("'aux_bar' is deprecated: use 'gutter'", warn, 1, true)
    assert.is_nil(warn:find("skipped", 1, true))
    os.remove(p)
  end)

  it("lets gutter win over a stale aux_bar, in the file and in setup{}", function()
    local p = tmpfile('return { aux_bar = false, gutter = true }')
    local cfg = settings.resolve(nil, { root = root, path = p })
    assert.is_true(cfg.gutter)
    os.remove(p)
    local cfg2, warn = settings.resolve({ aux_bar = false }, { root = root })
    assert.is_false(cfg2.gutter)
    assert.matches("vimado.setup: 'aux_bar' is deprecated", warn, 1, true)
    assert.is_nil(settings.check_user(tmpfile('return { aux_bar = true }')))
  end)

  it("loads the nahui-forest theme ids as nahui-vivid and warns (#520)", function()
    local p = tmpfile('return { theme = "nahui-forest-light" }')
    local cfg, warn = settings.resolve(nil, { root = root, path = p })
    assert.are.equal("nahui-vivid-light", cfg.theme)
    assert.are.equal(p .. ": 'theme' \"nahui-forest-light\" is deprecated: use \"nahui-vivid-light\"", warn)
    assert.is_nil(settings.check_user(p))
    os.remove(p)
    local cfg2, warn2 = settings.resolve({ theme = "nahui-forest" }, { root = root })
    assert.are.equal("nahui-vivid", cfg2.theme)
    assert.matches("vimado.setup: 'theme' \"nahui-forest\" is deprecated", warn2, 1, true)
  end)

  it("aliases the ids of a day/night pair, leaving the user's table alone (#520)", function()
    local pair = { day = "nahui-forest-light", night = "nahui-forest" }
    local cfg, warn = settings.resolve({ theme = pair }, { root = root })
    assert.are.same({ day = "nahui-vivid-light", night = "nahui-vivid" }, cfg.theme_pair)
    assert.are.equal("nahui-vivid-light", cfg.theme)
    assert.matches("'theme.day' \"nahui-forest-light\" is deprecated", warn, 1, true)
    assert.matches("'theme.night' \"nahui-forest\" is deprecated", warn, 1, true)
    assert.are.equal("nahui-forest", pair.night)
    local _, none = settings.resolve({ theme = { day = "nahui-paper", night = "nahui-vivid" } }, { root = root })
    assert.is_nil(none)
  end)

  it("warns about retired keys in setup{} opts too", function()
    local cfg, warn = settings.resolve({ tag_inks = true }, { root = root })
    assert.is_nil(cfg.tag_inks)
    assert.matches("vimado.setup: 'tag_inks' is ignored", warn, 1, true)
  end)

  it("refuses a retired key in the vimado_restart overlay, with a warning", function()
    local cfg, warn = settings.resolve(nil, { root = root, overlay = { tags = {} } })
    assert.is_nil(cfg.tags)
    assert.matches("vimado_restart overlay: 'tags' can't be overlaid", warn, 1, true)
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

  it("keeps a day/night pair as theme_pair, theme its day id", function()
    local pair = { day = "manga-kami", night = "manga-yoru", at = { day = "07:00", night = "19:30" } }
    local cfg = settings.resolve({ theme = pair }, { root = root })
    assert.are.equal("manga-kami", cfg.theme)
    assert.are.same(pair, cfg.theme_pair)
    assert.is_nil(settings.resolve(nil, { root = root }).theme_pair)
  end)
end)

describe("settings.wallpaper", function()
  local cfg = settings.resolve({
    wallpaper_mode = "panel",
    wallpaper_images = { full = "~/walls/city.png" },
  }, { root = "/opt/vimado/" })

  it("uses the screen default, resolving relative paths against root", function()
    assert.are.same({ mode = "panel", image = "/opt/vimado/wallpapers/cat-warrior.svg", stock = true },
      settings.wallpaper(cfg, "/home/k"))
  end)

  it("marks the bundled image stock, a user's own not", function()
    local full = settings.merge(cfg, { wallpaper_mode = "full" })
    assert.is_nil(settings.wallpaper(full, "/home/k").stock)
    local own = settings.merge(cfg, { wallpaper_images = { panel = "~/p.png" } })
    assert.is_nil(settings.wallpaper(own, "/home/k").stock)
  end)

  it("expands ~ and drops the image for the pattern", function()
    local full = settings.merge(cfg, { wallpaper_mode = "full" })
    assert.are.same({ mode = "full", image = "/home/k/walls/city.png" }, settings.wallpaper(full, "/home/k"))
    local pat = settings.merge(cfg, { wallpaper_mode = "pattern" })
    assert.are.same({ mode = "pattern" }, settings.wallpaper(pat, "/home/k"))
    local rot = settings.merge(cfg, { wallpaper_mode = "full",
      wallpaper_images = { full = { dir = "~/w", portrait = "walls" } } })
    assert.are.same({ mode = "full", rotate = { dir = "/home/k/w", portrait = "/opt/vimado/walls",
      interval = 60, order = "random" } }, settings.wallpaper(rot, "/home/k"))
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
    assert.are.same({ key = "Mod4+semicolon", reveal = true, bar_edge = true }, settings.resolve(nil, { root = root }).modal)
    assert.is_false(settings.resolve({ modal = false }, { root = root }).modal)
  end)

  it("takes true or a table, the entry key following modkey", function()
    assert.are.same({ key = "Mod1+semicolon", reveal = true, bar_edge = true },
      settings.resolve({ modkey = "Mod1", modal = true }, { root = root }).modal)
    assert.are.same({ key = "Mod4+semicolon", reveal = true, bar_edge = true }, settings.resolve({ modal = {} }, { root = root }).modal)
    assert.are.same({ key = "Control+Mod1+m", reveal = true, bar_edge = true },
      settings.resolve({ modal = { key = "Control+Mod1+m" } }, { root = root }).modal)
  end)

  it("reveals the bars over fullscreen clients unless reveal = false (#328)", function()
    assert.is_false(settings.resolve({ modal = { reveal = false } }, { root = root }).modal.reveal)
    assert.matches("'modal.reveal' must be a boolean", check{ modal = { reveal = "no" } })
    assert.is_true(settings.resolve({}, { root = root }).modal.bar_edge)
    assert.is_false(settings.resolve({ modal = { bar_edge = false } }, { root = root }).modal.bar_edge)
    assert.matches("'modal.bar_edge' must be a boolean", check{ modal = { bar_edge = 1 } })
  end)

  it("rejects other types, unknown keys and bad combos", function()
    assert.matches("'modal' must be a boolean or a table", check{ modal = "on" })
    assert.matches("unknown key 'modal.timeout' %(one of: bar_edge, key, reveal%)", check{ modal = { timeout = 1 } })
    for _, bad in ipairs({ 1, "", "Mod4+", "Hyper+semicolon", "Mod4 + a", "+a", "Mod2+semicolon", "Lock+a" }) do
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

  it("takes modifiers in any case, returning X's spelling (#285)", function()
    assert.are.same({ "Mod4", "Shift" }, (settings.key_combo("mod4+shift+c")))
    assert.are.same({ "Control", "Mod1" }, (settings.key_combo("CONTROL+MOD1+t")))
    assert.are.same({ "Mod4", "Shift" }, (settings.key_combo("mod+SHIFT+c", "Mod4")))
    assert.are.same({ "Mod4", "Shift" }, (settings.key_combo("MOD+Shift+c", "Mod4")))
  end)

  it("takes the aliases ctrl, alt, super and win (#285)", function()
    assert.are.same({ "Control" }, (settings.key_combo("ctrl+x")))
    assert.are.same({ "Control" }, (settings.key_combo("Ctrl+x")))
    assert.are.same({ "Mod1" }, (settings.key_combo("alt+x")))
    assert.are.same({ "Mod1" }, (settings.key_combo("ALT+x")))
    assert.are.same({ "Mod4" }, (settings.key_combo("super+x")))
    assert.are.same({ "Mod4" }, (settings.key_combo("win+x")))
    -- alt / super are Mod1 / Mod4 whatever modkey is
    assert.are.same({ "Mod1", "Mod4" }, (settings.key_combo("mod+super+x", "Mod1")))
  end)

  it("still rejects an unknown modifier with the usage", function()
    local ok, why = settings.key_combo("hyper+x")
    assert.is_nil(ok)
    assert.matches("must be modifiers %(", why)
    assert.is_nil((settings.key_combo("mod+x")))   -- no modkey: mod is unknown
  end)

  it("keeps the key part's case", function()
    local _, key = settings.key_combo("mod+J", "Mod4")
    assert.are.equal("J", key)
    _, key = settings.key_combo("ctrl+j")
    assert.are.equal("j", key)
  end)

  it("validates a keys table written in lower case (#285)", function()
    local over = { keys = {
      ["mod+shift+c"] = { "Control+w", "c" },
      ["ctrl+alt+t"] = { "s", "t" },
    } }
    assert.is_nil(settings.validate(over, settings.merge(defaults, over)))
  end)
end)

describe("settings keyhint", function()
  local root = "/tmp/vimado-root"

  it("is off by default", function()
    assert.is_false(defaults.keyhint)
    assert.is_false(settings.resolve(nil, { root = root }).keyhint)
  end)

  it("takes a boolean or a trigger table (#220)", function()
    assert.is_true(settings.resolve({ keyhint = true }, { root = root }).keyhint)
    assert.matches("'keyhint' must be a boolean or a table", settings.validate({ keyhint = "yes" }, defaults))
  end)
end)

describe("settings.overlay", function()
  local function live() return settings.resolve(nil, { root = "/opt/vimado/" }) end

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

  it("refuses the retired tags (ADR 0015)", function()
    assert.matches("'tags' needs a restart", select(2, settings.overlay(live(), { tags = {} })))
  end)
end)

describe("settings vimado_restart overlay", function()
  local function live() return settings.resolve(nil, { root = "/opt/vimado/" }) end

  it("takes restart-only looks, validated", function()
    assert.is_nil(settings.restart_overlay(live(), { theme = "nahui-paper", density = "tv", keyhint = true }))
    assert.matches("'density' must be one of", settings.restart_overlay(live(), { density = "huge" }))
  end)

  it("takes long_press auto | true | false (#575)", function()
    assert.equals("auto", live().long_press)
    assert.is_nil(settings.restart_overlay(live(), { long_press = true }))
    assert.is_nil(settings.restart_overlay(live(), { long_press = false }))
    assert.matches("'long_press' must be", settings.restart_overlay(live(), { long_press = "on" }))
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

  it("takes a combo -> a key path of normal mode (review #241)", function()
    assert.is_nil(check{ keys = { ["mod+F1"] = { "Z", "s" } } })
    assert.matches("'keys%[\"show keybinds\"%]': a key path needs a combo as its key",
      check{ keys = { ["show keybinds"] = { "Z", "s" } } })
    assert.matches("must be a key path", check{ keys = { ["mod+F1"] = {} } })
    assert.matches("must be a list of key names", check{ keys = { ["mod+F1"] = { "Z", 3 } } })
  end)

  it("rejects an id that isn't a string (review of #211)", function()
    assert.are.equal("'keys' ids must be strings (an awful.key description), got number 1",
      check{ keys = { [1] = false } })
    assert.are.equal("'keys' ids must be strings (an awful.key description), got number 1",
      check{ keys = { "mod+n" } })
  end)
end)

describe("settings user actions (#288)", function()
  local function check(over)
    return settings.validate(over, settings.merge(defaults, over))
  end
  local fn = function() end

  it("takes a `keys` action on a combo: run is a function, a shell command or an argv list", function()
    assert.is_nil(check{ keys = { ["mod+F12"] = { label = "term", run = fn },
      ["mod+F11"] = { label = "top", run = "kitty -e btop" }, ["mod+F10"] = { label = "x", run = { "xterm" } } } })
  end)

  it("rejects a bad `keys` action, naming it", function()
    assert.matches("'keys%[\"term\"%]': an action needs a combo as its key",
      check{ keys = { term = { label = "term", run = fn } } })
    assert.are.equal("'keys[\"mod+F12\"]' needs a label (the keyhint and Zs text)",
      check{ keys = { ["mod+F12"] = { run = fn } } })
    assert.matches("'keys%[\"mod%+F12\"%]'.run must be a function, a shell command or an argv list",
      check{ keys = { ["mod+F12"] = { label = "x", run = "" } } })
    assert.matches("run must be", check{ keys = { ["mod+F12"] = { label = "x", run = { 1 } } } })
    assert.matches("run must be", check{ keys = { ["mod+F12"] = { label = "x", run = {} } } })
    assert.matches("unknown field 'global' %(one of: label, run%)",
      check{ keys = { ["mod+F12"] = { label = "x", run = fn, global = "mod+x" } } })
  end)

  it("takes mode_keys: actions and sub-states per mode, merging across layers", function()
    assert.is_nil(check{ mode_keys = {
      normal = { ["\\"] = { label = "leader", w = { label = "work vm", run = fn } },
                 Z = { x = { label = "mine", run = "true" } } },
      media = { o = { label = "open with", run = { "xdg-open", "." }, global = "XF86Tools" } },
      client = { F1 = { label = "x", run = fn, global = false } }, visual = {}, pointer = {},
    } })
    local user = settings.merge(defaults, { mode_keys = { normal = { a = { label = "a", run = fn } } } })
    local cfg = settings.merge(user, { mode_keys = { media = { b = { label = "b", run = fn } } } })
    assert.are.same({ "a", "b" }, { cfg.mode_keys.normal.a.label, cfg.mode_keys.media.b.label })
  end)

  describe("modes (#656)", function()
    local function mode(over)
      local m = { enter = "mod+y", keys = { p = { label = "play", run = fn } } }
      for k, v in pairs(over or {}) do m[k] = v end
      return { modes = { music = m } }
    end

    it("takes a whole mode: a combo or a key path, timeout, actions, sub-states, exit", function()
      assert.is_nil(check(mode{ label = "music", timeout = 3 }))
      assert.is_nil(check(mode{ enter = { "Z", "m" } }))
      assert.is_nil(check(mode{ keys = { p = { label = "p", run = "mpc toggle", exit = true },
                                         v = { label = "vol", u = { label = "up", run = { "x" } } } } }))
    end)

    it("rejects a bad shape, naming the mode and key", function()
      assert.are.equal("'modes' must be a table", check{ modes = true })
      assert.matches("'modes.normal' is vimado's own mode", check{ modes = { normal = {} } })
      assert.matches("isn't a mode name", check{ modes = { ["a b"] = {} } })
      assert.are.equal("'modes.music' must be a table", check{ modes = { music = "x" } })
      assert.matches("'modes.music': unknown field 'exit' %(one of: enter, keys, label, timeout%)",
        check(mode{ exit = true }))
      assert.are.equal("'modes.music'.timeout must be a positive number of seconds", check(mode{ timeout = 0 }))
      assert.are.equal("'modes.music'.label must be a non-empty string", check(mode{ label = "" }))
      assert.matches("'modes.music' needs enter", check(mode{ enter = false }))
      assert.matches("'modes.music'.enter ", check(mode{ enter = "mod+" }))
      assert.matches("'modes.music'.enter must be a combo or a list", check(mode{ enter = { "Z", 1 } }))
      assert.matches("'modes.music' needs keys", check(mode{ keys = {} }))
      assert.are.equal("'modes.music.keys' key 'p' needs a label (the keyhint and Zs text)",
        check(mode{ keys = { p = { run = fn } } }))
      assert.matches("'modes.music.keys' key 'p': unknown field 'global'",
        check(mode{ keys = { p = { label = "p", run = fn, global = "mod+p" } } }))
      assert.matches("a user mode's keys take no global",
        check(mode{ keys = { v = { label = "v", global = "mod+v", u = { label = "u", run = fn } } } }))
      assert.matches("'modes.music.keys' key 'v u': unknown field 'x'",
        check(mode{ keys = { v = { u = { label = "u", run = fn, x = 1 } } } }))
    end)

    it("merges across layers", function()
      local user = settings.merge(defaults, mode{})
      local cfg = settings.merge(user, { modes = { music = { timeout = 5 }, other = mode{}.modes.music } })
      assert.are.equal(5, cfg.modes.music.timeout)
      assert.are.equal("play", cfg.modes.music.keys.p.label)
      assert.is_not_nil(cfg.modes.other)
    end)
  end)

  it("rejects a bad mode_keys shape, naming the mode and key path", function()
    assert.are.equal("'mode_keys' must be a table", check{ mode_keys = true })
    assert.matches("unknown mode 'mode_keys.insert' %(one of: client, media, normal, pointer, visual%)",
      check{ mode_keys = { insert = {} } })
    assert.are.equal("'mode_keys.normal' must be a table of keys", check{ mode_keys = { normal = "x" } })
    assert.are.equal("'mode_keys.normal' key 'w' needs a label (the keyhint and Zs text)",
      check{ mode_keys = { normal = { w = { run = fn } } } })
    assert.are.equal("'mode_keys.normal' key '\\ w' must be an action { label = ..., run = ... } or a sub-state of keys",
      check{ mode_keys = { normal = { ["\\"] = { label = "l", w = fn } } } })
    assert.are.equal("'mode_keys.normal' key '\\': a sub-state needs at least one key",
      check{ mode_keys = { normal = { ["\\"] = { label = "l" } } } })
    assert.matches("'timeout' isn't supported in mode_keys",
      check{ mode_keys = { normal = { ["\\"] = { timeout = 2, w = { label = "w", run = fn } } } } })
    assert.matches("'mode_keys.normal': timeout isn't a key name", check{ mode_keys = { normal = { timeout = 1 } } })
    assert.matches("key names must be strings", check{ mode_keys = { normal = { x = { [1] = { label = "a", run = fn } } } } })
    assert.matches("'mode_keys.media' key 'o'.global needs Control or a Mod modifier",
      check{ mode_keys = { media = { o = { label = "o", run = fn, global = "o" } } } })
    assert.matches("unknown field 'exit'", check{ mode_keys = { media = { o = { label = "o", run = fn, exit = true } } } })
  end)
end)

describe("settings keyhint (#220)", function()
  local root = "/opt/vimado/"
  local function check(over)
    return settings.validate(over, settings.merge(defaults, over))
  end
  local function resolved(v) return settings.resolve({ keyhint = v }, { root = root }).keyhint end

  it("stays off by default; true is the strip, a table the panel's trigger", function()
    assert.is_false(defaults.keyhint)
    assert.is_false(resolved(false))
    assert.is_true(resolved(true))
    assert.is_true(resolved({ show = "always", timeout = 50 }))
    assert.are.same({ show = "timeout", timeout = 600, key = "F1" }, resolved({}))
    assert.are.same({ show = "key", timeout = 600, key = "Control+h" }, resolved({ show = "key", key = "Control+h" }))
    assert.are.same({ show = "timeout", timeout = 250, key = "F1" }, resolved({ timeout = 250 }))
    assert.are.same({ show = "palette", timeout = 600, key = "F1" }, resolved({ show = "palette" }))
    assert.is_nil(check{ keyhint = { show = "palette", timeout = 900 } })
  end)

  it("validates show, timeout and key", function()
    assert.matches("'keyhint' must be a boolean or a table", check{ keyhint = "on" })
    assert.matches("unknown key 'keyhint.delay' %(one of: key, show, timeout%)", check{ keyhint = { delay = 1 } })
    assert.matches("'keyhint.show' must be one of: always, timeout, key, palette", check{ keyhint = { show = "hover" } })
    assert.matches("'keyhint.timeout' must be milliseconds > 0", check{ keyhint = { timeout = 0 } })
    -- a key that types would be taken from every mode (review #241)
    for _, bad in ipairs({ "", "Escape", "?", "Hyper+x", "x+Control", 3, "j", "space", "Shift+x", "Return" }) do
      assert.matches("'keyhint.key' must be a mode key", check{ keyhint = { key = bad } })
    end
    for _, ok in ipairs({ "F1", "Control+h", "Mod1+question", "Shift+F2" }) do
      assert.is_nil(check{ keyhint = { show = "key", key = ok } }, ok)
    end
  end)
end)

describe("settings launch (#266)", function()
  local root = "/opt/vimado/"
  local function tmpfile(body)
    local path = os.tmpname()
    local f = assert(io.open(path, "w")); f:write(body); f:close()
    return path
  end

  it("is unset by default and validated through launchroles", function()
    assert.is_nil(settings.resolve(nil, { root = root }).launch)
    local function check(over) return settings.validate(over, settings.merge(defaults, over)) end
    assert.is_nil(check{ launch = { s = "steam.desktop", mail = false, b = { "blender" } } })
    assert.are.equal("'launch' must be a table", check{ launch = "steam.desktop" })
    assert.matches("'launch.o': o is the next empty placement", check{ launch = { o = "x" } })
  end)

  it("merges setup{} over the user file per letter, keeping false", function()
    local p = tmpfile('return { launch = { s = "steam.desktop", b = { "blender", "--x" }, mail = false } }')
    local cfg, warn = settings.resolve({ launch = { b = { "blender" }, web = "chromium.desktop" } }, { root = root, path = p })
    assert.is_nil(warn)
    assert.are.same({ s = "steam.desktop", b = { "blender" }, mail = false, web = "chromium.desktop" }, cfg.launch)
    os.remove(p)
  end)

  it("skips a user file with a bad entry, naming it; setup{} raises", function()
    local p = tmpfile('return { theme = "manga-yoru", launch = { w = "a.desktop", web = "b.desktop" } }')
    local cfg, warn = settings.resolve(nil, { root = root, path = p })
    assert.are.equal(p .. ": 'launch.w' and 'launch.web' both set the letter w (user config skipped)", warn)
    assert.are.equal(defaults.theme, cfg.theme)
    os.remove(p)
    assert.has_error(function() settings.resolve({ launch = { A = "x" } }, { root = root }) end)
  end)

  it("rejects a setup{} letter that clashes with the user file's role name", function()
    local p = tmpfile('return { launch = { web = "a.desktop" } }')
    assert.has_error(function() settings.resolve({ launch = { w = "b.desktop" } }, { root = root, path = p }) end,
      "vimado.setup: 'launch.w' and 'launch.web' both set the letter w")
    os.remove(p)
  end)
end)


describe("settings scratch (#287)", function()
  local root = "/opt/vimado/"
  it("is unset by default and validated through vimado.scratch", function()
    assert.is_nil(settings.resolve(nil, { root = root }).scratch)
    local function check(over) return settings.validate(over, settings.merge(defaults, over)) end
    assert.is_nil(check{ scratch = { term = { key = "t", cmd = "kitty" } } })
    assert.are.equal("'scratch' must be a table", check{ scratch = "kitty" })
    assert.are.equal("'scratch.term.cmd' must be a command", check{ scratch = { term = { key = "t" } } })
  end)

  it("reports a launch error before scratch", function()
    local function check(over) return settings.validate(over, settings.merge(defaults, over)) end
    assert.matches("'launch.o'", check{ launch = { o = "x" }, scratch = { t = { key = "t" } } })
  end)
end)

describe("settings minimap.labels (#275)", function()
  local function check(over)
    return settings.validate(over, settings.merge(defaults, over))
  end
  local function labels(...) return { minimap = { labels = { ... } } } end

  it("defaults to no rules and takes class, name and a label", function()
    assert.are.same({}, defaults.minimap.labels)
    assert.is_nil(check(labels({ class = "firefox", name = "Home Assistant", label = "HA" },
      { class = "mpv", label = "将" }, { class = "kitty", label = "k" })))
    local cfg = settings.merge(defaults, labels({ class = "mpv", label = "m" }))
    assert.are.equal("m", cfg.minimap.labels[1].label)
  end)

  it("rejects a label wider than 2 columns, naming the rule and the label", function()
    assert.matches("'minimap.labels%[2%]': label \"将棋\" is 4 columns wide %(at most 2%)",
      check(labels({ class = "a", label = "a" }, { class = "b", label = "将棋" })))
    assert.matches("is 3 columns wide", check(labels({ class = "a", label = "abc" })))
    assert.matches("label must be a non%-empty string", check(labels({ class = "a", label = "" })))
    assert.matches("not valid UTF%-8", check(labels({ class = "a", label = "\255" })))
  end)

  it("needs a class, a valid name pattern and no other keys", function()
    assert.matches("'minimap.labels%[1%]': class must be a non%-empty string", check(labels({ label = "a" })))
    assert.matches("'minimap.labels%[1%]': name is not a valid Lua pattern",
      check(labels({ class = "a", name = "[", label = "a" })))
    assert.matches("'minimap.labels%[1%]': unknown key 'title'", check(labels({ class = "a", title = "x", label = "a" })))
    assert.matches("'minimap.labels%[1%]' must be a table", check(labels("HA")))
    assert.matches("unknown key 'minimap.size'", check{ minimap = { size = 3 } })
    assert.matches("'minimap.labels' must be a list", check{ minimap = { labels = { x = {} } } })
  end)
end)

describe("settings minimap.labels program rules and terminal_names (#710)", function()
  local function check(over)
    return settings.validate(over, settings.merge(defaults, over))
  end
  local function labels(...) return { minimap = { labels = { ... } } } end

  it("takes { program, label } and terminal_names on by default", function()
    assert.is_true(defaults.terminal_names)
    assert.is_nil(check(labels({ program = "nvim", label = "nv" }, { class = "mpv", label = "m" })))
    assert.is_nil(check{ terminal_names = false })
  end)

  it("rejects a program rule with a class or name, an empty program, a non-boolean knob", function()
    assert.matches("'minimap.labels%[1%]': a program rule takes no class or name",
      check(labels({ program = "nvim", class = "kitty", label = "nv" })))
    assert.matches("program must be a non%-empty string", check(labels({ program = "", label = "nv" })))
    assert.matches("is 3 columns wide", check(labels({ program = "nvim", label = "nvi" })))
    assert.is_not_nil(check{ terminal_names = "yes" })
  end)
end)

describe("settings minimap.rows and minimap.marks (#325)", function()
  local function check(over)
    return settings.validate(over, settings.merge(defaults, over))
  end

  it("defaults to 2 rows with marks shown, and takes others", function()
    assert.are.equal(2, defaults.minimap.rows)
    assert.is_true(defaults.minimap.marks)
    assert.is_nil(check{ minimap = { rows = 1, marks = false } })
    assert.is_nil(check{ minimap = { rows = 3 } })
  end)

  it("takes minimap.cols as a whole number from 1 to 8, 3 by default (#704)", function()
    assert.are.equal(3, defaults.minimap.cols)
    assert.is_nil(check{ minimap = { cols = 1 } })
    assert.is_nil(check{ minimap = { cols = 8 } })
    for _, bad in ipairs({ 0, 9, -1, 2.5, "3" }) do
      assert.matches("'minimap.cols' must be a whole number", check{ minimap = { cols = bad } })
    end
  end)

  it("takes minimap.line_names off | named, off by default (#638)", function()
    assert.are.equal("off", defaults.minimap.line_names)
    assert.is_nil(check{ minimap = { line_names = "named" } })
    for _, bad in ipairs({ "on", "all", true, 1 }) do
      assert.matches("'minimap.line_names' must be", check{ minimap = { line_names = bad } })
    end
  end)

  it("rejects a row count that is not a whole number from 1, and a non-boolean marks", function()
    for _, bad in ipairs({ 0, -1, 1.5, "2" }) do
      assert.matches("'minimap.rows' must be a whole number", check{ minimap = { rows = bad } })
    end
    assert.matches("'minimap.marks' must be true, false or a function", check{ minimap = { marks = "yes" } })
  end)
end)

describe("settings client_rules (#639)", function()
  local function check(over)
    return settings.validate(over, settings.merge(defaults, over))
  end

  it("defaults to an empty list and accepts valid rules", function()
    assert.are.same({}, defaults.client_rules)
    assert.is_nil(check{ client_rules = {
      { rule = { class = "mpv" }, properties = { floating = true, placement = "centered" } },
      { rule_any = { class = { "firefox", "Thunderbird" } }, properties = { screen = "DP-1" } },
    } })
  end)

  it("rejects bad rules via the client_rules module", function()
    assert.matches("'client_rules' must be a table", check{ client_rules = "x" })
    assert.matches("unknown matcher 'title'",
      check{ client_rules = { { rule = { title = "x" }, properties = {} } } })
    assert.matches("unknown key 'callback'",
      check{ client_rules = { { properties = { callback = "x" } } } })
    assert.matches("unknown placement 'nowhere'",
      check{ client_rules = { { properties = { placement = "nowhere" } } } })
  end)
end)

describe("settings notifications (#654)", function()
  local function check(over)
    return settings.validate(over, settings.merge(defaults, over))
  end

  it("merges a template map over the default and keeps the functions", function()
    local fn = function() end
    local over = { notifications = { rules = { { app = "Slack", ink = "blue" } }, template = { manga = fn } } }
    assert.is_nil(check(over))
    local cfg = settings.merge(defaults, over)
    assert.equal(fn, cfg.notifications.template.manga)
    assert.equal("Slack", cfg.notifications.rules[1].app)
  end)

  it("rejects bad rules via the notifyrules module", function()
    assert.matches("'notifications.rules%[1%].ink' must be one of",
      check{ notifications = { rules = { { ink = "teal" } } } })
    assert.matches("'notifications.template.manga' must be a function",
      check{ notifications = { template = { manga = true } } })
  end)
end)

describe("settings rules (#657)", function()
  local function check(over)
    return settings.validate(over, settings.merge(defaults, over))
  end

  it("defaults to an empty list and accepts raw awful rules", function()
    assert.are.same({}, defaults.rules)
    assert.is_nil(check{ rules = {
      { rule = { class = "mpv" }, properties = { floating = true }, callback = function() end },
    } })
  end)

  it("checks the shape only", function()
    assert.matches("'rules' must be a table", check{ rules = "x" })
    assert.matches("callback must be a function", check{ rules = { { callback = "x" } } })
  end)
end)

describe("settings wibar slots (#650)", function()
  local function check(over)
    return settings.validate(over, settings.merge(defaults, over))
  end
  local function fn() end

  it("replaces one side's list whole, keeping the others and the other wibar keys", function()
    local cfg = settings.merge(defaults, { wibar = { right = { fn, "clock" } } })
    assert.are.same({ fn, "clock" }, cfg.wibar.right)
    assert.are.same(defaults.wibar.left, cfg.wibar.left)
    assert.are.equal(2, cfg.wibar.tasklist_min)
    assert.is_nil(check{ wibar = { right = { fn, "clock" } } })
    assert.are.same({}, settings.merge(defaults, { wibar = { center = {} } }).wibar.center)
  end)

  it("refuses the file on an unknown cell id", function()
    assert.matches("'wibar.left%[1%]': unknown cell \"nope\"", check{ wibar = { left = { "nope" } } })
  end)
end)

describe("settings gutter_sections and minimap functions (#652)", function()
  local function check(over)
    return settings.validate(over, settings.merge(defaults, over))
  end
  local function fn() end

  it("defaults to the built-in sections, the bar's moving items around them (#766), and defaults gutter to auto (#778)", function()
    assert.are.same({ "launcher", "taglist", "sys", "player", "palette", "osk", "kbd", "tray", "clock" },
      defaults.gutter_sections)
    assert.are.equal("auto", defaults.gutter)
    assert.is_nil(check{ gutter = false })
  end)

  it("takes built-in ids and functions, in any order, the list replacing the default", function()
    assert.is_nil(check{ gutter_sections = { "taglist", fn, "player" } })
    assert.is_nil(check{ gutter_sections = { fn } })
    local cfg = settings.merge(defaults, { gutter_sections = { fn, "taglist" } })
    assert.are.same({ fn, "taglist" }, cfg.gutter_sections)
  end)

  it("takes gutter_side left or right, left by default (#706)", function()
    assert.are.equal("left", defaults.gutter_side)
    assert.is_nil(check{ gutter_side = "right" })
    assert.matches("'gutter_side' must be \"left\" or \"right\"", check{ gutter_side = "bottom" })
  end)

  it("takes gutter true, false or \"auto\" (#765)", function()
    assert.is_nil(check{ gutter = "auto" })
    assert.is_nil(check{ gutter = false })
    assert.matches("'gutter' must be true, false or \"auto\"", check{ gutter = "on" })
    assert.matches("gutter", check{ gutter = 1 })
  end)

  it("rejects unknown ids, repeats, other values and non-lists", function()
    assert.matches("'gutter_sections%[2%]': unknown section \"minimap\"", check{ gutter_sections = { "taglist", "minimap" } })
    assert.matches("lists \"sys\" twice", check{ gutter_sections = { "sys", "sys" } })
    assert.matches("'gutter_sections%[1%]' must be a section id or a function, got number", check{ gutter_sections = { 1 } })
    assert.matches("'gutter_sections' must be a list", check{ gutter_sections = { a = fn } })
    assert.matches("'gutter_sections' must be a table", check{ gutter_sections = "taglist" })
  end)

  it("takes a function among minimap.labels' rules and as minimap.marks", function()
    assert.is_nil(check{ minimap = { labels = { { class = "a", label = "a" }, fn } } })
    assert.is_nil(check{ minimap = { marks = fn } })
    assert.matches("'minimap.marks' must be true, false or a function", check{ minimap = { marks = "a" } })
    assert.matches("or a function%(ctx%) %-> label", check{ minimap = { labels = { 3 } } })
  end)
end)

describe("settings cells (#655)", function()
  local function check(over)
    return settings.validate(over, settings.merge(defaults, over))
  end
  local mpd = { name = "mpd", command = { "mpc", "current" }, interval = 5 }

  it("defaults to none and places a cell by name in the bar and the gutter", function()
    assert.are.same({}, defaults.cells)
    assert.is_nil(check{ cells = { mpd } })
    assert.is_nil(check{ cells = { mpd }, wibar = { right = { "mpd", "clock" } } })
    assert.is_nil(check{ cells = { mpd }, gutter_sections = { "taglist", "mpd" } })
  end)

  it("refuses a bad spec, a built-in name and a placement of an undefined cell", function()
    assert.matches("'cells%[1%]' %(mpd%) needs either command or fn", check{ cells = { { name = "mpd" } } })
    assert.matches("\"clock\" is a built%-in cell", check{ cells = { { name = "clock", command = { "date" } } } })
    assert.matches("\"player\" is a built%-in cell", check{ cells = { { name = "player", command = { "mpc" } } } })
    assert.matches("unknown cell \"mpd\"", check{ wibar = { right = { "mpd" } } })
    assert.matches("unknown section \"mpd\"", check{ gutter_sections = { "mpd" } })
  end)
end)

describe("settings.trial_terminal", function()
  local function has(...)
    local set = {}
    for _, p in ipairs{ ... } do set[p] = true end
    return function(p) return set[p] == true end
  end
  it("is xterm where the configured terminal is missing", function()
    assert.are.equal("xterm", settings.trial_terminal("kitty", has("xterm")))
    assert.are.equal("xterm", settings.trial_terminal("foot --server", has("xterm")))
  end)
  it("keeps the configured one when it is there, or when xterm isn't", function()
    assert.are.equal("kitty -1", settings.trial_terminal("kitty -1", has("kitty", "xterm")))
    assert.are.equal("kitty", settings.trial_terminal("kitty", has()))
  end)
end)
