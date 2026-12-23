local compat = require("vimado.compat")

-- run fn with package.loaded[name] = mod, restoring it after
local function with_module(name, mod, fn)
  local saved = package.loaded[name]
  package.loaded[name] = mod
  local ok, err = pcall(fn)
  package.loaded[name] = saved
  assert(ok, err)
end

-- run fn as awesome's development branch (git true) on awesome
local function as_git(fn)
  local saved = compat.git
  compat.git = true
  local ok, err = pcall(fn)
  compat.git = saved
  assert(ok, err)
end

-- run fn as backend somewm (true) or awesome (false)
local function as(somewm, fn)
  local saved = compat.somewm
  compat.somewm = somewm
  local ok, err = pcall(fn)
  compat.somewm = saved
  assert(ok, err)
end

describe("compat.detect", function()
  it("knows somewm by awesome.release", function()
    assert.is_true(compat.detect({ release = "somewm" }))
  end)
  it("takes anything else for awesome", function()
    assert.is_false(compat.detect({ release = "Human after all" }))
    assert.is_false(compat.detect({}))
    assert.is_false(compat.detect(nil))
  end)
  it("is awesome under busted (no awesome global)", function()
    assert.is_false(compat.somewm)
  end)
end)

describe("compat.is_git", function()
  it("knows awesome's development branch by awesome.api_level (#568)", function()
    assert.is_true(compat.is_git({ release = "Too long", api_level = 4 }))
    assert.is_false(compat.is_git({ release = "Too long" }))
    assert.is_false(compat.is_git({ release = "somewm", api_level = 4 }))
    assert.is_false(compat.is_git(nil))
  end)
end)

