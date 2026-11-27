-- normal mode's keytable (#157) fed through vimado/modal with fake commands
local modal = require("vimado.modal")
local normal = require("vimado.modes.normal")

describe("normal mode keytable", function()
  local calls, cmd, st

  before_each(function()
    calls = {}
    cmd = setmetatable({}, { __index = function(_, name)
      return function(...) calls[#calls + 1] = { name, ... } end
    end })
    st = modal.start(normal.keytable(cmd), { name = "normal" })
  end)

  -- type keys ("3", "g", ...), run the actions; -> the exit flag
  local function keys(...)
    local exited = false
    for _, k in ipairs({ ... }) do
      local actions
      st, actions = modal.feed(st, {}, k, "press")
      for _, a in ipairs(actions) do
        if a.kind == "run" then a.fn(a.ctx) elseif a.kind == "exit" then exited = true end
      end
    end
    return exited
  end

  it("hjkl focus by direction, counts repeat", function()
    keys("h", "j", "k", "l", "3", "j")
    assert.are.same({ { "focus", "left", 1 }, { "focus", "down", 1 }, { "focus", "up", 1 },
                      { "focus", "right", 1 }, { "focus", "down", 3 } }, calls)
  end)

  it("gg / G pick the first / last client, a count picks the n-th", function()
    keys("g", "g", "G", "2", "g", "g", "5", "G")
    assert.are.same({ { "client", 1 }, { "client", -1 }, { "client", 2 }, { "client", 5 } }, calls)
  end)

  it("g<n> views tag n", function()
    keys("g", "4")
    assert.are.same({ { "tag", 4 } }, calls)
    assert.are.equal("", modal.pending(st))
  end)

  it("dd closes the focused client", function()
    keys("d")
    assert.are.equal("d", modal.pending(st))
    keys("d")
    assert.are.same({ { "close" } }, calls)
  end)

  it("t… tunes the tag, scaled by the count", function()
    keys("t", ".", "3", "t", ",", "t", "m", "t", "n", "t", "]", "t", "[", "t", "l", "t", "L")
    assert.are.same({ { "mwfact", 1 }, { "mwfact", -3 }, { "nmaster", 1 }, { "nmaster", -1 },
                      { "ncol", 1 }, { "ncol", -1 }, { "layout", 1 }, { "layout", -1 } }, calls)
  end)

  it("s… moves between screens", function()
    keys("s", "s", "s", "a", "s", "m")
    assert.are.same({ { "screen", 1 }, { "screen", -1 }, { "client_to_screen" } }, calls)
  end)

  it("ZZ leaves the mode, ZQ opens the session dialog and leaves", function()
    assert.is_true(keys("Z", "Z"))
    assert.are.same({}, calls)
    st = modal.start(normal.keytable(cmd), { name = "normal" })
    assert.is_true(keys("Z", "Q"))
    assert.are.same({ { "session" } }, calls)
  end)

  it("/ opens the palette and stays; o opens the launcher and leaves (rofi grabs)", function()
    assert.is_false(keys("/"))
    assert.is_true(keys("o"))
    assert.are.same({ { "palette" }, { "launcher" } }, calls)
  end)

  it("M enters media mode", function()
    keys("M")
    assert.are.same({ { "media" } }, calls)
  end)

  it("P enters pointer mode", function()
    keys("P")
    assert.are.same({ { "pointer" } }, calls)
  end)

  it("an unbound key in a submap replays at the root", function()
    keys("t", "j")
    assert.are.same({ { "focus", "down", 1 } }, calls)
  end)

  it("labels every key for the keyhint", function()
    local function check(kt, where)
      for _, item in ipairs(modal.help(kt)) do
        assert.is_string(item.label, where .. item.key)
        local e = kt[item.key]
        if item.sub and e then check(e, where .. item.key) end
      end
    end
    check(normal.keytable(cmd), "")
  end)
end)
