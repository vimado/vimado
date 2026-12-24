local utf8 = require("vimado.luacompat").utf8
local settings = require("vimado.settings")
local config = require("vimado.config")
local palette = require("vimado.palette")
local schema = require("vimado.mcp.schema")
local policy = require("vimado.mcp.policy")

-- a line: t.name is its title (vimado/liner), vimado_name the user's name
local function tag(i, name, layout, selected, urgent, vimado_name)
  return { index = i, name = name, vimado_name = vimado_name, layout = { name = layout }, selected = selected,
           urgent = urgent or false }
end

local function client_(win, name, class, t, s)
  return { window = win, name = name, class = class, instance = class:lower(),
           floating = false, minimized = false, maximized = false, fullscreen = false,
           urgent = false, screen = s,
           geometry = function() return { x = 0, y = 26, width = 640, height = 480 } end,
           tags = function() return { t } end }
end

local saved = {}
local s1
before_each(function()
  settings.replace(config, settings.resolve({ mcp = true }, { root = "/opt/vimado/" }))
  palette.apply(config.theme)
  saved.client, saved.screen = _G.client, _G.screen
  local tags = { tag(1, "dev", "tile", true, false, "dev"), tag(2, "Firefox", "max", false, true) }
  s1 = { index = 1, tags = tags, selected_tags = { tags[1] },
         geometry = { x = 0, y = 0, width = 1280, height = 800 },
         workarea = { x = 32, y = 28, width = 1248, height = 772 },
         mygutter = { visible = true } }
  for _, t in ipairs(tags) do t.screen = s1 end
  local cs = { client_(4194307, "~/dev — nvim", "kitty", tags[1], s1),
               client_(4194400, ("x"):rep(300), "Firefox", tags[2], s1) }
  tags[1].clients = function() return { cs[1] } end
  tags[2].clients = function() return { cs[2] } end
  _G.screen = setmetatable({ s1, primary = s1, count = function() return 1 end }, {})
  _G.client = { focus = cs[1], get = function() return cs end }
end)
after_each(function() _G.client, _G.screen = saved.client, saved.screen end)

local function tools()
  local all = {}
  for _, mod in ipairs{ "windows", "tags", "vimado", "inspect", "chrome", "session" } do
    package.loaded["vimado.mcp.tools." .. mod] = nil
    for _, t in ipairs(require("vimado.mcp.tools." .. mod)) do all[t.name] = t end
  end
  return all
end
local function run(name, args) return tools()[name].handler(args or {}) end

