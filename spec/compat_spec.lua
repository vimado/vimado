local compat = require("vimado.compat")

-- run fn with package.loaded[name] = mod, restoring it after
local function with_module(name, mod, fn)
  local saved = package.loaded[name]
  package.loaded[name] = mod
  local ok, err = pcall(fn)
  package.loaded[name] = saved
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

describe("compat.root_keys", function()
  it("calls root.keys on 4.3 and the capi root._keys on somewm", function()
    local saved = rawget(_G, "root")
    local calls = {}
    _G.root = { keys = function(k) calls[#calls + 1] = { "keys", k }; return "old" end,
                _keys = function(k) calls[#calls + 1] = { "_keys", k }; return "capi" end }
    local list = {}
    as(false, function() assert.are.equal("old", compat.root_keys()) end)
    as(true, function() assert.are.equal("capi", compat.root_keys(list)) end)
    assert.are.same({ { "keys" }, { "_keys", list } }, calls)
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
