local notifyring = require("vimado.mcp.notifyring")

-- a 4.3-shaped naughty: notify returns { id, timeout, screen } and keeps the
-- destroy callback; close(n, reason) runs it like naughty.destroy
local function fake_naughty()
  local presets = { low = {}, normal = {}, critical = {} }
  local nextid, shown = 0, {}
  local N = { config = { presets = presets } }
  function N.notify(args)
    if args.no_screen then return nil end
    nextid = nextid + 1
    -- suspended: naughty returns it with its box hidden
    local n = { id = args.replaces_id or nextid, timeout = args.timeout or 6,
      screen = { index = 1 }, destroy_cb = args.destroy, box = { visible = not args.suspend_me } }
    shown[n.id] = n
    return n
  end
  function N.close(n, reason)
    shown[n.id] = nil
    n.box.visible = false
    if n.destroy_cb then n.destroy_cb(reason) end
  end
  function N.getById(id) return shown[id] end
  return N
end

local naughty, saved
before_each(function()
  saved = package.loaded.naughty
  naughty = fake_naughty()
  package.loaded.naughty = naughty
  package.loaded["vimado.mcp.notifylog"] = nil
  notifyring.default = notifyring.new()
  require("vimado.mcp.notifylog").install({ "private" })
end)
after_each(function() package.loaded.naughty = saved end)

local function list(opts)
  return notifyring.default:list(opts or {}, require("vimado.mcp.notifylog").shown)
end

describe("mcp notification log", function()
  it("records what naughty shows, with the preset's name", function()
    naughty.notify{ title = "build", text = "done", appname = "make", preset = naughty.config.presets.critical,
      actions = { retry = function() end, open = function() end }, icon = "/x.png" }
    local e = list()[1]
    assert.are.same({ 1, "make", "build", "done", "critical", true, 6, 1 },
      { e.id, e.app, e.title, e.text, e.preset, e.icon, e.timeout, e.screen })
    assert.are.same({ "open", "retry" }, e.actions)
    assert.is_true(e.active)
    assert.is_number(e.time)
  end)

  it("names a missing preset normal and an unknown one custom", function()
    naughty.notify{ title = "a" }
    naughty.notify{ title = "b", preset = { bg = "#000000" } }
    local got = list()
    assert.are.same({ "custom", "normal" }, { got[1].preset, got[2].preset })
  end)

  it("names a D-Bus notification's preset by its urgency: naughty passes a copy", function()
    local copy = function() return { bg = "#000000" } end
    naughty.notify{ title = "a", preset = copy(), freedesktop_hints = { urgency = "\2" } }
    naughty.notify{ title = "b", preset = copy(), freedesktop_hints = { urgency = "\0" } }
    naughty.notify{ title = "c", preset = copy(), freedesktop_hints = { urgency = "\1" } }
    naughty.notify{ title = "d", freedesktop_hints = {} }
    local got = list()
    assert.are.same({ "normal", "normal", "low", "critical" },
      { got[1].preset, got[2].preset, got[3].preset, got[4].preset })
  end)

  it("records the close reason and still calls the caller's destroy", function()
    local why
    local n = naughty.notify{ title = "a", destroy = function(r) why = r end }
    naughty.close(n, 2)
    assert.are.equal(2, why)
    assert.are.same({ false, "dismissed_by_user" }, { list()[1].active, list()[1].closed })
  end)

  it("leaves the caller's args untouched", function()
    local args = { title = "a" }
    naughty.notify(args)
    assert.is_nil(args.destroy)
  end)

  it("skips a notification naughty had no screen for", function()
    assert.is_nil(naughty.notify{ title = "a", no_screen = true })
    assert.are.same({}, list())
  end)

  it("records a suspended notification as not active", function()
    naughty.notify{ title = "a", suspend_me = true }
    assert.are.same({ "a", false }, { list()[1].title, list()[1].active })
    assert.are.same({}, list{ active = true })
  end)

  it("installs once", function()
    local wrapped = naughty.notify
    require("vimado.mcp.notifylog").install({ "private" })
    assert.are.equal(wrapped, naughty.notify)
  end)

  it("hooks naughty only when mcp.allow grants the tool", function()
    local function wraps(allow)
      local fresh = fake_naughty()
      local plain = fresh.notify
      package.loaded.naughty = fresh
      package.loaded["vimado.mcp.notifylog"] = nil
      require("vimado.mcp.notifylog").install(allow)
      return fresh.notify ~= plain
    end
    assert.is_false(wraps({ "read", "act" }))
    assert.is_true(wraps({ "list_notifications" }))
  end)
end)
