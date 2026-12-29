local menus = require("vimado.menus")
local config = require("vimado.config")

-- live lines as vimado/deskmenu passes them: titles ("" = an empty line)
local live = { { name = "kitty" }, { name = "" }, { name = "web" } }

describe("menus.desk", function()
  local items = menus.desk(live)

  it("opens with the awesome wm section and its actions", function()
    assert.are.equal("awesome wm", items[1].section)
    assert.are.equal("launcher", items[2].action)
    assert.are.equal("palette", items[3].action)
    assert.are.same({ "mod", ":" }, items[3].keys)
    assert.are.equal("layout", items[4].action)
    assert.are.equal("gutter", items[5].action)
    assert.are.equal("restart", items[6].action)
    assert.are.same({ "mod", "shift", "z", "R" }, items[6].keys)
    assert.are.equal("config", items[7].action)
    assert.is_true(items[8].sep)
    assert.are.equal("lines", items[9].section)
  end)

  it("adds the day/night toggle only with a theme pair (#286)", function()
    for _, it in ipairs(items) do assert.is_not.equal("daynight", it.action) end
    local paired = menus.desk(live, { theme_pair = { day = "manga-kami", night = "manga-yoru" } })
    assert.are.equal("daynight", paired[7].action)
    assert.are.same({ "mod", "shift", "z", "t" }, paired[7].keys)
    assert.are.equal("config", paired[8].action)
    assert.is_true(paired[9].sep)
  end)

  it("puts the installed keys on the gutter row, a `keys` override too", function()
    local bindings = require("vimado.bindings")
    local kt = require("vimado.modes.normal").keytable({})
    local function keys(over)
      local paths, ids = bindings.user_paths(kt, over)
      local bound = bindings.derive(bindings.entries(kt, paths), { modkey = "Mod4", modal = true, keys = ids })
      return menus.desk(live, { modkey = "Mod4" }, bound)[5].keys
    end
    assert.are.same({ "mod", "shift", "z", "b" }, keys(nil))
    assert.are.same({ "mod", "f5" }, keys({ ["mod+F5"] = { "Z", "b" } }))
    assert.are.same({ "mod", "f6", "b" }, keys({ ["quit keys"] = "mod+F6" }))
    assert.are.same({}, keys({ ["quit keys"] = false }))
  end)

  it("lists the gutter once in the palette: as its key's row, not the menu's", function()
    for _, s in ipairs(menus.palette(config, {}, "Mod4")) do
      for _, it in ipairs(s.items) do assert.is_not.equal("gutter", it.action) end
    end
  end)

  it("lists every live line by its label with mod+n (ADR 0015)", function()
    local tags = {}
    for _, it in ipairs(items) do
      if it.action == "tag" then tags[#tags + 1] = it end
    end
    assert.are.equal(3, #tags)
    assert.are.equal("1 kitty", tags[1].label)
    assert.are.equal("2", tags[2].label)
    assert.are.equal(3, tags[3].arg)
    assert.are.same({ "mod", "3" }, tags[3].keys)
  end)

  it("gives line 10 and later no mod chip", function()
    local many = {}
    for i = 1, 10 do many[i] = { name = "" } end
    local last
    for _, it in ipairs(menus.desk(many)) do if it.action == "tag" then last = it end end
    assert.are.equal(10, last.arg)
    assert.are.same({}, last.keys)
  end)

  it("ends with a separator and the danger power row", function()
    assert.is_true(items[#items - 1].sep)
    assert.are.equal("power", items[#items].action)
    assert.is_true(items[#items].danger)
  end)
end)

describe("menus.desk Files entry", function()
  it("spawns file_manager above the power row; absent without a cfg", function()
    local got = menus.desk({}, { file_manager = "thunar" })
    local files = got[#got - 1]
    assert.are.equal("files", files.label)
    assert.are.equal("spawn", files.action)
    assert.are.equal("thunar", files.arg)
    assert.are.equal("power", got[#got].action)
    for _, it in ipairs(menus.desk({})) do assert.is_not.equal("files", it.label) end
  end)
end)

describe("menus.palette Files", function()
  it("is listed once, under applications", function()
    local cfg = { terminal = "foot", editor = "vim", file_manager = "thunar", tags = {} }
    local n, where = 0, nil
    for _, s in ipairs(menus.palette(cfg, {}, "Mod4")) do
      for _, it in ipairs(s.items) do
        if it.label == "Files" then n, where = n + 1, s.title end
      end
    end
    assert.are.equal(1, n)
    assert.are.equal("applications", where)
  end)
end)

describe("menus.apps", function()
  it("builds commands from the terminal and editor", function()
    local apps = menus.apps({ terminal = "foot", editor = "vim" })
    local by = {}
    for _, a in ipairs(apps) do by[a.name] = a end
    assert.are.equal("foot", by.kitty.cmd)
    assert.are.same({ "mod", "enter" }, by.kitty.keys)
    assert.are.equal("foot -e vim", by.neovim.cmd)
    assert.is_nil(by.firefox.keys)
  end)

  it("lists Files with the file_manager command", function()
    local apps = menus.apps({ terminal = "foot", editor = "vim", file_manager = "nautilus" })
    local by = {}
    for _, a in ipairs(apps) do by[a.name] = a end
    assert.are.equal("nautilus", by.Files.cmd)
  end)
end)

describe("menus.keys", function()
  local hk = {
    { mod = { "Mod4" }, key = "r", description = "launcher", group = "launcher" },
    { mod = { "Mod4", "Control" }, key = "r", description = "restart", group = "awesome" },
    { mod = { "Mod4" }, key = "Return", description = "terminal", group = "launcher" },
    { mod = { "Mod4" }, key = "#10", description = "view tag 1", group = "tag" },
    { mod = { "Mod4" }, key = "#11", description = "view tag 2", group = "tag" },
    { mod = { "Mod4", "Shift" }, key = "#10", description = "move to tag 1", group = "tag" },
    { mod = { "Mod4" }, key = "x" },  -- no description: not listed
  }
  local rows = menus.keys(hk, "Mod4")

  it("maps modifiers and keysyms to keycaps and keeps the record index", function()
    assert.are.same({ "mod", "r" }, rows[1].keys)
    assert.are.equal(1, rows[1].hotkey)
    assert.are.same({ "mod", "ctl", "r" }, rows[2].keys)
    assert.are.same({ "mod", "enter" }, rows[3].keys)
  end)

  it("collapses the per-tag bindings into one row each, with their own rows to pick from (#507)", function()
    assert.are.equal("view tag n", rows[4].label)
    assert.are.same({ "mod", "1..9" }, rows[4].keys)
    assert.is_nil(rows[4].hotkey)
    assert.are.equal("move to tag n", rows[5].label)
    assert.are.same({ "mod", "shift", "1..9" }, rows[5].keys)
    assert.are.equal(2, #rows[4].each)
    assert.are.same({ label = "view tag 2", hint = "tag", glyph = "#", icon = "line", keys = { "mod", "2" }, hotkey = 5 }, rows[4].each[2])
    assert.are.same({ "mod", "shift", "1" }, rows[5].each[1].keys)
  end)

  it("ends with the esc and right-click rows, run as desk menu actions (#507)", function()
    assert.are.equal(7, #rows)
    assert.are.same({ "esc" }, rows[6].keys)
    assert.are.same({ "right-click" }, rows[7].keys)
    assert.are.equal("close", rows[6].action)
    assert.are.equal("menu", rows[7].action)
  end)
end)

describe("menus.keys system keys", function()
  it("prints short keycaps and the media glyph for unmodified XF86 / Print keys", function()
    local rows = menus.keys({
      { mod = {}, key = "XF86AudioRaiseVolume", description = "volume up", group = "media" },
      { mod = {}, key = "XF86MonBrightnessDown", description = "brightness down", group = "media" },
      { mod = {}, key = "Print", description = "screenshot", group = "media" },
    }, "Mod4")
    assert.are.same({ "vol+" }, rows[1].keys)
    assert.are.same({ "bri-" }, rows[2].keys)
    assert.are.same({ "print" }, rows[3].keys)
    assert.are.equal("✦", rows[1].glyph)
    assert.are.equal(1, rows[1].hotkey)
  end)
end)

describe("menus.palette", function()
  local sections = menus.palette(config, {}, "Mod4")

  it("has applications, awesome wm and keybindings in order", function()
    assert.are.equal("applications", sections[1].title)
    assert.are.equal("awesome wm", sections[2].title)
    assert.are.equal("keybindings", sections[3].title)
    assert.are.equal("spawn", sections[1].items[1].action)
  end)

  it("carries the desk commands minus itself, no lines (rowsrc lists them)", function()
    local wm, by = sections[2].items, {}
    for _, it in ipairs(wm) do by[it.label] = it end
    assert.is_nil(by["command palette"])
    assert.are.equal("restart", by["restart awesome"].action)
    for _, it in ipairs(wm) do assert.is_not.equal("tag", it.action) end
    assert.is_true(wm[#wm].danger)
  end)

  it("offers :tutor, except inside a lesson (#271)", function()
    local row
    for _, it in ipairs(sections[2].items) do if it.label == "vimado tutor" then row = it end end
    assert.are.equal("tutor", row.action)
    assert.truthy(row.arg[1]:find("bin/vimado%-tutor$"))
    for _, it in ipairs(menus.palette(config, {}, "Mod4", nil, true)[2].items) do
      assert.is_not.equal("vimado tutor", it.label)
    end
  end)
end)

describe("menus.filter", function()
  local sections = menus.palette(config, {
    { mod = { "Mod4", "Shift" }, key = "r", description = "restart", group = "awesome" },
  }, "Mod4")

  it("keeps everything for an empty query", function()
    assert.are.equal(3, #menus.filter(sections, "  "))
  end)

  it("matches keycaps and drops empty sections", function()
    local got = menus.filter(sections, "SHIFT")
    assert.are.equal(2, #got)
    assert.are.equal("awesome wm", got[1].title)
    assert.are.equal("restart awesome", got[1].items[1].label)
    assert.are.equal("restart", got[2].items[1].label)
  end)

  it("matches hints", function()
    local got = menus.filter(sections, "editor")
    assert.are.equal(1, #got)
    assert.are.equal("neovim", got[1].items[1].label)
  end)
end)

describe("menus.modes", function()
  local function fn() end
  local modes = {
    { name = "normal", label = "normal", keytable = { label = "normal", h = { fn, label = "focus left" },
      t = { label = "tag", ["."] = { fn, label = "wider master" } } } },
    { name = "media", label = "media", keytable = { label = "media", space = { fn, label = "play / pause" } } },
  }
  it("lists every mode's keys under the mode name, with the keys to run (#507)", function()
    local s = menus.modes(modes, "mod+;")
    assert.are.equal("modes", s.title)
    assert.are.equal("mod+;", s.note)
    assert.are.equal(3, #s.items)
    assert.are.same({ "t", "." }, s.items[2].keys)
    assert.are.equal("wider master", s.items[2].label)
    assert.are.equal("normal", s.items[2].hint)
    assert.are.equal("media", s.items[3].hint)
    assert.are.equal("normal", s.items[2].mode)
    assert.are.same({ "t", "." }, s.items[2].mode_keys)
    assert.are.equal("media", s.items[3].mode)
  end)
  it("runs a row that needs a key of yours up to that key (#507)", function()
    local s = menus.modes({ { name = "normal", label = "normal", keytable = { label = "normal",
      m = { label = "set mark", patterns = { { "%a", { fn, label = "set mark" } } } },
      patterns = { { "%a", { fn, label = "any" } } } } } })
    local by = {}
    for _, it in ipairs(s.items) do by[it.label] = it.mode_keys end
    assert.are.same({ ["set mark"] = { "m" }, any = {} }, by)
  end)
  it("is found by mode name or label under the palette filter", function()
    local s = menus.modes(modes)
    assert.are.equal(1, #menus.filter({ s }, "wider")[1].items)
    assert.are.equal(1, #menus.filter({ s }, "media")[1].items)
  end)
end)

-- the mode palette (#220): ? in a mode lists its keys as runnable rows
describe("menus.mode_rows", function()
  local function fn() end
  local kt = { label = "normal", h = { fn, label = "focus left" },
    t = { label = "tag", s = { fn, label = "tag to next screen" } },
    m = { label = "set mark", patterns = { { "%a", { fn, label = "set mark" } } } },
    patterns = { { "%*", { fn, label = "next of this class" } } } }

  it("lists the current table's leaves with the keys to feed, skipping the ones a pattern needs", function()
    local s = menus.mode_rows({ mode = "normal", label = "normal", mode_label = "normal", table = kt, keys = {} })
    assert.are.equal("normal", s.title)
    local rows = {}
    for _, it in ipairs(s.items) do rows[#rows + 1] = table.concat(it.mode_keys, " ") .. "=" .. it.label end
    assert.are.same({ "h=focus left", "t s=tag to next screen", "*=next of this class" }, rows)
    assert.are.same({ "t", "s" }, s.items[2].keys)
  end)

  it("scopes to an open sub-state and names it", function()
    local s = menus.mode_rows({ mode = "normal", label = "tag", mode_label = "normal", table = kt.t,
                                keys = { "t" }, pending = "t" })
    assert.are.equal("normal · t tag", s.title)
    assert.are.same({ { "s" } }, { s.items[1].mode_keys })
  end)
end)

describe("menus.palette applications (#248)", function()
  it("lists the installed apps when given, after the configured terminal, editor and file manager", function()
    local rows = { { glyph = "◇", label = "Firefox", hint = "web", keys = {}, action = "spawn", arg = "firefox" } }
    local apps = menus.palette(config, {}, "Mod4", rows)[1]
    assert.are.equal("applications", apps.title)
    assert.are.equal(4, #apps.items)
    assert.are.same({ "Terminal", config.terminal, "mod", "enter" },
      { apps.items[1].label, apps.items[1].arg, apps.items[1].keys[1], apps.items[1].keys[2] })
    assert.are.equal(config.terminal .. " -e " .. config.editor, apps.items[2].arg)
    assert.are.equal(config.file_manager, apps.items[3].arg)
    assert.are.equal(rows[1], apps.items[4])
  end)

  it("turns the built-in apps into spawn rows for the launcher's fallback", function()
    local rows = menus.app_rows(config)
    assert.are.equal(#menus.apps(config), #rows)
    assert.are.same({ "spawn", config.terminal }, { rows[2].action, rows[2].arg })
    assert.is_nil(rows[1].app)
  end)

  it("filters by a row's search text", function()
    local secs = { { title = "applications", items = {
      { label = "kitty", hint = "Terminal emulator", keys = {}, search = "shell tty" } } } }
    assert.are.equal(1, #menus.filter(secs, "shell"))
    assert.are.equal(0, #menus.filter(secs, "browser"))
  end)

  it("finds the power dialog by \"power\", before the row that closes it", function()
    for _, query in ipairs({ "power", "power dialog" }) do
      local hits = menus.filter({ menus.palette(config, {}, "Mod4")[2], menus.palette(config, {}, "Mod4")[3] }, query)
      assert.are.equal("power", hits[1].items[1].action)
    end
  end)

  it("falls back to the built-in rows before the first scan", function()
    assert.are.equal(#menus.apps(config), #menus.palette(config, {}, "Mod4", {})[1].items)
    assert.are.equal(#menus.apps(config), #menus.palette(config, {}, "Mod4")[1].items)
  end)
end)

describe("menus.edit_argv", function()
  it("is terminal -e editor path, the path one entry", function()
    assert.are.same({ "kitty", "-e", "nvim", "/h/my dir/c.lua" },
      menus.edit_argv({ terminal = "kitty", editor = "nvim" }, "/h/my dir/c.lua"))
  end)
  it("splits knobs that carry flags", function()
    assert.are.same({ "foot", "-T", "x", "-e", "nvim", "-u", "NONE", "/c.lua" },
      menus.edit_argv({ terminal = "foot -T x", editor = "nvim -u NONE" }, "/c.lua"))
  end)
  it("palette and desk list open vimado config", function()
    local n = 0
    for _, it in ipairs(menus.desk({})) do if it.action == "config" then n = n + 1 end end
    assert.are.equal(1, n)
  end)
end)

-- #507: every row of the plain palette runs something on Enter
describe("menus.palette rows", function()
  it("are all runnable, on the real normal keytable too", function()
    local cmd = setmetatable({}, { __index = function() return function() end end })
    local kt = require("vimado.modes.normal").keytable(cmd)
    local cfg = { terminal = "kitty", editor = "nvim", file_manager = "thunar", root = "/r/", theme_pair = {} }
    local secs = menus.palette(cfg, { { mod = { "Mod4" }, key = "#10", description = "view tag 1", group = "tag" },
      { mod = { "Mod4" }, key = "u", description = "undo", group = "normal" } }, "Mod4", nil)
    secs[#secs + 1] = menus.modes({ { name = "normal", label = "normal", keytable = kt } })
    local n = 0
    for _, s in ipairs(secs) do
      for _, it in ipairs(s.items) do
        n = n + 1
        assert.is_truthy(it.action or it.hotkey or it.each or (it.mode and it.mode_keys), s.title .. ": " .. it.label)
      end
    end
    assert.is_true(n > 100)
  end)
end)

-- #507: what a modes row feeds must reach the very entry it lists
describe("menus.modes key paths", function()
  local modal = require("vimado.modal")
  -- one distinct function per effect name, so a wrong entry can't pass
  local function effects()
    return setmetatable({}, { __index = function(t, k)
      local f = function() end
      rawset(t, k, f)
      return f
    end })
  end
  local function tables()
    return {
      normal = require("vimado.modes.normal").keytable(effects()),
      client = require("vimado.clientmode").keytable(effects()),
      media = require("vimado.mediamode").keytable(effects()),
      visual = require("vimado.visualmode").keytable(effects()),
    }
  end
  local function entry_at(kt, path)
    local e = kt
    for _, k in ipairs(path) do e = e[k] end
    if type(e) == "table" and e.press then e = e.press end
    if type(e) == "table" then return e[1] end
    return e
  end

  for name, kt in pairs(tables()) do
    it("run the listed entry of " .. name .. " mode", function()
      local bad, n = {}, 0
      for _, it in ipairs(menus.modes({ { name = name, label = name, keytable = kt } }).items) do
        local st, acts = modal.feed_keys(modal.start(kt, { name = name, once = true }), it.mode_keys)
        local fn = entry_at(kt, it.mode_keys)
        n = n + 1
        local ok = fn == modal.undo
          or (fn == nil and st.active and #acts == 0)  -- waits for the key a pattern needs
        if not ok and fn == nil then for _, a in ipairs(acts) do ok = ok or a.kind == "run" end end
        for _, a in ipairs(acts) do ok = ok or a.fn == fn end
        if not ok then bad[#bad + 1] = table.concat(it.mode_keys, " ") .. " (" .. it.label .. ")" end
      end
      assert.is_true(n > 10)
      assert.are.same({}, bad)
    end)
  end
end)

describe("row pictograms (#487)", function()
  local lineicons = require("vimado.lineicons")
  local function check(rows)
    for _, r in ipairs(rows) do
      if r.icon then assert.is_true(#lineicons.ops(r.icon) > 0, r.label) end
    end
  end
  it("every icon a menu or palette row names is a lineicons id", function()
    local cfg = { terminal = "kitty", editor = "nvim", file_manager = "thunar", theme_pair = true }
    check(menus.desk({ { name = "a" } }, cfg))
    check(menus.pinned(cfg))
    check(menus.app_rows(cfg))
    for _, sec in ipairs(menus.palette(cfg, {}, "Mod4", nil, false)) do check(sec.items) end
  end)
  it("keeps manga's text glyphs beside them", function()
    for _, r in ipairs(menus.app_rows({ terminal = "kitty", editor = "nvim", file_manager = "thunar" })) do
      assert.is_string(r.glyph)
    end
  end)
end)

describe("nahui wording and key names", function()
  local skin = require("vimado.skin")
  after_each(function() skin.use("manga"); menus.shifted = nil end)
  local modes = { { name = "normal", label = "normal", keytable = { h = { function() end, label = "focus left" } } } }
  it("puts key labels in sentence case in nahui only", function()
    local hk = { { mod = { "Mod4" }, key = "b", description = "toggle gutter", group = "awesome" } }
    assert.are.equal("toggle gutter", menus.keys(hk, "Mod4")[1].label)
    assert.are.equal("focus left", menus.modes(modes).items[1].label)
    skin.use("nahui")
    assert.are.equal("Toggle gutter", menus.keys(hk, "Mod4")[1].label)
    assert.are.equal("Focus left", menus.modes(modes).items[1].label)
    assert.are.equal("vimado tutor", skin.row_label("nahui", "vimado tutor"))
  end)
  it("prints punctuation keys as characters", function()
    assert.are.equal(";", menus.keycap("semicolon"))
    assert.are.equal("mod+;", menus.modes(modes, "Mod4+semicolon", "Mod4").note)
    assert.are.equal("ctl+mod+/", menus.combo("Control+Mod4+slash", "Mod4"))
  end)
  it("prints shift with punctuation as the character it types: mod+: is not mod+;", function()
    assert.are.equal("mod+:", menus.combo("Mod4+Shift+semicolon", "Mod4"))
    assert.are.equal("mod+shift+r", menus.combo("Mod4+Shift+r", "Mod4"))
    assert.are.same({ "mod", ":" }, menus.keys({ { mod = { "Mod4", "Shift" }, key = "semicolon",
      description = "command palette" } }, "Mod4")[1].keys)
    -- de: normal mode's key is shift+comma, which types ;
    menus.shifted = function(k) return k == "comma" and ";" or nil end
    assert.are.equal("mod+;", menus.combo("Mod4+Shift+comma", "Mod4"))
    assert.are.equal("mod+:", menus.combo("Mod4+Shift+semicolon", "Mod4"))
    menus.shifted = nil
  end)
end)