describe("mcp read tools", function()
  it("are every read-tier tool, each with a valid schema", function()
    local all = tools()
    for _, n in ipairs(policy.TIERS.read) do
      assert.is_table(all[n], n)
      assert.are.equal("object", all[n].inputSchema.type)
      assert.is_false(all[n].inputSchema.additionalProperties)
    end
  end)

  it("list_windows reports clients, titles withheld without the private tier", function()
    local r = run("list_windows")
    assert.is_true(r.ok)
    local w = r.result.windows
    assert.are.equal(2, #w)
    assert.are.same({ id = 4194307, class = "kitty", instance = "kitty",
      screen = 1, tags = { "dev" }, focused = true, floating = false, minimized = false, hidden = false,
      maximized = false, fullscreen = false, urgent = false, marked = false,
      geometry = { x = 0, y = 26, width = 640, height = 480 } }, w[1])
    assert.are.same({ "title" }, r.result.withheld)
    assert.is_false(w[2].focused)
  end)

  it("list_windows shows clipped, untrusted titles with the private tier", function()
    config.mcp = { allow = { "read", "private" } }
    local r = run("list_windows")
    assert.are.equal("~/dev — nvim", r.result.windows[1].title)
    assert.are.equal(201, utf8.len(r.result.windows[2].title))
    assert.is_nil(r.result.withheld)
  end)

  it("list_tags reports each screen's tags with layout and ink", function()
    local t = run("list_tags").result.tags
    assert.are.same({ screen = 1, index = 1, name = "dev", label = "1 dev", layout = "tile", selected = true,
      urgent = false, clients = 1, ink = config.global_ink }, t[1])
    assert.is_true(t[2].urgent)
    assert.is_nil(t[2].name)
    assert.are.equal("2 Firefox", t[2].label)
  end)

  it("list_screens reports geometry, workarea and selected tags", function()
    local s = run("list_screens").result.screens[1]
    assert.are.same({ index = 1, primary = true, focused_client = true, selected_tags = { "1 dev" },
      geometry = s1.geometry, workarea = s1.workarea, gutter = true }, s)
  end)

  it("vimado_state reports theme, skin, inks, tags and the agent's own allowance", function()
    -- vimado.mcp.ack reads GLib's monotonic clock; stand in for it
    package.loaded["vimado.mcp.ack"] = { state = function() return { state = "listening", count = 0 } end }
    -- vimado.modes needs awful: stand in, no mode running
    package.loaded["vimado.modes"] = { info = function() return nil end }
    local st = run("vimado_state").result
    package.loaded["vimado.mcp.ack"], package.loaded["vimado.modes"] = nil, nil
    assert.is_nil(st.modal)
    assert.are.same({ state = "listening", count = 0 }, st.agent)
    assert.are.equal("manga-kami", st.theme)
    assert.are.equal("manga", st.skin)
    assert.are.equal("normal", st.density)
    assert.is_string(st.ink)
    assert.is_nil(st.tag_inks)
    assert.are.equal(20, st.max_lines)
    assert.are.same({ "read", "act" }, st.mcp_allow)
    assert.are.same({ index = 1, name = "dev", label = "1 dev", layout = "tile" }, st.tags[1])
    assert.are.same({ index = 2, label = "2 Firefox", layout = "max" }, st.tags[2])
    assert.are.equal("pattern", st.wallpaper.mode)
  end)

  it("vimado_state reports the running mode, its keys as help rows (#163)", function()
    package.loaded["vimado.mcp.ack"] = { state = function() return { state = "listening", count = 0 } end }
    package.loaded["vimado.modes"] = { info = function()
      return { mode = "normal", mode_label = "normal", label = "normal", pending = "3g", count = 3,
        keys = { "g" }, table = { j = { label = "down", function() end } } }
    end }
    local st = run("vimado_state").result
    package.loaded["vimado.mcp.ack"], package.loaded["vimado.modes"] = nil, nil
    assert.are.same({ mode = "normal", mode_label = "normal", label = "normal", pending = "3g", count = 3,
      keys = { "g" }, once = false, help = { { key = "j", label = "down", sub = false } } }, st.modal)
  end)

  it("vimado_config_validate checks an overlay against the live config", function()
    assert.are.same({ valid = true }, run("vimado_config_validate", { overlay = { global_ink = "cyan" } }).result)
    local r = run("vimado_config_validate", { overlay = { global_ink = "pink" } }).result
    assert.is_false(r.valid)
    assert.matches("'global_ink' must be one of", r.error)
    -- validating never changes the live config
    assert.are.equal("red", config.global_ink)
  end)

  it("vimado_log tails the ring, filtered by level", function()
    local logring = require("vimado.mcp.logring")
    local saved_ring = logring.default
    logring.default = logring.new(10)
    logring.default:push("info", "mcp", "call list_tags")
    logring.default:push("error", "awesome", "boom")
    local all = run("vimado_log").result.lines
    local errs = run("vimado_log", { level = "error" }).result.lines
    logring.default = saved_ring
    assert.are.equal(2, #all)
    assert.are.same({ "boom" }, { errs[1].text })
    assert.are.equal(1, #errs)
  end)

  it("vimado_tokens: the live theme with fonts and metrics, another without", function()
    local live = run("vimado_tokens").result
    assert.are.same({ config.theme, true }, { live.theme, live.live })
    assert.are.equal(palette.role.wibar_bg, live.roles.wibar_bg)
    assert.is_number(live.metrics.wibar_height)
    assert.is_string(live.fonts.mono)
    local other = run("vimado_tokens", { theme = "nahui-midnight" }).result
    assert.are.same({ "nahui", false }, { other.skin, other.live })
    assert.is_nil(other.metrics)
    assert.are.equal(require("vimado.tokens").themes["nahui-midnight"].bg, other.roles.bg)
  end)

  it("vimado_contrast reports the pairs, worst first", function()
    local res = run("vimado_contrast", { theme = "manga-sakura" }).result
    assert.are.equal("manga-sakura", res.theme)
    assert.is_true(#res.pairs > 10)
    assert.is_true(res.pairs[1].ratio <= res.pairs[#res.pairs].ratio)
    assert.are.equal("'theme' must be one of: " .. table.concat(tools().vimado_tokens.inputSchema.properties.theme.enum, ", "),
      schema.check(tools().vimado_tokens.inputSchema, { theme = "x" }))
  end)

  it("vimado_widgets_state lists the cells with clipped output", function()
    local watchers = require("vimado.widgets.watchers")
    watchers._reset()
    watchers.add{ name = "cpu", bar = "sidebar", command = "cat /proc/stat", interval = 2 }
      :report(("x"):rep(900), "", "exit", 0, 100)
    local res = run("vimado_widgets_state").result
    watchers._reset()
    assert.are.same({ "cpu", 1, 100 }, { res.watchers[1].name, res.watchers[1].runs, res.watchers[1].last_at })
    assert.is_true(utf8.len(res.watchers[1].output) < 450)
    assert.is_number(res.now)
  end)

  it("vimado_widgets_state withholds a private cell's output unless the private tier", function()
    local watchers = require("vimado.widgets.watchers")
    watchers._reset()
    watchers.add{ name = "player", bar = "sidebar", command = "mpc status", interval = 5, private = true }
      :report("Artist - Song\n[playing]", "mpd: refused", "exit", 1, 100)
    local p = run("vimado_widgets_state").result.watchers[1]
    assert.are.same({ nil, true, "mpd: refused", 1 }, { p.output, p.withheld, p.error, p.runs })
    assert.is_nil(p.private)
    config.mcp = { allow = { "read", "private" } }
    p = run("vimado_widgets_state").result.watchers[1]
    watchers._reset()
    assert.are.same({ "Artist - Song\n[playing]", nil }, { p.output, p.withheld })
  end)

  it("vimado_widgets_state reports a cell's screen by its index now", function()
    local watchers = require("vimado.widgets.watchers")
    watchers._reset()
    local s = { valid = true, index = 2 }
    watchers.add{ name = "cpu", bar = "sidebar" }:set("screen", s)
    watchers.add{ name = "mem", bar = "sidebar", screen = { valid = false, index = 1 } }
    s.index = 1  -- RandR removed screen 1
    local res = run("vimado_widgets_state").result
    watchers._reset()
    assert.are.equal(1, res.watchers[1].screen)
    assert.is_nil(res.watchers[2].screen)
  end)

  it("list_notifications: newest first, the daemon's owner, active from notifylog", function()
    local notifyring = require("vimado.mcp.notifyring")
    local ring, saved_n, saved_k = notifyring.default, package.loaded.naughty, package.loaded["vimado.notifications"]
    notifyring.default = notifyring.new()
    notifyring.default:record{ id = 1, title = "old" }
    notifyring.default:record{ id = 2, title = "new" }
    local notifylog, saved_shown = require("vimado.mcp.notifylog"), nil
    saved_shown, notifylog.shown = notifylog.shown, function(id) return id == 2 end
    package.loaded["vimado.notifications"] = { owner_state = function() return { status = "vimado" } end }
    local res = run("list_notifications").result
    local only = run("list_notifications", { active = true }).result
    notifyring.default, package.loaded.naughty, package.loaded["vimado.notifications"] = ring, saved_n, saved_k
    notifylog.shown = saved_shown
    assert.are.same({ 2, 1 }, { res.notifications[1].id, res.notifications[2].id })
    assert.are.same({ true, false }, { res.notifications[1].active, res.notifications[2].active })
    assert.are.equal(1, #only.notifications)
    assert.are.same({ status = "vimado" }, res.daemon)
  end)

  it("session_state: reads each section, and a failed one as its error", function()
    local saved_l, saved_a = package.loaded.lgi, package.loaded.awful
    local files = { "vimado-session.target", "vimado-picom.service" }
    package.loaded.lgi = { Gio = { FileQueryInfoFlags = {}, File = { new_for_path = function()
      return { enumerate_children = function()
        local i = 0
        return { next_file = function()
          i = i + 1
          return files[i] and { get_name = function() return files[i] end }
        end, close = function() end }
      end }
    end } } }
    local argvs = {}
    package.loaded.awful = { spawn = { easy_async = function(argv, cb)
      argvs[#argvs + 1] = argv
      if argv[1] == "xrdb" then return "xrdb: not found" end
      if argv[1] == "systemctl" then
        cb("Id=vimado-picom.service\nLoadState=loaded\nActiveState=active\nSubState=running\nResult=success\n", "", "exit", 0)
      else
        cb("Screen 0: minimum 8 x 8, current 1280 x 800, maximum 32767 x 32767\ndefault connected primary 1280x800+0+0 0mm x 0mm\n", "", "exit", 0)
      end
      return 1
    end } }
    local co = coroutine.wrap(function() return run("session_state") end)
    local start = co()
    local res
    start(function(r) res = co(r) end)
    package.loaded.lgi, package.loaded.awful = saved_l, saved_a
    assert.are.same({ "vimado-picom.service", "vimado-session.target" }, { argvs[1][#argvs[1] - 1], argvs[1][#argvs[1]] })
    assert.are.same({ "vimado-picom.service", "running" },
      { res.result.systemd.units[1].unit, res.result.systemd.units[1].sub })
    assert.are.same({ error = "xrdb: not found" }, res.result.xrdb)
    assert.are.same({ 1280, "default", true }, { res.result.xrandr.width, res.result.xrandr.outputs[1].name,
      res.result.xrandr.outputs[1].primary })
  end)

  it("session_state on somewm: wlr-randr's outputs, the primary screen's marked (#402)", function()
    local saved_l, saved_a, compat = package.loaded.lgi, package.loaded.awful, require("vimado.compat")
    package.loaded.lgi = { Gio = { FileQueryInfoFlags = {}, File = { new_for_path = function()
      return { enumerate_children = function() return nil end }
    end } } }
    local argvs = {}
    package.loaded.awful = { spawn = { easy_async = function(argv, cb)
      argvs[#argvs + 1] = argv
      if argv[1] == "wlr-randr" then
        cb('[{"name":"HEADLESS-1","enabled":true,"modes":[{"width":1280,"height":720,"refresh":0,'
          .. '"preferred":false,"current":true}],"position":{"x":0,"y":0},"transform":"normal","scale":1}]', "", "exit", 0)
      else
        cb("", "", "exit", 0)
      end
      return 1
    end } }
    compat.somewm = true
    _G.screen.primary.outputs = { { name = "HEADLESS-1" } }
    local co = coroutine.wrap(function() return run("session_state") end)
    local res
    co()(function(r) res = co(r) end)
    package.loaded.lgi, package.loaded.awful, compat.somewm = saved_l, saved_a, false
    _G.screen.primary.outputs = nil
    assert.are.same({ "wlr-randr", "--json" }, argvs[#argvs])
    assert.is_nil(res.result.xrandr)
    assert.are.same({ 1280, "HEADLESS-1", true, { width = 1280, height = 720, x = 0, y = 0 } },
      { res.result.wlr_randr.width, res.result.wlr_randr.outputs[1].name, res.result.wlr_randr.outputs[1].primary,
        res.result.wlr_randr.outputs[1].geometry })
  end)

  it("vimado_widget_tree refuses a bar that isn't there", function()
    local res = run("vimado_widget_tree", { bar = "wibar", screen = 1 })  -- the stub has no wibar
    assert.are.same({ false, "screen 1 has no wibar" }, { res.ok, res.error })
    assert.are.equal("no screen 3", run("vimado_widget_tree", { bar = "sidebar", screen = 3 }).error)
  end)

  it("vimado_widget_tree refuses arguments for another bar", function()
    assert.are.equal("window is only for bar titlebar", run("vimado_widget_tree", { bar = "wibar", window = 1 }).error)
    assert.are.equal("position is only for bar titlebar",
      run("vimado_widget_tree", { bar = "sidebar", position = "top" }).error)
    assert.are.equal("screen is not for bar titlebar: pass window",
      run("vimado_widget_tree", { bar = "titlebar", screen = 1 }).error)
  end)

  it("vimado_widget_tree reads colours and fonts off the widgets", function()
    -- cairo pattern stand-ins; lgi's get_rgba returns the cairo status first
    local function solid(r, g, b, a)
      return { get_type = function() return "SOLID" end,
               get_rgba = function() return "SUCCESS", r, g, b, a end }
    end
    local gradient = { get_type = function() return "LINEAR" end }
    local text = { _private = { layout = { get_font_description = function()
                     return { to_string = function() return "Iosevka 9" end } end } },
                   get_text = function() return "dev" end }
    local fill = { _private = { background = solid(0, 0, 0, 0), foreground = solid(1, 0.5, 0, 1) } }
    local grad = { _private = { background = gradient } }
    local function H(w, kids)
      return { get_widget = function() return w end, get_size = function() return 10, 10 end,
               get_children = function() return kids or {} end,
               get_matrix_to_device = function()
                 return { transform_rectangle = function(_, x, y, ww, hh) return x, y, ww, hh end } end }
    end
    s1.mywibar = { visible = true, x = 0, y = 0, width = 1280, height = 26,
                   _drawable = { _widget_hierarchy = H(fill, { H(text), H(grad) }) } }
    local res = run("vimado_widget_tree", { bar = "wibar", screen = 1 })
    assert.is_true(res.ok)
    local r = res.result.root
    assert.are.same({ "#00000000", "#ff8000" }, { r.bg, r.fg })  -- translucent keeps its alpha
    assert.are.same({ "dev", "Iosevka 9" }, { r.children[1].text, r.children[1].font })
    assert.are.equal("pattern", r.children[2].bg)
  end)

  it("vimado_widget_tree reports a titlebar hidden since manage", function()
    local c = client.focus
    c.titlebar_top = function() return {}, 0 end  -- size 0: no surface, never drawn
    package.loaded["vimado.titlebars"] = { drawables = { [c] = { top = {} } } }
    local res = run("vimado_widget_tree", { bar = "titlebar" })
    package.loaded["vimado.titlebars"] = nil
    assert.is_true(res.ok)
    assert.are.same({ false, 0, nil }, { res.result.visible, res.result.nodes, res.result.root })
    c.titlebar_top = function() return {}, 26 end
    package.loaded["vimado.titlebars"] = { drawables = { [c] = { top = {} } } }
    res = run("vimado_widget_tree", { bar = "titlebar" })
    package.loaded["vimado.titlebars"] = nil
    assert.are.equal("titlebar not drawn yet", res.error)
  end)

  it("schemas reject stray arguments", function()
    assert.are.equal("unknown key 'x'", schema.check(tools().list_windows.inputSchema, { x = 1 }))
  end)
end)

describe("mcp tool modules", function()
  it("register into one registry: every name has a tier, none twice", function()
    local registry = require("vimado.mcp.registry")
    local r = registry.new()
    for _, mod in ipairs(require("vimado.mcp").TOOLS) do
      for _, t in ipairs(require("vimado.mcp.tools." .. mod)) do r:add(t) end
    end
    for _, tier in ipairs(policy.ORDER) do
      for _, n in ipairs(policy.TIERS[tier]) do assert.is_table(r:get(n), n) end
    end
  end)
end)
