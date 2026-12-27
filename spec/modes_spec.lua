-- vimado/modes.lua against stubbed awful.keygrabber, gears.timer and awesome
-- signals: the driver's bookkeeping (actions, switches, timeout, signals).
describe("modes (#156)", function()
  local modes, grabbers, timers, signals, warnings, connected, saved
  local delayed, toasts, macro_signals

  local function press(key, mods) grabbers[#grabbers](mods or {}, key, "press") end
  local function release(key, mods) grabbers[#grabbers](mods or {}, key, "release") end
  local function events()
    local out = {}
    for _, s in ipairs(signals) do out[#out + 1] = s[1] end
    return out
  end

  before_each(function()
    grabbers, timers, signals, warnings, connected = {}, {}, {}, {}, {}
    delayed, toasts, macro_signals = {}, {}, {}
    saved = { awesome = _G.awesome, screen = _G.screen }
    _G.awesome = {
      emit_signal = function(name, ev, info)
        if name == "vimado::modal" then signals[#signals + 1] = { ev, info } end
        if name == "vimado::macro" then macro_signals[#macro_signals + 1] = ev or false end
      end,
      connect_signal = function(name, fn) connected["awesome " .. name] = fn end,
      disconnect_signal = function(name, fn)
        if connected["awesome " .. name] == fn then connected["awesome " .. name] = nil end
      end,
    }
    package.loaded["naughty"] = { notify = function(args) toasts[#toasts + 1] = args.text end }
    _G.screen = { connect_signal = function(name, fn) connected["screen " .. name] = fn end }
    _G.client = {}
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
      timer = { delayed_call = function(fn) delayed[#delayed + 1] = fn end, start_new = function(t, fn)
        local tm = { timeout = t, fn = fn }
        tm.stop = function() tm.stopped = true end
        timers[#timers + 1] = tm
        return tm
      end },
      debug = { print_warning = function(m) warnings[#warnings + 1] = m end },
    }
    package.loaded["vimado.modes"], package.loaded["vimado.digitrow"] = nil, nil
    modes = require("vimado.modes")
    saved.stderr = io.stderr
    io.stderr = { write = function() end }
  end)

  after_each(function()
    io.stderr = saved.stderr
    _G.awesome, _G.screen, _G.client = saved.awesome, saved.screen, nil
    package.loaded["awful"], package.loaded["gears"], package.loaded["vimado.modes"] = nil, nil, nil
    package.loaded["naughty"], package.loaded["vimado.insert"], package.loaded["vimado.cmdpalette"] = nil, nil, nil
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

  -- Xephyr takes the keyboard on Ctrl+Shift, which the mode's grab keeps from it
  describe("Ctrl+Shift on a nested X window", function()
    local function enter(class)
      _G.client = { focus = { class = class } }
      modes.register("normal", { g = { x = function() end } })
      modes.enter("normal")
    end

    it("leaves the mode, in either order", function()
      for _, k in ipairs({ { "Control_L", "Shift_L", "Control" }, { "Shift_R", "Control_L", "Shift" } }) do
        enter("Xephyr")
        press(k[1])
        assert.are.equal("normal", modes.info().mode)
        press(k[2], { "Mod2", k[3] })
        assert.is_nil(modes.info())
        assert.are.equal(0, #grabbers)
      end
    end)
    it("keeps it on another window, with keys pending or with another modifier", function()
      enter("XTerm")
      press("Shift_L", { "Control" })
      assert.are.equal("normal", modes.info().mode)
      _G.client.focus = nil
      press("Shift_L", { "Control" })
      assert.are.equal("normal", modes.info().mode)
      _G.client.focus = { class = "Xephyr" }
      press("Shift_L", { "Control", "Mod4" })
      press("g")
      press("Shift_L", { "Control" })
      assert.are.equal("normal", modes.info().mode)
    end)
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

  it("lists the registered modes, normal first (#162)", function()
    assert.are.same({}, modes.modes())
    modes.register("pointer", { label = "point" })
    modes.register("normal", { label = "normal" })
    modes.register("media", {})
    -- a question an action asks (#595's close?) is no mode to list
    modes.register("close", { label = "close 2 clients?" }, { transient = true })
    local got = {}
    for _, m in ipairs(modes.modes()) do got[#got + 1] = m.name .. ":" .. m.label end
    assert.are.same({ "normal:normal", "media:media", "pointer:point" }, got)
    assert.is_table(modes.modes()[1].keytable)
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

  it("record_undo (#282): an undo from outside the modes goes on normal's stack", function()
    local undone = {}
    modes.register("normal", { u = require("vimado.modal").undo })
    modes.record_undo(function() undone[#undone + 1] = "out" end)
    modes.enter("normal")
    modes.record_undo(function() undone[#undone + 1] = "in" end)
    press("u")
    press("u")
    assert.are.same({ "in", "out" }, undone)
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

  it("fails fast on an unknown mode, a bad keytable or bad options", function()
    assert.has_error(function() modes.enter("nope") end, 'modes: no mode "nope"')
    assert.has_error(function() modes.register("bad", { x = 1 }) end)
    assert.has_error(function() modes.register("bad", {}, { on_exit = "x" }) end,
      "modes: bad: on_exit must be a function")
    assert.has_error(function() modes.register("bad", {}, { parent = "bad" }) end,
      "modes: bad: parent must be another mode's name")
    modes.register("orphan", {}, { parent = "missing" })
    assert.has_error(function() modes.enter("orphan") end, 'modes: orphan: no parent mode "missing"')
  end)

  local function trace()
    local out = {}
    for _, s in ipairs(signals) do out[#out + 1] = s[1] .. ":" .. tostring(s[2].mode) end
    return table.concat(out, " ")
  end

  it("signals exit before on_exit runs", function()
    local seen
    modes.register("normal", {}, { on_exit = function() seen = trace() end })
    modes.enter("normal")
    modes.exit()
    assert.are.equal("enter:normal exit:normal", seen)
  end)

  it("the automaton's exit returns to the parent; exit() leaves outright", function()
    modes.register("normal", { label = "normal" })
    modes.register("visual", { label = "visual", q = { function() end, exit = true } }, { parent = "normal" })
    modes.enter("visual")
    press("Escape")
    assert.are.equal("normal", modes.info().mode)
    assert.are.equal("enter:visual exit:visual enter:normal", trace())
    assert.are.equal(1, #grabbers)
    modes.enter("visual")
    press("q")
    assert.are.equal("normal", modes.info().mode)
    modes.enter("visual")
    modes.exit()
    assert.is_nil(modes.info())
    assert.are.equal(0, #grabbers)
  end)

  it("share_undo: an action in the child leaves its undo on the parent's stack", function()
    local undone = 0
    local undo = function() undone = undone + 1 end
    modes.register("normal", { label = "normal", u = { require("vimado.modal").undo, label = "undo" },
      v = { function() modes.enter("visual") end } })
    modes.register("visual", { label = "visual", d = { function() return undo end, exit = true } },
      { parent = "normal", share_undo = true })
    modes.enter("normal")
    press("v")
    press("d")
    assert.are.equal("normal", modes.info().mode)
    press("u")
    assert.are.equal(1, undone)
  end)

  it("refuses enter() from on_exit, so a switch can't replace a mode silently", function()
    modes.register("a", {}, { on_exit = function() modes.enter("c") end })
    modes.register("b", {})
    modes.register("c", {})
    modes.enter("a")
    modes.enter("b")
    assert.are.equal("b", modes.info().mode)
    assert.are.equal("enter:a exit:a enter:b", trace())
    assert.matches("on_exit must not enter%(%)", warnings[1])
    assert.are.equal(1, #grabbers)
  end)

  it("unqueues its grabber and stays out when the keyboard can't be grabbed", function()
    local run = package.loaded["awful"].keygrabber.run
    package.loaded["awful"].keygrabber.run = function(fn) run(fn); error("unable to grab keyboard") end
    modes.register("normal", {})
    assert.is_false(modes.enter("normal"))
    assert.are.equal(0, #grabbers)
    assert.is_nil(modes.info())
    assert.matches("normal not entered: .*unable to grab keyboard", warnings[1])
    assert.are.same({}, events())
    package.loaded["awful"].keygrabber.run = run
    assert.is_true(modes.enter("normal"))
  end)

  it("reports the root label beside the sub-state's", function()
    modes.register("normal", { label = "normal", t = { label = "tag" } })
    modes.enter("normal")
    press("t")
    assert.are.equal("normal", modes.info().mode_label)
    assert.are.equal("tag", modes.info().label)
  end)

  describe("entry_key", function()
    local function bound(mods, key) return { modifiers = mods, key = key } end

    it("binds the combo to enter the mode", function()
      modes.register("normal", {})
      local k = modes.entry_key("Mod4+semicolon", "normal", { { bound({ "Mod4" }, "p") }, {} })
      assert.are.same({ "Mod4" }, k[1].modifiers)
      assert.are.equal("semicolon", k[1].key)
      assert.are.equal("modal", k[1].data.group)
      k[1].press()
      assert.are.equal("normal", modes.info().mode)
    end)

    it("binds a keysym the layout shifts as Shift + its key (#344)", function()
      modes.register("normal", {})
      local de = { { level = 1, base = "comma" } }
      local k = modes.entry_key("Mod4+semicolon", "normal", {}, de)
      assert.are.same({ "Mod4", "Shift" }, k[1].modifiers)
      assert.are.equal("comma", k[1].key)
      assert.is_nil(modes.entry_key("Mod4+semicolon", "normal", { { bound({ "Shift", "Mod4" }, "comma") } }, de))
      assert.matches("modal.key Mod4%+semicolon is bound already", warnings[1])
    end)

    it("refuses a combo bound already, whatever the lock modifiers", function()
      assert.is_nil(modes.entry_key("Mod4+p", "normal", { { bound({ "Mod2", "Mod4" }, "p") } }))
      assert.matches("modal.key Mod4%+p is bound already", warnings[1])
      assert.is_nil(modes.entry_key("Shift+Mod4+c", "normal", { {}, { bound({ "Mod4", "Shift" }, "c") } }))
    end)

    it("reads the tag keycodes #10..#19 as the digit row", function()
      assert.is_nil(modes.entry_key("Mod4+1", "normal", { { bound({ "Mod4" }, "#10") } }))
      assert.is_nil(modes.entry_key("Mod4+0", "normal", { { bound({ "Mod4" }, "#19") } }))
      assert.is_not_nil(modes.entry_key("Mod4+2", "normal", { { bound({ "Mod4" }, "#10") } }))
    end)

    it("checks a later binding passed as a record (the vimado AI chat key)", function()
      assert.is_nil(modes.entry_key("Mod4+g", "normal", { {}, {}, { { modifiers = { "Mod4" }, key = "g" } } }))
    end)
  end)

  describe("follow_layout (#344, #401)", function()
    it("rebinds the entry key as the layout moves ; and keeps one hotkeys record", function()
      local digitrow, saved_root = require("vimado.digitrow"), _G.root
      local changed, at
      digitrow.on_keys_changed = function(fn) changed = fn; return true end
      digitrow.levels = function() return at end
      local hotkeys = {}
      package.loaded["awful"].key.hotkeys = hotkeys
      local new_key = getmetatable(package.loaded["awful"].key).__call
      getmetatable(package.loaded["awful"].key).__call = function(self, mods, key, fn, data)
        hotkeys[#hotkeys + 1] = data
        return new_key(self, mods, key, fn, data)
      end
      local other = { modifiers = { "Mod4" }, key = "p" }
      local keys = { other }
      _G.root = { keys = function(k) if k then keys = k end return keys end }
      local enter = modes.entry_key("Mod4+semicolon", "normal", {})
      keys[#keys + 1] = enter[1]
      modes.follow_layout(enter, "Mod4+semicolon", "normal", {})
      at = { { level = 1, base = "comma" } }
      changed()
      assert.are.equal(other, keys[1])
      assert.are.same({ "comma", 1 }, { keys[2].key, #keys - 1 })
      at = nil
      changed()
      changed()
      assert.are.same({ "semicolon", 1 }, { keys[2].key, #keys - 1 })
      assert.are.equal(1, #hotkeys)
      _G.root = saved_root
      getmetatable(package.loaded["awful"].key).__call = new_key
    end)
  end)

  describe("global keys while a mode holds (ADR 0014)", function()
    local bindings = require("vimado.bindings")
    local ran

    local function globals(list)
      local out = bindings.derive(list, { modkey = "Mod4", ignore = { "Lock", "Mod2" } })
      modes.set_globals(bindings.index(out))
    end

    before_each(function()
      ran = {}
      _G.client = { focus = "C" }
      _G.awesome.xkb_get_group_names = function() return "pc+us+inet(evdev)" end
      _G.awesome.xkb_get_layout_group = function() return 0 end
    end)
    after_each(function() _G.client = nil end)

    it("runs a global's command on its chord and stays in the mode", function()
      modes.register("normal", { j = function() ran[#ran + 1] = "line down" end })
      globals({ { id = "focus next", global = "mod+j", fn = function(ctx) ran[#ran + 1] = ctx.client end },
                { id = "swap next", global = "mod+Shift+j", fn = function() ran[#ran + 1] = "swap" end },
                { id = "move to tag 1", global = "mod+Shift+#10", fn = function() ran[#ran + 1] = "tag 1" end } })
      modes.enter("normal")
      press("j", { "Mod4" })
      press("J", { "Mod4", "Shift" })
      press("!", { "Mod4", "Shift" })
      press("j")
      assert.are.same({ "C", "swap", "tag 1", "line down" }, ran)
      assert.are.equal("normal", modes.info().mode)
    end)

    it("without a keymap (no Gdk), folds mod+shift+symbol on a US layout only", function()
      modes.register("normal", {})
      globals({ { id = "move to tag 9", global = "mod+Shift+#18", fn = function() ran[#ran + 1] = "tag 9" end } })
      _G.awesome.xkb_get_group_names = function() return "pc+de+inet(evdev)" end
      modes.enter("normal")
      press("(", { "Mod4", "Shift" })  -- QWERTZ shift+8
      assert.are.same({}, ran)
    end)

    it("lets the mode's own exact binding win", function()
      modes.register("normal", { ["Mod4+j"] = function() ran[#ran + 1] = "mode" end })
      globals({ { id = "focus next", global = "mod+j", fn = function() ran[#ran + 1] = "global" end } })
      modes.enter("normal")
      press("j", { "Mod4" })
      assert.are.same({ "mode" }, ran)
    end)

    it("checks before * so a pending f{c} doesn't take the chord, and drops the pending keys", function()
      modes.register("normal", { f = { ["*"] = function() ran[#ran + 1] = "class" end } })
      globals({ { id = "focus next", global = "mod+j", fn = function() ran[#ran + 1] = "global" end } })
      modes.enter("normal")
      press("f")
      press("j", { "Mod4" })
      assert.are.same({ "global" }, ran)
      assert.are.equal("", modes.info().pending)
    end)

    it("never passes Escape through: with any modifiers it cancels, then leaves", function()
      modes.register("normal", { t = { x = function() end } })
      globals({ { id = "view last tag", global = "mod+Escape", fn = function() ran[#ran + 1] = "last tag" end } })
      modes.enter("normal")
      press("t")
      press("Escape", { "Mod4" })
      assert.are.same({}, ran)
      assert.are.equal("", modes.info().pending)
      press("Escape", { "Mod4" })
      assert.are.same({}, ran)
      assert.is_nil(modes.info())
    end)

    -- ADR 0016: a normal-mode global is its key
    local function nglobals(list)
      for _, e in ipairs(list) do e.mode = "normal" end
      globals(list)
    end

    it("feeds a normal global's keys in normal mode, after dropping the pending ones", function()
      modes.register("normal", { j = function() ran[#ran + 1] = "line down" end,
                                 t = { x = function() ran[#ran + 1] = "tx" end } })
      nglobals({ { id = "line down", global = "mod+j", keys = { "j" } } })
      modes.enter("normal")
      press("t")
      press("j", { "Mod4" })
      assert.are.same({ "line down" }, ran)
      assert.are.equal("", modes.info().pending)
      assert.are.equal("normal", modes.info().mode)
    end)

    it("leaves another mode for normal and feeds the key there", function()
      modes.register("normal", { j = function() ran[#ran + 1] = "line down" end })
      modes.register("client", { h = function() end }, { parent = "normal" })
      nglobals({ { id = "line down", global = "mod+j", keys = { "j" } } })
      modes.enter("client")
      press("j", { "Mod4" })
      assert.are.same({ "line down" }, ran)
      assert.are.equal("normal", modes.info().mode)
    end)

    it("leaves the mode before an exit global runs", function()
      modes.register("normal", {})
      local mode_then
      globals({ { id = "launcher", global = "mod+r", exit = true,
                  fn = function() mode_then = modes.info() or false end } })
      modes.enter("normal")
      press("r", { "Mod4" })
      assert.is_false(mode_then)
      assert.are.equal(0, #grabbers)
    end)
  end)

  -- vivid's run_once (ADR 0016)
  describe("run_once", function()
    local ran
    before_each(function() ran = {} end)

    it("runs a path that completes an action without a grab, its undo on normal's stack", function()
      local undone = 0
      modes.register("normal", {
        x = function() ran[#ran + 1] = "x"; return function() undone = undone + 1 end end,
        u = (require("vimado.modal")).undo,
      })
      modes.run_once({ "x" })
      assert.are.same({ "x" }, ran)
      assert.are.equal(0, #grabbers)
      assert.is_nil(modes.info())
      modes.run_once({ "u" })
      assert.are.equal(1, undone)
      assert.are.equal(0, #grabbers)
    end)

    it("enters normal mode for a prefix and returns to insert after the action", function()
      modes.register("normal", { t = { s = function() ran[#ran + 1] = "ts" end } })
      modes.run_once({ "t" })
      assert.are.equal(1, #grabbers)
      assert.are.equal("t", modes.info().pending)
      assert.is_true(modes.info().once)
      press("s")
      assert.are.same({ "ts" }, ran)
      assert.is_nil(modes.info())
      assert.are.equal(0, #grabbers)
    end)

    it("Escape in a once-run goes to insert, not the parent", function()
      modes.register("normal", { v = function() modes.enter("visual") end })
      modes.register("visual", { after = "insert", h = function() end }, { parent = "normal" })
      modes.run_once({ "v" })
      assert.are.equal("visual", modes.info().mode)
      assert.is_true(modes.info().once)
      press("h")
      assert.are.equal("visual", modes.info().mode)
      press("Escape")
      assert.is_nil(modes.info())
    end)

    it("a mode an action enters inherits the run and stays until it idles (after_timeout)", function()
      modes.register("normal", { z = function() modes.enter("client") end })
      modes.register("client", { after = "insert", after_timeout = 1.5,
                                 h = function() ran[#ran + 1] = "h" end }, { parent = "normal" })
      modes.run_once({ "z" })
      assert.are.equal("client", modes.info().mode)
      press("h"); press("h")
      assert.are.same({ "h", "h" }, ran)
      assert.are.equal("client", modes.info().mode)
      local t = timers[#timers]
      assert.are.equal(1.5, t.timeout)
      t.fn()
      assert.is_nil(modes.info())
    end)

    it("after = normal turns the run into a session", function()
      modes.register("normal", { z = function() modes.enter("client") end })
      modes.register("client", { after = "normal", h = function() end }, { parent = "normal" })
      modes.run_once({ "z" })
      press("h")
      assert.are.equal("client", modes.info().mode)
      assert.is_false(modes.info().once)
      press("Escape")
      assert.are.equal("normal", modes.info().mode)
    end)

    it("hands a reserved key to its function in any mode, before the mode's tables", function()
      local got
      modes.register("normal", { f = { ["*"] = function() ran[#ran + 1] = "class" end } })
      modes.reserve("?", function(info) got = info end)
      modes.enter("normal")
      press("f")
      press("?", { "Shift" })
      assert.are.same({}, ran)
      assert.are.equal("f", got.pending)
      modes.reserve("?", nil)
    end)

    -- review #241: a pick from the mode palette after the 1.5 s must still run
    it("a hold pauses the once-run's timeout; unhold re-arms it; feed reaches the mode", function()
      modes.register("normal", { z = function() modes.enter("client") end })
      modes.register("client", { after = "insert", after_timeout = 1.5,
                                 f = function() ran[#ran + 1] = "f" end }, { parent = "normal" })
      modes.run_once({ "z" })
      local armed = timers[#timers]
      modes.hold("palette")
      assert.is_true(armed.stopped)
      local n = #timers
      press("f")  -- a key the mode still reads while held: no timer comes back
      assert.are.equal(n, #timers)
      modes.feed({ "f" }, "client")
      assert.are.same({ "f", "f" }, ran)
      assert.are.equal("client", modes.info().mode)
      modes.unhold("palette")
      local t = timers[#timers]
      assert.are.equal(1.5, t.timeout)
      assert.is_falsy(t.stopped)
      t.fn()
      assert.is_nil(modes.info())
    end)

    it("press runs a reserved key's function, feeds any other (#465)", function()
      local got
      modes.register("normal", { g = { f = function() ran[#ran + 1] = "gf" end } })
      modes.reserve("?", function(info) got = info end)
      modes.enter("normal")
      modes.press("g", "normal")
      modes.press("?", "normal")
      assert.are.equal("g", got.pending)
      modes.press("f", "normal")
      assert.are.same({ "gf" }, ran)
      modes.press("Escape", "normal")
      assert.is_nil(modes.info())
      modes.reserve("?", nil)
    end)

    it("feed drops keys for a mode that is gone, with a warning", function()
      modes.register("normal", { f = function() ran[#ran + 1] = "f" end })
      modes.feed({ "f" }, "client")
      assert.are.same({}, ran)
      assert.matches("client is no longer running", warnings[#warnings])
      modes.enter("normal")
      modes.feed({ "f" }, "client")
      assert.are.same({}, ran)
    end)
  end)

  -- #281: q{reg} records the keys the grabber gets, @{reg} replays them
  describe("macros", function()
    local ran, fail

    local function flush()
      while #delayed > 0 do table.remove(delayed, 1)() end
    end

    local function keytable()
      local cmd = {
        macro_record = function(l) return modes.macro_record(l) end,
        macro_play = function(l, n) return modes.macro_play(l, n) end,
      }
      local kt = require("vimado.modes.normal.macros").keys(cmd)
      local function act(name) return function(ctx)
        ran[#ran + 1] = name .. (ctx.count and tostring(ctx.count) or "")
        if fail[name] then return fail[name] end
      end end
      kt.j, kt.k, kt.x = act("j"), act("k"), act("x")
      kt.o = { act("o"), exit = true }
      kt.g = { g = act("gg") }
      return kt
    end

    before_each(function()
      ran, fail = {}, {}
      modes.register("normal", keytable())
      modes.enter("normal")
    end)

    local function record(letter, ...)
      press("q"); press(letter)
      for _, k in ipairs({ ... }) do press(k) end
      press("q")
    end

    it("records the keys between q{a} and q, then replays them on @a", function()
      record("a", "j", "g", "g", "3", "k")
      assert.are.same({ "j", "gg", "k3" }, ran)
      assert.are.same({ "j", "g", "g", "3", "k" }, modes.macros().macros.a)
      ran = {}
      press("@"); press("a")
      assert.are.same({}, ran) -- after the @ key's own action
      flush()
      assert.are.same({ "j", "gg", "k3" }, ran)
      assert.are.equal("normal", modes.info().mode)
    end)

    it("replays count times, @@ the last macro, qA appends", function()
      record("a", "j")
      record("A", "x")
      assert.are.same({ "j", "x" }, modes.macros().macros.a)
      ran = {}
      press("2"); press("@"); press("a"); flush()
      press("@"); press("@"); flush()
      assert.are.same({ "j", "x", "j", "x", "j", "x" }, ran)
    end)

    it("signals the recording for the chip and puts it in info", function()
      press("q"); press("b")
      assert.are.equal("b", modes.info().recording)
      assert.are.equal("b", modes.macro_recording())
      press("q")
      assert.is_nil(modes.info().recording)
      assert.are.same({ "rec @b", false }, macro_signals)
    end)

    it("records a global's key path from insert and stops on its q", function()
      press("q"); press("c")
      press("Escape")                -- to insert, still recording
      assert.is_nil(modes.info())
      modes.run_once({ "j" })
      modes.run_once({ "q" })        -- mod+q stops
      assert.is_nil(modes.macro_recording())
      assert.are.same({ "Escape", "j" }, modes.macros().macros.c)
    end)

    it("doesn't record bare modifiers or releases", function()
      press("q"); press("d")
      press("Shift_L"); press("j"); release("j")
      press("q")
      assert.are.same({ "j" }, modes.macros().macros.d)
    end)

    it("stops at the first action that does nothing, with a toast", function()
      record("a", "j", "x", "k")
      fail.x = require("vimado.modal").FAIL
      ran = {}
      press("@"); press("a"); flush()
      assert.are.same({ "j", "x" }, ran)
      assert.are.equal(1, #toasts)
      assert.matches("@a stopped at step 2 %(x%)", toasts[1])
    end)

    it("stops at a key nothing binds", function()
      record("a", "j", "F12", "k")
      ran = {}
      press("@"); press("a"); flush()
      assert.are.same({ "j" }, ran)
      assert.matches("step 2 %(F12%): nothing is bound", toasts[1])
    end)

    it("fails on an empty register, with a toast", function()
      press("@"); press("z")
      assert.matches("@z is empty", toasts[1])
      press("@"); press("@")
      assert.matches("no macro replayed yet", toasts[2])
    end)

    it("stops a recursive macro at the depth cap", function()
      record("a", "j", "@", "a")  -- @a ran the empty a while recording
      ran, toasts = {}, {}
      press("@"); press("a"); flush()
      assert.are.equal(require("vimado.macros").MAX_DEPTH, #ran)
      assert.matches("recursion deeper than", toasts[1])
    end)

    it("re-enters normal after a step that left it, and waits for an armed launch", function()
      local busy = false
      package.loaded["vimado.insert"] = { busy = function() return busy end }
      press("q"); press("a"); press("o")
      assert.is_nil(modes.info()) -- o left the mode, still recording
      modes.run_once({ "j" })     -- mod+j from insert
      modes.run_once({ "q" })     -- mod+q stops
      assert.are.same({ "o", "j" }, modes.macros().macros.a)
      modes.enter("normal")
      ran = {}
      busy = true
      press("@"); press("a"); flush()
      assert.are.same({ "o" }, ran)
      assert.is_not_nil(connected["awesome vimado::launch"])
      busy = false
      connected["awesome vimado::launch"]("placed")
      flush()
      assert.are.same({ "o", "j" }, ran)
      assert.are.equal("normal", modes.info().mode)
    end)

    it("stops when the armed launch is cancelled", function()
      package.loaded["vimado.insert"] = { busy = function() return true end }
      record("a", "j", "k")
      ran = {}
      press("@"); press("a"); flush()
      assert.are.same({ "j" }, ran)
      connected["awesome vimado::launch"]("cancel")
      flush()
      assert.are.same({ "j" }, ran)
      assert.matches("launch was cancelled", toasts[1])
    end)

    it("stops at the palette: its input isn't recorded", function()
      local cp = { opened = 0 }
      package.loaded["vimado.cmdpalette"] = cp
      record("a", "x", "j")
      fail.x = nil
      local kt = keytable()
      kt.x = function() cp.opened = cp.opened + 1; ran[#ran + 1] = "x" end
      modes.register("normal", kt)
      modes.exit(); modes.enter("normal")
      ran = {}
      press("@"); press("a"); flush()
      assert.are.same({ "x" }, ran)
      assert.matches("palette input isn't recorded", toasts[1])
    end)
  end)
end)
