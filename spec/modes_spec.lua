-- vimado/modes.lua against stubbed awful.keygrabber, gears.timer and awesome
-- signals: the driver's bookkeeping (actions, switches, timeout, signals).
describe("modes (#156)", function()
  local modes, grabbers, timers, signals, warnings, connected, saved

  local function press(key, mods) grabbers[#grabbers](mods or {}, key, "press") end
  local function release(key, mods) grabbers[#grabbers](mods or {}, key, "release") end
  local function events()
    local out = {}
    for _, s in ipairs(signals) do out[#out + 1] = s[1] end
    return out
  end

  before_each(function()
    grabbers, timers, signals, warnings, connected = {}, {}, {}, {}, {}
    saved = { awesome = _G.awesome, screen = _G.screen }
    _G.awesome = {
      emit_signal = function(name, ev, info)
        if name == "vimado::modal" then signals[#signals + 1] = { ev, info } end
      end,
      connect_signal = function(name, fn) connected["awesome " .. name] = fn end,
    }
    _G.screen = { connect_signal = function(name, fn) connected["screen " .. name] = fn end }
    package.loaded["awful"] = {
      keygrabber = {
        run = function(fn) grabbers[#grabbers + 1] = fn; return fn end,
        stop = function(fn)
          for i, g in ipairs(grabbers) do if g == fn then table.remove(grabbers, i) end end
        end,
      },
      key = setmetatable({ ignore_modifiers = { "Lock", "Mod2" } }, {
        __call = function(_, mods, key, fn, data)
          return { { modifiers = mods, key = key, press = fn, data = data } }
        end,
      }),
    }
    package.loaded["gears"] = {
      timer = { start_new = function(t, fn)
        local tm = { timeout = t, fn = fn }
        tm.stop = function() tm.stopped = true end
        timers[#timers + 1] = tm
        return tm
      end },
      debug = { print_warning = function(m) warnings[#warnings + 1] = m end },
    }
    package.loaded["vimado.modes"] = nil
    modes = require("vimado.modes")
    saved.stderr = io.stderr
    io.stderr = { write = function() end }
  end)

  after_each(function()
    io.stderr = saved.stderr
    _G.awesome, _G.screen = saved.awesome, saved.screen
    package.loaded["awful"], package.loaded["gears"], package.loaded["vimado.modes"] = nil, nil, nil
  end)

  it("enters on a grabber, Escape from the root leaves and stops it", function()
    modes.register("normal", { label = "normal" })
    modes.enter("normal")
    assert.are.equal(1, #grabbers)
    assert.are.same({ "enter" }, events())
    assert.are.equal("normal", signals[1][2].mode)
    assert.are.equal("", signals[1][2].pending)
    press("Escape")
    assert.are.equal(0, #grabbers)
    assert.is_nil(modes.info())
    assert.are.same({ "enter", "exit" }, events())
    assert.are.same({ mode = "normal" }, signals[2][2])
  end)

  it("ignores the entry key's releases", function()
    modes.register("normal", {})
    modes.enter("normal")
    release("semicolon", { "Mod4" })
    release("Super_L", { "Mod4" })
    assert.are.equal("normal", modes.info().mode)
    assert.are.same({ "enter" }, events())
  end)

  it("signals pending keys and runs actions with their ctx", function()
    local got
    modes.register("normal", { g = { label = "go", patterns = { { "%d", function(ctx) got = ctx end } } } })
    modes.enter("normal")
    press("3")
    assert.are.equal("3", signals[#signals][2].pending)
    press("g")
    assert.are.same({ "g" }, signals[#signals][2].keys)
    assert.are.equal("go", signals[#signals][2].label)
    press("5")
    assert.are.same({ "5" }, got.captures)
    assert.are.equal(3, got.count)
    assert.are.equal("", signals[#signals][2].pending)
    assert.are.same({ "enter", "state", "state", "state" }, events())
  end)

  it("sends no state signal for a command that leaves nothing pending", function()
    modes.register("normal", { j = function() end })
    modes.enter("normal")
    press("j")
    assert.are.same({ "enter" }, events())
  end)

  it("Escape with keys pending only clears them", function()
    modes.register("normal", { t = { x = function() end } })
    modes.enter("normal")
    press("t")
    press("Escape")
    assert.are.equal("normal", modes.info().mode)
    assert.are.equal("", modes.info().pending)
    press("Escape")
    assert.is_nil(modes.info())
  end)

  it("arms the timeout after every key; firing clears, then exits", function()
    modes.register("normal", { timeout = 2, t = { x = function() end } })
    modes.enter("normal")
    assert.are.equal(2, timers[1].timeout)
    press("t")
    assert.is_true(timers[1].stopped)
    timers[2].fn()
    assert.are.equal("", modes.info().pending)
    timers[3].fn()
    assert.is_nil(modes.info())
    assert.are.equal(0, #grabbers)
  end)

  it("switches modes from an action without running the rest of the batch", function()
    local left = 0
    modes.register("visual", {})
    modes.register("normal", { v = function() modes.enter("visual") end }, { on_exit = function() left = left + 1 end })
    modes.enter("normal")
    press("v")
    assert.are.equal("visual", modes.info().mode)
    assert.are.equal(1, #grabbers)
    assert.are.equal(1, left)
    assert.are.same({ "enter", "exit", "enter" }, events())
  end)

  it("runs exit actions and keeps undo across runs", function()
    local undone = 0
    modes.register("normal", {
      q = { function() end, exit = true },
      x = function() return function() undone = undone + 1 end end,
    })
    modes.enter("normal")
    press("x")
    press("q")
    assert.is_nil(modes.info())
    modes.register("normal", { u = require("vimado.modal").undo })
    modes.enter("normal")
    press("u")
    assert.are.equal(1, undone)
  end)

  it("warns on a failing action and keeps the mode", function()
    modes.register("normal", { e = function() error("boom") end })
    modes.enter("normal")
    press("e")
    assert.matches("boom", warnings[1])
    assert.are.equal("normal", modes.info().mode)
  end)

  it("leaves the mode on restart and screen removal", function()
    modes.register("normal", {})
    modes.setup()
    modes.enter("normal")
    connected["awesome exit"](true)
    assert.is_nil(modes.info())
    modes.enter("normal")
    connected["screen removed"]({})
    assert.is_nil(modes.info())
    assert.are.equal(0, #grabbers)
  end)

  it("fails fast on an unknown mode or a bad keytable", function()
    assert.has_error(function() modes.enter("nope") end, 'modes: no mode "nope"')
    assert.has_error(function() modes.register("bad", { x = 1 }) end)
  end)

  describe("entry_key", function()
    local function bound(mods, key) return { modifiers = mods, key = key } end

    it("binds the combo to enter the mode", function()
      modes.register("normal", {})
      local k = modes.entry_key("Mod4+semicolon", "normal", { bound({ "Mod4" }, "p") }, {})
      assert.are.same({ "Mod4" }, k[1].modifiers)
      assert.are.equal("semicolon", k[1].key)
      assert.are.equal("modal", k[1].data.group)
      k[1].press()
      assert.are.equal("normal", modes.info().mode)
    end)

    it("refuses a combo bound already, whatever the lock modifiers", function()
      assert.is_nil(modes.entry_key("Mod4+p", "normal", { bound({ "Mod2", "Mod4" }, "p") }, {}))
      assert.matches("modal.key Mod4%+p is bound already", warnings[1])
      assert.is_nil(modes.entry_key("Shift+Mod4+c", "normal", {}, { bound({ "Mod4", "Shift" }, "c") }))
    end)
  end)
end)
