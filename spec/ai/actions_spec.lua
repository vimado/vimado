-- spec/ai/actions_spec.lua
require("spec.helpers.awesome_mock")

local actions = require("vimado.ai.actions")

-- Extend mock to support kill() and move_to_tag()
local function setup_clients()
  local killed = {}
  local moved  = {}
  local clients = {
    { window = 100, name = "Terminal",   class = "xterm",   instance = "xterm",
      minimized = false, maximized = false, floating = false, sticky = false,
      ontop = false, fullscreen = false, screen = 1, focused = true,
      geometry = function() return { x=0,y=0,w=800,h=600 } end,
      tags = function() return {{ name="1", index=1 }} end,
      kill        = function(self) killed[#killed+1] = self.window end,
      move_to_tag = function(self, t) moved[#moved+1] = { c=self.window, t=t.name } end,
      raise       = function(self) end,
    },
    { window = 200, name = "Firefox",    class = "firefox", instance = "Navigator",
      minimized = true, maximized = false, floating = false, sticky = false,
      ontop = false, fullscreen = false, screen = 1, focused = false,
      geometry = function() return { x=100,y=100,w=1200,h=800 } end,
      tags = function() return {{ name="2", index=2 }} end,
      kill        = function(self) killed[#killed+1] = self.window end,
      move_to_tag = function(self, t) moved[#moved+1] = { c=self.window, t=t.name } end,
      raise       = function(self) end,
    },
  }
  client.get = function() return clients end
  return killed, moved, clients
end

local function setup_tags()
  local tag1 = { name = "1", index = 1, selected = true,  layout = { name="tile" }, screen = 1,
                 delete = function() end }
  local tag2 = { name = "2", index = 2, selected = false, layout = { name="floating" }, screen = 1,
                 delete = function() end }
  awful.screen.focused = function()
    return {
      tags = { tag1, tag2 },
      selected_tag = tag1,
    }
  end
  awful.tag = {
    find_by_name = function(s, name)
      for _, t in ipairs(s.tags) do if t.name == name then return t end end
    end,
    add    = function(name, opts) return { name = name, opts = opts } end,
    delete = function(t) t.delete(t) end,
    viewonly = function(t) t.selected = true end,
  }
  awful.layout = {
    set  = function(layout, tag) tag.layout = layout end,
    suit = {
      tile     = { name = "tile", left = { name = "tileleft" }, bottom = { name = "tilebottom" } },
      floating = { name = "floating" },
      max      = { name = "max" },
      spiral   = { name = "spiral", dwindle = { name = "dwindle" } },
      fair     = { name = "fair", horizontal = { name = "fairh" } },
    },
    layouts = {},
  }
  awful.spawn = { easy_async = function() end }
  return tag1, tag2
end

describe("actions registry", function()
  it("has at least 12 registered actions", function()
    assert.truthy(#actions.registry >= 12)
  end)
  it("each action has required fields", function()
    for _, a in ipairs(actions.registry) do
      assert.is_string(a.name,        "action missing name")
      assert.is_string(a.description, "action missing description: " .. (a.name or "?"))
      assert.is_table(a.params,       "action missing params: " .. (a.name or "?"))
      assert.is_function(a.execute,   "action missing execute: " .. (a.name or "?"))
    end
  end)
end)

describe("actions.find()", function()
  it("finds action by name", function()
    local a = actions.find("close_client")
    assert.is_not_nil(a)
    assert.equals("close_client", a.name)
  end)
  it("returns nil for unknown action", function()
    assert.is_nil(actions.find("nonexistent_action"))
  end)
end)

describe("close_client", function()
  it("kills client by class", function()
    local killed = setup_clients()
    local a = actions.find("close_client")
    a.execute({ class = "firefox" })
    assert.truthy(#killed > 0)
    assert.equals(200, killed[1])
  end)
  it("refuses to close everything when no matcher is given", function()
    local killed = setup_clients()
    assert.has_error(function() actions.find("close_client").execute({}) end)
    assert.equals(0, #killed)
  end)
  it("errors when nothing matches", function()
    local killed = setup_clients()
    assert.has_error(function() actions.find("close_client").execute({ class = "nope" }) end,
                     "no matching client (window=nil class=nope name=nil)")
  end)
  it("matches class case-insensitively", function()
    local killed = setup_clients()
    actions.find("close_client").execute({ class = "XTerm" })
    assert.equals(100, killed[1])
  end)
  it("kills client by window id", function()
    local killed = setup_clients()
    local a = actions.find("close_client")
    a.execute({ window = 100 })
    assert.equals(100, killed[1])
  end)
  it("kills client by name", function()
    local killed = setup_clients()
    local a = actions.find("close_client")
    a.execute({ name = "Terminal" })
    assert.equals(100, killed[1])
  end)
  it("closes through vimado.freezer, which thaws a frozen client first", function()
    local _, _, clients = setup_clients()
    local saved, closed = package.loaded["vimado.freezer"], {}
    package.loaded["vimado.freezer"] = { close = function(c) closed[#closed+1] = c.window end }
    clients[1].kill = function() error("bypassed the freezer") end
    local ok, err = pcall(actions.find("close_client").execute, { window = 100 })
    package.loaded["vimado.freezer"] = saved
    assert.is_true(ok, err)
    assert.are.same({ 100 }, closed)
  end)
end)

describe("minimize_client / unminimize_client", function()
  it("sets minimized=true", function()
    local killed, moved, clients = setup_clients()
    local a = actions.find("minimize_client")
    a.execute({ class = "xterm" })
    assert.is_true(clients[1].minimized)
  end)
  it("sets minimized=false", function()
    local killed, moved, clients = setup_clients()
    local a = actions.find("unminimize_client")
    a.execute({ window = 200 })
    assert.is_false(clients[2].minimized)
  end)
end)

describe("focus_client", function()
  it("sets client.focus", function()
    local killed, moved, clients = setup_clients()
    client.focus = nil
    local a = actions.find("focus_client")
    a.execute({ class = "firefox" })
    assert.equals(clients[2], client.focus)
  end)
end)

describe("move_client_to_tag", function()
  it("moves client to tag by name", function()
    local killed, moved, clients = setup_clients()
    setup_tags()
    local a = actions.find("move_client_to_tag")
    a.execute({ window = 100, tag = "2" })
    assert.equals(1, #moved)
    assert.equals("2", moved[1].t)
  end)
end)

describe("focus_tag", function()
  it("calls t:view_only", function()
    local tag1, tag2 = setup_tags()
    local called = false
    tag2.view_only = function(t) called = true; assert.equals(tag2, t) end
    local a = actions.find("focus_tag")
    a.execute({ name = "2" })
    assert.is_true(called)
  end)
  it("errors on unknown tag", function()
    setup_tags()
    assert.has_error(function() actions.find("focus_tag").execute({ name = "nope" }) end,
                     "no such tag: nope")
  end)
end)

describe("spawn", function()
  it("calls awful.spawn with cmd", function()
    setup_tags()
    local spawned = nil
    awful.spawn = function(cmd) spawned = cmd end
    local a = actions.find("spawn")
    a.execute({ cmd = "firefox" })
    assert.equals("firefox", spawned)
  end)
end)

describe("set_beautiful", function()
  it("sets beautiful property", function()
    local a = actions.find("set_beautiful")
    beautiful.bg_normal = "#000000"
    a.execute({ key = "bg_normal", value = "#ff0000" })
    assert.equals("#ff0000", beautiful.bg_normal)
  end)
end)

describe("set_layout", function()
  local suit_name = {
    tile = "tile", tileleft = "tileleft", tilebottom = "tilebottom",
    floating = "floating", max = "max", spiral = "spiral", dwindle = "dwindle",
    fair = "fair", fairh = "fairh", bsp = "bsp",
  }
  for name, want in pairs(suit_name) do
    it("sets " .. name, function()
      local t = setup_tags()
      actions.find("set_layout").execute({ tag = "1", layout = name })
      assert.equals(want, t.layout.name)
    end)
  end
  it("errors on an unknown layout and leaves the tag alone", function()
    local t = setup_tags()
    assert.has_error(function()
      actions.find("set_layout").execute({ tag = "1", layout = "nope" })
    end, "unknown layout: nope")
    assert.equals("tile", t.layout.name)
  end)
  describe("through vimado.liner (ADR 0015)", function()
    local calls, saved
    before_each(function()
      calls, saved = {}, package.loaded["vimado.liner"]
      package.loaded["vimado.liner"] = {
        insert = function(s, at, opts) calls[#calls + 1] = { "insert", at, opts }
          if not calls.refuse then return { index = at } end
        end,
        delete = function(t) calls[#calls + 1] = { "delete", t }; return not calls.refuse end,
      }
    end)
    after_each(function() package.loaded["vimado.liner"] = saved end)

    it("create_tag appends a named line", function()
      setup_tags()
      actions.find("create_tag").execute({ name = "web", layout = "max" })
      assert.are.equal(3, calls[1][2])
      assert.are.equal("web", calls[1][3].name)
      assert.are.equal("max", calls[1][3].layout.name)
    end)

    it("create_tag errors at the line cap", function()
      setup_tags()
      calls.refuse = true
      assert.has_error(function() actions.find("create_tag").execute({}) end,
        "no line added: max_lines reached")
    end)

    it("delete_tag goes through liner.delete and reports a refusal", function()
      setup_tags()
      actions.find("delete_tag").execute({ index = "2" })
      assert.are.equal("delete", calls[1][1])
      assert.are.equal(2, calls[1][2].index)
      calls.refuse = true
      assert.has_error(function() actions.find("delete_tag").execute({ index = "1" }) end)
    end)
  end)

  it("create_tag propagates the unknown-layout error", function()
    setup_tags()
    assert.has_error(function()
      actions.find("create_tag").execute({ name = "x", layout = "nope" })
    end, "unknown layout: nope")
  end)
end)