-- run fn with compat.git set (awesome's development branch)
local function as_git(fn)
  local saved = compat.git
  compat.git = true
  local ok, err = pcall(fn)
  compat.git = saved
  assert(ok, err)
end

describe("compat.reattach", function()
  -- a wibar counting its attaches; early: the development branch's
  -- set_position, which returns on an unchanged position
  local function wibar(early)
    local n, at = 0, "left"
    local bar = setmetatable({}, {
      __index = function(_, k) return (k == "position" or k == "_position") and at or nil end,
      __newindex = function(_, k, v)
        if k == "_position" then at = v return end
        if early and v == at then return end
        at, n = v, n + 1
      end })
    return bar, function() return n end
  end
  it("assigns the position on 4.3, nothing else", function()
    local bar, attached = wibar(false)
    as(false, function() compat.reattach(bar) end)
    assert.are.equal(1, attached())
    assert.are.equal("left", bar.position)
  end)
  it("gets past the development branch's early return", function()
    local bar, attached = wibar(true)
    as_git(function() compat.reattach(bar) end)
    assert.are.equal(1, attached())
    assert.are.equal("left", bar.position)
  end)
end)

-- gears.object 4.3's shape: the method reaches the local through an upvalue
describe("compat.weak_signals", function()
  local KEY = "_secret_key_used_by_gears_object_in_Lua51"
  local function fake_object()
    local made = 0
    local function make_the_gc_obey(func)
      if _VERSION ~= "Lua 5.1" then return func end
      made = made + 1
      local env, proxy = debug.getfenv(func), {}
      if env[KEY] then
        table.insert(env[KEY], proxy)
      else
        debug.setfenv(func, setmetatable({ [KEY] = { proxy } }, { __index = env }))
      end
      return proxy
    end
    local object = {}
    function object.weak_connect_signal(slot, func) slot[func] = make_the_gc_obey(func) end
    return object, function() return made end
  end

  it("holds one proxy per callback, however often it reconnects", function()
    local object, made = fake_object()
    local copied = object.weak_connect_signal -- objects copy the method when made
    with_module("gears.object", object, compat.weak_signals)
    local slot, a, b = {}, function() end, function() return 1 end
    for _ = 1, 5 do
      copied(slot, a)
      assert.is_truthy(slot[a])
      slot[a] = nil
    end
    copied(slot, b)
    assert.is_truthy(slot[b])
    assert.equal(_VERSION == "Lua 5.1" and 2 or 0, made())
  end)
  it("leaves an awesome without that local alone", function()
    local connect = function() end
    with_module("gears.object", { weak_connect_signal = connect }, compat.weak_signals)
  end)
end)

describe("compat.unix_streams", function()
  it("aliases GioUnix.InputStream where Gio lost UnixInputStream", function()
    local lgi = { Gio = {}, GioUnix = { InputStream = {} } }
    with_module("lgi", lgi, compat.unix_streams)
    assert.are.equal(lgi.GioUnix.InputStream, lgi.Gio.UnixInputStream)
  end)
  it("leaves an older GLib alone, which has no GioUnix", function()
    local old = {}
    local lgi = setmetatable({ Gio = { UnixInputStream = old } },
      { __index = function(_, k) error("no namespace " .. k) end })
    with_module("lgi", lgi, compat.unix_streams)
    assert.are.equal(old, lgi.Gio.UnixInputStream)
  end)
end)

describe("compat.destroy", function()
  it("calls naughty.destroy on 4.3", function()
    local got
    local n = {}
    with_module("naughty", { destroy = function(x) got = x end }, function()
      as(false, function() compat.destroy(n) end)
    end)
    assert.are.equal(n, got)
  end)
  it("calls the notification's destroy on somewm", function()
    local got
    local n = { destroy = function(self) got = self end }
    with_module("naughty", {}, function()
      as(true, function() compat.destroy(n) end)
    end)
    assert.are.equal(n, got)
  end)
end)

describe("compat.unix_signal", function()
  it("reads awesome's table on 4.3 and has Linux's numbers on somewm", function()
    local saved = rawget(_G, "awesome")
    _G.awesome = { unix_signal = { SIGSTOP = 99 } }
    as(false, function() assert.are.equal(99, compat.unix_signal("SIGSTOP")) end)
    _G.awesome = {}
    as(true, function()
      assert.are.equal(19, compat.unix_signal("SIGSTOP"))
      assert.are.equal(18, compat.unix_signal("SIGCONT"))
    end)
    _G.awesome = saved
  end)
end)

describe("compat.swap_root_keys", function()
  it("swaps key objects on 4.3 and awful.key entries of somewm's property", function()
    local saved = rawget(_G, "root")
    local a, b, c, d = {}, {}, {}, {}
    local set
    _G.root = { keys = function(k) if k then set = k end return { a, b, c } end }
    as(false, function() compat.swap_root_keys({ b }, { d }) end)
    assert.are.same({ a, c, d }, set)
    local old, new = { b }, { d }
    _G.root = { keys = { { a }, old, { c } } }
    as(true, function() compat.swap_root_keys(old, new) end)
    assert.are.same({ { a }, { c }, new }, _G.root.keys)
    _G.root = saved
  end)
end)

describe("compat.keymap", function()
  it("is nil on 4.3: digitrow keeps Gdk", function()
    as(false, function() assert.is_nil(compat.keymap()) end)
  end)
end)

describe("compat.notify", function()
  local calls
  local naughty = {
    notify = function(a) calls[#calls + 1] = { "notify", a }; return "n43" end,
    notification = function(a) calls[#calls + 1] = { "notification", a }; return "nsw" end,
  }
  before_each(function() calls = {} end)

  it("calls naughty.notify on awesome, looked up per call (vimado's wrappers see it)", function()
    with_module("naughty", naughty, function()
      as(false, function()
        local args = { title = "t", text = "x" }
        assert.are.equal("n43", compat.notify(args))
        local orig = naughty.notify
        naughty.notify = function(a) calls[#calls + 1] = { "wrapped", a }; return orig(a) end
        compat.notify(args)
        naughty.notify = orig
        assert.are.same({ "notify", "wrapped", "notify" },
          { calls[1][1], calls[2][1], calls[3][1] })
        assert.are.equal(args, calls[1][2])
      end)
    end)
  end)
  it("hands somewm's naughty.notification the 4.3 args as they are", function()
    with_module("naughty", naughty, function()
      as(true, function()
        local args = { title = "t", text = "x", preset = {} }
        assert.are.equal("nsw", compat.notify(args))
        assert.are.equal("notification", calls[1][1])
        assert.are.equal(args, calls[1][2])
      end)
    end)
  end)
end)

describe("compat.preferred_size", function()
  it("asks the textbox on awesome", function()
    as(false, function()
      local tb = { get_preferred_size = function(_, s) return 12, s end }
      assert.are.same({ 12, "s" }, { compat.preferred_size(tb, "s") })
    end)
  end)
end)

describe("compat.fit", function()
  it("calls fit_widget without a parent on awesome", function()
    local base = { no_parent_I_know_what_I_am_doing = {} }
    function base.fit_widget(parent, ctx, w, width, height)
      assert.are.equal(base.no_parent_I_know_what_I_am_doing, parent)
      return w, ctx, width, height
    end
    with_module("wibox.widget.base", base, function()
      as(false, function()
        assert.are.same({ "w", "ctx", 10, 20 }, { compat.fit("ctx", "w", 10, 20) })
      end)
    end)
  end)
  it("bounds an unbounded side on awesome-git, and only there (#603)", function()
    local base = { no_parent_I_know_what_I_am_doing = {} }
    function base.fit_widget(_, _, _, width, height) return width, height end
    with_module("wibox.widget.base", base, function()
      as(false, function()
        assert.are.same({ math.huge, 20 }, { compat.fit("ctx", "w", math.huge, 20) })
        as_git(function()
          assert.are.same({ compat.FIT_MAX, 20 }, { compat.fit("ctx", "w", math.huge, 20) })
          assert.are.same({ 10, compat.FIT_MAX }, { compat.fit("ctx", "w", 10, math.huge) })
        end)
      end)
    end)
  end)
  it("walks the tree with vimado.measure on somewm", function()
    with_module("vimado.measure", function(ctx, w, width, height) return ctx, w, width, height end, function()
      as(true, function()
        assert.are.same({ "ctx", "w", 10, 20 }, { compat.fit("ctx", "w", 10, 20) })
      end)
    end)
  end)
end)

describe("compat.client_rules", function()
  it("sets awful.rules.rules on awesome", function()
    local awful = { rules = {} }
    with_module("awful", awful, function()
      as(false, function()
        local rules = { { rule = {} } }
        compat.client_rules(rules)
        assert.are.equal(rules, awful.rules.rules)
      end)
    end)
  end)
  it("appends to ruled.client on somewm", function()
    local got
    with_module("ruled.client", { append_rules = function(r) got = r end }, function()
      as(true, function()
        local rules = { { rule = {} } }
        compat.client_rules(rules)
        assert.are.equal(rules, got)
      end)
    end)
  end)
end)

describe("compat.wallpaper", function()
  it("is gears.wallpaper.maximized on awesome", function()
    local got
    with_module("gears", { wallpaper = { maximized = function(surf, s) got = { surf, s } end } }, function()
      as(false, function()
        compat.wallpaper("surf", "s")
        assert.are.same({ "surf", "s" }, got)
      end)
    end)
  end)
end)

describe("compat.signal", function()
  it("keeps 4.3's manage / unmanage on awesome", function()
    as(false, function()
      assert.equal("manage", compat.signal("manage"))
      assert.equal("unmanage", compat.signal("unmanage"))
    end)
  end)
  it("renames them to request::* on somewm (#388)", function()
    as(true, function()
      assert.equal("request::manage", compat.signal("manage"))
      assert.equal("request::unmanage", compat.signal("unmanage"))
    end)
  end)
  it("passes any other signal through", function()
    as(true, function() assert.equal("tagged", compat.signal("tagged")) end)
  end)
end)

describe("compat.rules", function()
  it("reads awful.rules.rules on awesome, ruled.client's on somewm", function()
    local old, new = { "a" }, { "s" }
    with_module("awful", { rules = { rules = old } }, function()
      with_module("ruled.client", { rules = new }, function()
        as(false, function() assert.are.equal(old, compat.rules()) end)
        as(true, function() assert.are.equal(new, compat.rules()) end)
      end)
    end)
  end)
end)

describe("compat.client_id", function()
  it("is the X window on awesome, somewm's client id there", function()
    local c = { window = 0, id = 7 }
    as(false, function() assert.equal(0, compat.client_id(c)) end)
    as(true, function() assert.equal(7, compat.client_id(c)) end)
  end)
end)

describe("compat.root_keys", function()
  it("flattens somewm's awful.key list into its key objects", function()
    local k1, k2, k3 = { key = "j" }, { key = "j" }, { key = "k" }
    local saved = rawget(_G, "root")
    _G.root = { keys = { { k1, k2 }, { k3 } } }
    local ok, err = pcall(as, true, function() assert.same({ k1, k2, k3 }, compat.root_keys()) end)
    _G.root = saved
    assert(ok, err)
  end)
end)

describe("compat.hotkeys", function()
  it("gives somewm's records one key each, as 4.3 records them", function()
    local mod = { "Mod4" }
    local hk = { { mod = mod, keys = { { "#10" }, { "#11" } }, description = "view", group = "tag" } }
    with_module("awful", { key = { hotkeys = hk } }, function()
      as(false, function() assert.are.equal(hk, compat.hotkeys()) end)
      as(true, function()
        assert.same({ { mod = mod, key = "#10", description = "view", group = "tag" },
                      { mod = mod, key = "#11", description = "view", group = "tag" } }, compat.hotkeys())
      end)
    end)
  end)
  it("gives the development branch's callback as press, its key argument first (#568)", function()
    local got
    local function cb(...) got = { ... } end
    local hk = { { mod = {}, keys = { { "a" } }, on_press = cb, vimado_global = true },
                 { mod = {}, keys = { { "#10", 1 } }, on_press = cb } }
    with_module("awful", { key = { hotkeys = hk } }, function()
      as_git(function()
        local flat = compat.hotkeys()
        assert.is_true(flat[1].vimado_global)
        flat[1].press("c")
        assert.same({ "c" }, got)
        flat[2].press("c")
        assert.same({ 1, "c" }, got)
      end)
    end)
  end)
end)

describe("compat.widget_name", function()
  it("drops somewm's install or checkout path", function()
    as(true, function()
      assert.equal("wibox.layout.align", compat.widget_name("@.home.x..cache.p.share.somewm.wibox.layout.align"))
      assert.equal("vimado.draw", compat.widget_name("@.home.x.dev.vimado.vimado.draw"))
      assert.is_nil(compat.widget_name(nil))
    end)
    as(false, function() assert.equal("a.share.somewm.b", compat.widget_name("a.share.somewm.b")) end)
  end)
end)

describe("compat.hierarchy", function()
  it("is the drawable's hierarchy on awesome", function()
    local h = {}
    as(false, function() assert.are.equal(h, compat.hierarchy({ _widget_hierarchy = h })) end)
  end)
  it("walks somewm's solved Clay tree as hierarchy nodes", function()
    local root_w, kid_w, refused_w = {}, {}, {}
    local kid = { widget = kid_w, element = { box = { x = 4, y = 2, width = 10, height = 6 } } }
    local refused = { widget = refused_w }
    local item = { widget = root_w, element = { box = { x = 0, y = 0, width = 40, height = 10 } },
                   children = { kid, refused } }
    local d = { _widget = root_w, _clay_tree = { widgets = { [root_w] = { item } } } }
    as(true, function()
      local h = compat.hierarchy(d)
      assert.are.equal(root_w, h:get_widget())
      local kids = h:get_children()
      assert.equal(2, #kids)
      assert.are.equal(kid_w, kids[1]:get_widget())
      assert.same({ 10, 6 }, { kids[1]:get_size() })
      assert.same({ 5, 3, 10, 6 }, { kids[1]:get_matrix_to_device():transform_rectangle(1, 1, 10, 6) })
      assert.same({ 0, 0 }, { kids[2]:get_size() })
      assert.same({}, kids[1]:get_children())
      assert.is_nil(compat.hierarchy({ _widget = root_w }))  -- not drawn yet
    end)
  end)

  it("serves GTK over XSETTINGS on 4.3 only", function()
    as(false, function() assert.is_true(compat.xsettings()) end)
    as(true, function() assert.is_false(compat.xsettings()) end)
  end)
end)

describe("compat.screenshot (#405)", function()
  -- run one shot with awful / gears faked: the commands spawned, what
  -- awful.screenshot was asked for, what done got
  local function shoot(somewm, variant, c)
    local log = { spawned = {}, calls = {} }
    local spawn = { easy_async_with_shell = function(cmd, cb)
      log.spawned[#log.spawned + 1] = cmd
      cb("", "err", "exit", 3)
    end }
    local awful = { screenshot = function(args)
      log.args = args
      local saved
      return {
        connect_signal = function(_, name, fn) if name == "file::saved" then saved = fn end end,
        save = function() log.calls[#log.calls + 1] = "save" end,
        -- the picker: the file is saved later, on release
        refresh = function() log.calls[#log.calls + 1] = "refresh"; log.accept = saved end,
      }
    end }
    local gears = { filesystem = { make_directories = function(d) log.dir = d end } }
    with_module("awful.spawn", spawn, function()
      with_module("awful", awful, function()
        with_module("gears", gears, function()
          as(somewm, function()
            compat.screenshot(variant, "/p/a.png", c, function(code, err) log.done = { code, err } end)
          end)
        end)
      end)
    end)
    return log
  end
  local shot = require("vimado.screenshot")

  it("runs the maim command on 4.3, with the client's X window", function()
    local log = shoot(false, "window", { window = 12 })
    assert.are.same({ shot.command("window", "/p/a.png", 12) }, log.spawned)
    assert.is_nil(log.args)
    assert.are.same({ 3, "err" }, log.done)
  end)
  it("saves the screen with awful.screenshot on somewm, then copies", function()
    local log = shoot(true, "full")
    assert.are.equal("/p", log.dir)
    assert.are.same({ file_path = "/p/a.png", interactive = false }, log.args)
    assert.are.same({ "save" }, log.calls)
    assert.are.same({ shot.copy("/p/a.png") }, log.spawned)
    assert.are.same({ 3, "err" }, log.done)
  end)
  it("captures the client on somewm", function()
    local c = { window = 0 }
    assert.are.equal(c, shoot(true, "window", c).args.client)
  end)
  it("copies a region only once the picker saved it", function()
    local log = shoot(true, "region")
    assert.is_true(log.args.interactive)
    assert.are.same({ "refresh" }, log.calls)
    assert.are.same({}, log.spawned)
    assert.is_nil(log.done)
  end)
end)

describe("compat.defer_draw", function()
  it("holds repaints while not shown, then flushes one", function()
    local draws, shown = 0, true
    local d = { draw = function() draws = draws + 1 end }
    as(false, function()
      local flush = compat.defer_draw(d, function() return shown end)
      d.draw()
      assert.are.equal(1, draws)
      shown = false
      d.draw(); d.draw(); flush()
      assert.are.equal(1, draws)
      shown = true
      flush(); flush()
      assert.are.equal(2, draws)
    end)
  end)
  it("leaves somewm's drawable alone", function()
    local draw = function() end
    local d = { draw = draw }
    as(true, function()
      compat.defer_draw(d, function() return false end)()
      assert.are.equal(draw, d.draw)
    end)
  end)
end)

describe("compat.ignore_wallpaper", function()
  -- wibox.drawable's shape: the wallpaper handler and _inform_visible call
  -- d:_do_complete_repaint(), set_bg / set_fg self._do_complete_repaint()
  local function bar(translucent)
    local d = { n = 0, _redraw_on_move = translucent }
    d._do_complete_repaint = function() d.n = d.n + 1 end
    d._inform_visible = function(self, v) if v then self:_do_complete_repaint() end end
    return { _drawable = d }, d
  end
  it("skips an opaque bar's repaint on a wallpaper change", function()
    local wb, d = bar(false)
    as(false, function() compat.ignore_wallpaper(wb) end)
    d:_do_complete_repaint()
    assert.equal(0, d.n)
  end)
  it("still repaints when shown, when its colours are set, and after both", function()
    local wb, d = bar(false)
    as(false, function() compat.ignore_wallpaper(wb) end)
    d:_inform_visible(true)
    assert.equal(1, d.n)
    d._do_complete_repaint()
    assert.equal(2, d.n)
    d:_do_complete_repaint()
    assert.equal(2, d.n)
  end)
  it("repaints a translucent bar, also when it turns so later", function()
    local wb, d = bar(false)
    as(false, function() compat.ignore_wallpaper(wb) end)
    d._redraw_on_move = true
    d:_do_complete_repaint()
    assert.equal(1, d.n)
  end)
  it("leaves somewm's drawable alone", function()
    local wb, d = bar(false)
    local before = d._do_complete_repaint
    as(true, function() compat.ignore_wallpaper(wb) end)
    assert.equal(before, d._do_complete_repaint)
  end)
end)

describe("compat on the development branch (#589)", function()
  it("renames manage / unmanage to request::*", function()
    as_git(function()
      assert.equal("request::manage", compat.signal("manage"))
      assert.equal("request::unmanage", compat.signal("unmanage"))
      assert.equal("tagged", compat.signal("tagged"))
    end)
  end)
  it("takes toasts as notification objects, text as message", function()
    as_git(function()
      assert.is_true(compat.objects())
      local got
      with_module("naughty", { notification = function(a) got = a; return "n" end }, function()
        assert.equal("n", compat.notify{ title = "t", text = "body" })
        assert.same({ title = "t", message = "body" }, got)
        compat.notify{ message = "m", text = "x" }
        assert.equal("m", got.message)
      end)
    end)
  end)
  it("keeps 4.3's naughty.notify and destroy off git and somewm", function()
    as(false, function()
      assert.is_false(compat.objects() and true or false)
      local got
      with_module("naughty", { notify = function(a) got = a; return "n" end }, function()
        assert.equal("n", compat.notify{ text = "body" })
        assert.same({ text = "body" }, got)
      end)
    end)
  end)
  it("turns 4.3's actions into naughty.action objects, sorted by name", function()
    local made = {}
    local function fake(a)
      made[#made + 1] = a
      return setmetatable(a, { __index = { connect_signal = function(self, _, f) self.run = f end } })
    end
    with_module("naughty.action", setmetatable({}, { __call = function(_, a) return fake(a) end }), function()
      local out = compat.actions({ b = function() end, a = "x" })
      assert.equal(2, #out)
      assert.equal("a", out[1].name)
      assert.equal(2, out[2].position)
      assert.is_function(out[2].run)
    end)
  end)
  it("builds a keygrabber binding as an awful.key", function()
    as_git(function()
      with_module("awful", { key = function(a) return a end }, function()
        local f = function() end
        assert.same({ modifiers = { "m" }, key = "k", on_press = f }, compat.keybinding({ "m" }, "k", f))
      end)
    end)
    local f = function() end
    assert.same({ { "m" }, "k", f }, compat.keybinding({ "m" }, "k", f))
  end)
  it("sends client rules to ruled.client", function()
    as_git(function()
      local got
      with_module("ruled.client", { append_rules = function(r) got = r end, rules = { "r" } }, function()
        compat.client_rules({ "x" })
        assert.same({ "x" }, got)
        -- not read back from ruled.client (deprecated there): the list that was set
        assert.same({ "x" }, compat.rules())
      end)
    end)
  end)
  it("sets the layouts as defaults", function()
    as_git(function()
      local got
      with_module("awful", { layout = { append_default_layouts = function(l) got = l end } }, function()
        compat.layouts({ "l" })
        assert.same({ "l" }, got)
      end)
    end)
  end)
  it("grants autoactivate through awful.permissions instead of awful.autofocus", function()
    as_git(function()
      local got = {}
      local before = package.loaded["awful.autofocus"]
      package.loaded["awful.autofocus"] = nil
      with_module("awful.permissions._common", { set = function(...) got[#got + 1] = { ... } end }, function()
        compat.autofocus()
      end)
      assert.is_nil(package.loaded["awful.autofocus"])
      package.loaded["awful.autofocus"] = before
      assert.equal(3, #got)
      assert.same({ "client", "autoactivate", "history", true }, got[3])
    end)
  end)
end)

describe("compat.fake_key", function()
  -- run fn with the globals root, awesome, keygrabber and _keygrabber set
  local function with_globals(g, fn)
    local names = { "root", "awesome", "keygrabber", "_keygrabber" }
    local saved = {}
    for _, n in ipairs(names) do saved[n] = rawget(_G, n); rawset(_G, n, g[n]) end
    local ok, err = pcall(fn)
    for _, n in ipairs(names) do rawset(_G, n, saved[n]) end
    assert(ok, err)
  end
  local function recorder(log, missing)
    return { fake_input = function(e, d)
      if missing and d == missing then error("not in the keymap") end
      log[#log + 1] = e .. " " .. tostring(d)
    end }
  end

  it("is root.fake_input on 4.3", function()
    local log = {}
    with_globals({ root = recorder(log) }, function()
      as(false, function() compat.fake_key(true, 38, "a"); compat.fake_key(false, 38, "a") end)
    end)
    assert.are.same({ "key_press 38", "key_release 38" }, log)
  end)

  it("sets the seat's keyboard again with a free modifier before a press on somewm", function()
    local log = {}
    with_globals({ root = recorder(log), awesome = { _active_modifiers = { "Shift" } } }, function()
      as(true, function() compat.fake_key(true, 38, "a"); compat.fake_key(false, 38, "a") end)
    end)
    assert.are.same({ "key_press Control_L", "key_release Control_L", "key_press 38", "key_release 38" }, log)
  end)

  it("skips a modifier the keymap lacks", function()
    local log = {}
    with_globals({ root = recorder(log, "Shift_L"), awesome = {} }, function()
      as(true, function() compat.fake_key(true, 38, "a") end)
    end)
    assert.are.same({ "key_press 38" }, log)
  end)

  it("gives a running grabber the key by keysym on somewm, modifiers by fake_input", function()
    local log, injected = {}, {}
    local g = { root = recorder(log), awesome = {},
      keygrabber = { isrunning = function() return true end },
      _keygrabber = { inject = function(sym, press) injected[#injected + 1] = sym .. tostring(press) return sym ~= "x" end } }
    with_globals(g, function()
      as(true, function()
        compat.fake_key(true, 9, "Escape")
        compat.fake_key(true, 50, "Shift_L")
      end)
    end)
    assert.are.same({ "Escapetrue" }, injected)
    assert.are.same({ "key_press Shift_L", "key_release Shift_L", "key_press 50" }, log)
  end)

  it("passes a key the grabber does not take on to the client", function()
    local log = {}
    local g = { root = recorder(log), awesome = { _active_modifiers = {} },
      keygrabber = { isrunning = function() return true end },
      _keygrabber = { inject = function() return false end } }
    with_globals(g, function() as(true, function() compat.fake_key(false, 53, "x") end) end)
    assert.are.same({ "key_release 53" }, log)
  end)
end)

describe("compat.exclusive_edge (#742)", function()
  local function a(t, b, l, r) return { top = t, bottom = b, left = l, right = r } end
  it("is the edge anchored alone or with both sides across it", function()
    assert.are.equal("bottom", compat.exclusive_edge(a(false, true, true, true), 120))
    assert.are.equal("bottom", compat.exclusive_edge(a(false, true, false, false), 120))
    assert.are.equal("top", compat.exclusive_edge(a(true, false, true, true), 30))
    assert.are.equal("left", compat.exclusive_edge(a(true, true, true, false), 40))
    assert.are.equal("right", compat.exclusive_edge(a(false, false, false, true), 40))
  end)
  it("is nil without a zone or for a corner or both opposite edges", function()
    assert.is_nil(compat.exclusive_edge(a(false, true, true, true), 0))
    assert.is_nil(compat.exclusive_edge(a(false, true, true, true), -1))
    assert.is_nil(compat.exclusive_edge(a(false, true, true, false), 50))
    assert.is_nil(compat.exclusive_edge(a(true, true, true, true), 50))
    assert.is_nil(compat.exclusive_edge(nil, 50))
  end)
end)

describe("compat.edge_strut and compat.edge_reserve (#729, #742)", function()
  local s1, s2 = { index = 1 }, { index = 2 }
  local function wb(s)
    local w = { screen = s, visible = true, drawin = {}, ontop = true }
    function w:struts(v) self.st = v end
    return w
  end
  -- run fn with awesome's emit_signal counting vimado::reserve, a layer_surface
  -- class listing `layers`, and gears' delayed_call running at once
  local function env(layers, fn)
    local saved_aw, saved_ls = rawget(_G, "awesome"), rawget(_G, "layer_surface")
    local signals = 0
    _G.awesome = { emit_signal = function(name) if name == "vimado::reserve" then signals = signals + 1 end end }
    _G.layer_surface = { get = function() return layers end, connect_signal = function() end }
    local ok, err = pcall(with_module, "gears", { timer = { delayed_call = function(f) f() end } },
      function() fn(function() return signals end) end)
    _G.awesome, _G.layer_surface = saved_aw, saved_ls
    assert(ok, err)
  end
  it("sets the strut alone on 4.3, which reserves nothing more", function()
    local w = wb(s1)
    as(false, function()
      compat.edge_strut(w, "bottom", 90)
      assert.are.equal(0, compat.edge_reserve(s1, "bottom"))
    end)
    assert.are.same({ left = 0, right = 0, top = 0, bottom = 90 }, w.st)
    assert.is_nil(w.drawin.bar)
  end)
  it("sums vimado's reserving bars and the layer surfaces' zones on somewm", function()
    local layers = {
      { screen = s1, mapped = true, exclusive_zone = 120, margin = { bottom = 4 },
        anchor = { bottom = true, left = true, right = true } },
      { screen = s2, mapped = true, exclusive_zone = 50, anchor = { bottom = true } },
      { screen = s1, mapped = false, exclusive_zone = 70, anchor = { bottom = true } },
      { screen = s1, mapped = true, exclusive_zone = 30, anchor = { top = true } },
    }
    env(layers, function(signals)
      as(true, function()
        local w, other = wb(s1), wb(s2)
        compat.edge_strut(w, "bottom", 90)
        compat.edge_strut(other, "bottom", 10)
        assert.are.same({ edge = "bottom", reserve = true }, w.drawin.bar)
        assert.is_false(w.ontop)
        assert.are.equal(90 + 124, compat.edge_reserve(s1, "bottom"))
        assert.are.equal(30, compat.edge_reserve(s1, "top"))
        assert.are.equal(2, signals())
        compat.edge_strut(w, "bottom", 90)  -- unchanged: no signal
        assert.are.equal(2, signals())
        compat.edge_strut(w, "bottom", 0)
        assert.is_nil(w.drawin.bar)
        assert.are.equal(124, compat.edge_reserve(s1, "bottom"))
        assert.are.equal(3, signals())
        compat.edge_strut(other, "bottom", 0)
      end)
    end)
  end)
end)
